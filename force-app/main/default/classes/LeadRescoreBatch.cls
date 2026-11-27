/**
 * Rescores every open lead, for example after changing rule weights.
 *   Database.executeBatch(new LeadRescoreBatch(), 200);
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class LeadRescoreBatch implements Database.Batchable<SObject> {
    public Database.QueryLocator start(Database.BatchableContext ctx) {
        return Database.getQueryLocator(
            'SELECT ' + String.join(new List<String>(LeadScoringEngine.requiredFields()), ', ') + ' FROM Lead WHERE IsConverted = FALSE'
        );
    }

    public void execute(Database.BatchableContext ctx, List<Lead> scope) {
        LeadScoringEngine.apply(scope);
        LeadScoringTriggerHandler.enabled = false;
        try {
            update scope;
        } finally {
            LeadScoringTriggerHandler.enabled = true;
        }
    }

    public void finish(Database.BatchableContext ctx) {
    }
}
