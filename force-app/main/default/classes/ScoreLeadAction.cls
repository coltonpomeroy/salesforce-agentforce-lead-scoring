/**
 * Agent action: Score Lead. Recalculates the explainable score for a lead and
 * returns the score, grade, and top reasons. Deterministic, no AI.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class ScoreLeadAction {
    public class Request {
        @InvocableVariable(label='Lead ID' description='Salesforce ID of the lead to score.' required=true)
        public Id leadId;
    }

    public class Response {
        @InvocableVariable(label='Score' description='0 to 100.')
        public Integer score;
        @InvocableVariable(label='Grade' description='A, B, C, or D.')
        public String grade;
        @InvocableVariable(label='Top Reasons' description='The three factors that moved the score most, with points.')
        public String topReasons;
        @InvocableVariable(label='Next Best Action' description='Rule based next step for the agent.')
        public String nextBestAction;
    }

    @InvocableMethod(
        label='Score Lead'
        description='Recalculates the explainable lead score and returns the score, grade, and top reasons.'
        category='Lead Scoring'
    )
    public static List<Response> score(List<Request> requests) {
        List<Response> out = new List<Response>();
        List<Lead> updates = new List<Lead>();
        for (Request req : requests) {
            Lead l = LeadScoringEngine.queryLead(req.leadId);
            LeadScoringEngine.apply(new List<Lead>{ l });
            updates.add(l);
            Response r = new Response();
            r.score = l.Lead_Score__c.intValue();
            r.grade = l.Lead_Grade__c;
            r.topReasons = l.Top_Reasons__c;
            r.nextBestAction = l.Next_Best_Action__c;
            out.add(r);
        }
        LeadScoringTriggerHandler.enabled = false;
        try {
            Database.update(updates, AccessLevel.USER_MODE);
        } finally {
            LeadScoringTriggerHandler.enabled = true;
        }
        return out;
    }
}
