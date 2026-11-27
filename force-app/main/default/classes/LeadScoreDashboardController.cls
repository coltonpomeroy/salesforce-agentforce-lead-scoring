/**
 * Data for the leadScoreDashboard LWC: grade mix, score histogram, average score
 * by channel, and the hottest open leads.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class LeadScoreDashboardController {
    public class Dashboard {
        @AuraEnabled
        public Integer scored = 0;
        @AuraEnabled
        public Decimal averageScore;
        @AuraEnabled
        public List<Bucket> grades = new List<Bucket>();
        @AuraEnabled
        public List<Bucket> histogram = new List<Bucket>();
        @AuraEnabled
        public List<Bucket> byChannel = new List<Bucket>();
        @AuraEnabled
        public List<HotLead> hotLeads = new List<HotLead>();
    }

    public class Bucket {
        @AuraEnabled
        public String label;
        @AuraEnabled
        public Integer count = 0;
        @AuraEnabled
        public Decimal average;
        public Bucket(String label) {
            this.label = label;
        }
    }

    public class HotLead {
        @AuraEnabled
        public Id id;
        @AuraEnabled
        public String name;
        @AuraEnabled
        public Integer score;
        @AuraEnabled
        public String grade;
        @AuraEnabled
        public String channel;
        @AuraEnabled
        public String topReasons;
        @AuraEnabled
        public String nextBestAction;
    }

    @AuraEnabled(cacheable=true)
    public static Dashboard getDashboard() {
        Dashboard d = new Dashboard();
        Map<String, Bucket> grades = new Map<String, Bucket>();
        for (String g : new List<String>{ 'A', 'B', 'C', 'D' }) {
            grades.put(g, new Bucket(g));
            d.grades.add(grades.get(g));
        }
        for (Integer i = 0; i < 10; i++) {
            d.histogram.add(new Bucket((i * 10) + ' to ' + (i == 9 ? 100 : i * 10 + 9)));
        }
        Map<String, Bucket> channels = new Map<String, Bucket>();
        Map<String, Decimal> channelTotals = new Map<String, Decimal>();
        Decimal total = 0;

        for (Lead l : [
            SELECT Lead_Score__c, Lead_Grade__c, Lead_Channel__c
            FROM Lead
            WHERE Lead_Score__c != NULL AND IsConverted = FALSE
            WITH USER_MODE
            LIMIT 20000
        ]) {
            Integer score = l.Lead_Score__c.intValue();
            d.scored++;
            total += score;
            if (grades.containsKey(l.Lead_Grade__c)) {
                grades.get(l.Lead_Grade__c).count++;
            }
            d.histogram[Math.min(9, score / 10)].count++;
            String channel = String.isBlank(l.Lead_Channel__c) ? 'Unknown' : l.Lead_Channel__c;
            if (!channels.containsKey(channel)) {
                channels.put(channel, new Bucket(channel));
                channelTotals.put(channel, 0);
            }
            channels.get(channel).count++;
            channelTotals.put(channel, channelTotals.get(channel) + score);
        }
        d.averageScore = d.scored == 0 ? null : (total / d.scored).setScale(1);
        for (String channel : channels.keySet()) {
            Bucket b = channels.get(channel);
            b.average = (channelTotals.get(channel) / b.count).setScale(1);
            d.byChannel.add(b);
        }

        for (Lead l : [
            SELECT Id, Name, Lead_Score__c, Lead_Grade__c, Lead_Channel__c, Top_Reasons__c, Next_Best_Action__c
            FROM Lead
            WHERE Lead_Score__c != NULL AND IsConverted = FALSE
            WITH USER_MODE
            ORDER BY Lead_Score__c DESC, CreatedDate DESC
            LIMIT 8
        ]) {
            HotLead h = new HotLead();
            h.id = l.Id;
            h.name = l.Name;
            h.score = l.Lead_Score__c.intValue();
            h.grade = l.Lead_Grade__c;
            h.channel = l.Lead_Channel__c;
            h.topReasons = l.Top_Reasons__c;
            h.nextBestAction = l.Next_Best_Action__c;
            d.hotLeads.add(h);
        }
        return d;
    }
}
