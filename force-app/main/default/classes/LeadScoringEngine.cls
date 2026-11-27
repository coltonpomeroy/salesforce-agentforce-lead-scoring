/**
 * Deterministic, explainable lead scoring.
 * Each Lead_Score_Factor__mdt rule reads one Lead field and adds points when it
 * matches (Equals, Between, or Is True). Inside a Factor group only the best
 * match counts, so nothing is double counted. The score is clamped to 0 to 100,
 * graded A to D, and the three biggest contributors become the top reasons.
 * Same inputs always give the same score: no AI is involved here.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class LeadScoringEngine {
    public class Reason {
        @AuraEnabled
        public String factor;
        @AuraEnabled
        public Integer points;
        @AuraEnabled
        public String reason;
        public Reason(String factor, Integer points, String reason) {
            this.factor = factor;
            this.points = points;
            this.reason = reason;
        }
    }

    public class Result {
        @AuraEnabled
        public Integer score;
        @AuraEnabled
        public String grade;
        @AuraEnabled
        public List<Reason> reasons = new List<Reason>();
        @AuraEnabled
        public String topReasons;
        @AuraEnabled
        public String nextBestAction;
    }

    /** Lead fields the rules and next best action need. */
    public static Set<String> requiredFields() {
        Set<String> fields = new Set<String>{
            'Id',
            'FirstName',
            'LastName',
            'Lead_Channel__c',
            'Lead_Intent__c',
            'Buying_Timeline__c',
            'Budget__c',
            'Pre_Approved__c',
            'Showing_Requested__c',
            'First_Response_Minutes__c',
            'Lead_Score__c',
            'Lead_Grade__c',
            'Top_Reasons__c',
            'Score_Reasons__c',
            'Next_Best_Action__c',
            'Score_Updated_At__c',
            'AI_Explanation__c',
            'AI_Draft_Message__c',
            'AI_Source__c',
            'AI_Generated_At__c'
        };
        for (Lead_Score_Factor__mdt f : LeadScoreSettings.activeFactors()) {
            fields.add(f.Field_API_Name__c);
        }
        return fields;
    }

    public static Lead queryLead(Id leadId) {
        String soql = 'SELECT ' + String.join(new List<String>(requiredFields()), ', ') + ' FROM Lead WHERE Id = :leadId';
        List<Lead> rows = Database.queryWithBinds(soql, new Map<String, Object>{ 'leadId' => leadId }, AccessLevel.USER_MODE);
        if (rows.isEmpty()) {
            throw new AuraHandledException('Lead not found or not accessible.');
        }
        return rows[0];
    }

    /** Scores leads in memory and writes the result fields. No DML. */
    public static void apply(List<Lead> leads) {
        List<Lead_Score_Factor__mdt> factors = LeadScoreSettings.activeFactors();
        Datetime now = Datetime.now();
        for (Lead l : leads) {
            Result r = evaluate(l, factors);
            l.Lead_Score__c = r.score;
            l.Lead_Grade__c = r.grade;
            l.Top_Reasons__c = r.topReasons == null ? null : r.topReasons.abbreviate(255);
            l.Score_Reasons__c = JSON.serialize(r.reasons);
            l.Next_Best_Action__c = r.nextBestAction == null ? null : r.nextBestAction.abbreviate(255);
            l.Score_Updated_At__c = now;
        }
    }

    public static Result evaluate(Lead l) {
        return evaluate(l, LeadScoreSettings.activeFactors());
    }

    public static Result evaluate(Lead l, List<Lead_Score_Factor__mdt> factors) {
        Map<String, Lead_Score_Factor__mdt> bestByGroup = new Map<String, Lead_Score_Factor__mdt>();
        for (Lead_Score_Factor__mdt f : factors) {
            if (!matches(l, f)) {
                continue;
            }
            String groupName = String.isBlank(f.Factor__c) ? f.DeveloperName : f.Factor__c;
            Lead_Score_Factor__mdt current = bestByGroup.get(groupName);
            if (current == null || f.Points__c > current.Points__c) {
                bestByGroup.put(groupName, f);
            }
        }

        Result r = new Result();
        Integer total = 0;
        List<ReasonSort> sortable = new List<ReasonSort>();
        for (String groupName : bestByGroup.keySet()) {
            Lead_Score_Factor__mdt f = bestByGroup.get(groupName);
            Integer pts = f.Points__c.intValue();
            total += pts;
            sortable.add(new ReasonSort(new Reason(groupName, pts, String.isBlank(f.Reason__c) ? groupName : f.Reason__c)));
        }
        sortable.sort();
        for (ReasonSort s : sortable) {
            r.reasons.add(s.reason);
        }
        r.score = Math.max(0, Math.min(100, total));
        r.grade = LeadScoreSettings.grade(r.score);
        List<String> top = new List<String>();
        for (Integer i = 0; i < r.reasons.size() && i < 3; i++) {
            Reason reason = r.reasons[i];
            top.add((reason.points >= 0 ? '+' : '') + reason.points + ' ' + reason.reason);
        }
        r.topReasons = top.isEmpty() ? 'No scoring signals yet' : String.join(top, '; ');
        r.nextBestAction = nextBestAction(l, r);
        return r;
    }

    @TestVisible
    private static Boolean matches(Lead l, Lead_Score_Factor__mdt f) {
        Object raw;
        try {
            raw = l.get(f.Field_API_Name__c);
        } catch (SObjectException e) {
            return false; // field not queried or does not exist
        }
        String op = f.Operator__c == null ? 'Equals' : f.Operator__c;
        if (op == 'Is True') {
            return raw == true;
        }
        if (raw == null) {
            return false;
        }
        if (op == 'Between') {
            Decimal value;
            try {
                value = Decimal.valueOf(String.valueOf(raw));
            } catch (Exception e) {
                return false;
            }
            return (f.Min_Value__c == null || value >= f.Min_Value__c) && (f.Max_Value__c == null || value <= f.Max_Value__c);
        }
        return f.Match_Value__c != null && String.valueOf(raw).equalsIgnoreCase(f.Match_Value__c);
    }

    /** Rule based next step. The AI layer can phrase it, but this decides it. */
    public static String nextBestAction(Lead l, Result r) {
        if (l.First_Response_Minutes__c == null) {
            return 'Call now. No agent response is logged yet.';
        }
        if (r.grade == 'D') {
            return 'Add to a long term nurture drip and check back next quarter.';
        }
        if (l.Lead_Intent__c == 'Sell') {
            return 'Book a listing consultation and prepare a comparative market analysis.';
        }
        if ((l.Lead_Intent__c == 'Buy' || l.Lead_Intent__c == 'Invest') && l.Pre_Approved__c != true) {
            return 'Introduce a lender so they can get pre approved.';
        }
        if (r.grade == 'A' && l.Showing_Requested__c != true) {
            return 'Offer two showing times this week.';
        }
        if (l.Showing_Requested__c == true) {
            return 'Confirm the showing and send two similar listings.';
        }
        return 'Send three listings that match their budget and timeline.';
    }

    private class ReasonSort implements Comparable {
        Reason reason;
        public ReasonSort(Reason reason) {
            this.reason = reason;
        }
        public Integer compareTo(Object other) {
            Reason o = ((ReasonSort) other).reason;
            Integer mine = Math.abs(reason.points);
            Integer theirs = Math.abs(o.points);
            if (mine == theirs) {
                return reason.factor.compareTo(o.factor);
            }
            return mine > theirs ? -1 : 1;
        }
    }
}
