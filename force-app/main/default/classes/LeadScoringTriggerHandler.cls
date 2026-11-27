/**
 * Rescores a lead on insert and whenever a field used by a scoring rule changes.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class LeadScoringTriggerHandler {
    public static Boolean enabled = true;

    public static void handle(List<Lead> leads, Map<Id, SObject> oldMap) {
        if (!enabled) {
            return;
        }
        if (oldMap == null) {
            LeadScoringEngine.apply(leads);
            return;
        }
        Set<String> watched = new Set<String>{ 'First_Response_Minutes__c', 'Lead_Intent__c', 'Pre_Approved__c', 'Showing_Requested__c' };
        for (Lead_Score_Factor__mdt f : LeadScoreSettings.activeFactors()) {
            watched.add(f.Field_API_Name__c);
        }
        List<Lead> changed = new List<Lead>();
        for (Lead l : leads) {
            SObject old = oldMap.get(l.Id);
            for (String field : watched) {
                Object before;
                Object after;
                try {
                    before = old.get(field);
                    after = l.get(field);
                } catch (SObjectException e) {
                    continue;
                }
                if (before != after) {
                    changed.add(l);
                    break;
                }
            }
            if (l.Lead_Score__c == null && !changed.contains(l)) {
                changed.add(l);
            }
        }
        LeadScoringEngine.apply(changed);
    }
}
