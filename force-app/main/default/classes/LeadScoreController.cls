/**
 * Backs the leadScoreCard LWC on the Lead record page.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class LeadScoreController {
    public class Card {
        @AuraEnabled
        public LeadScoringEngine.Result result;
        @AuraEnabled
        public String aiMode;
        @AuraEnabled
        public String aiExplanation;
        @AuraEnabled
        public String aiDraft;
        @AuraEnabled
        public String aiSource;
        @AuraEnabled
        public Datetime aiGeneratedAt;
        @AuraEnabled
        public Datetime scoredAt;
    }

    @AuraEnabled
    public static Card getCard(Id leadId) {
        Lead l = LeadScoringEngine.queryLead(leadId);
        Card c = new Card();
        c.result = LeadScoringEngine.evaluate(l);
        c.aiMode = LeadScoreSettings.aiMode();
        c.aiExplanation = l.AI_Explanation__c;
        c.aiDraft = l.AI_Draft_Message__c;
        c.aiSource = l.AI_Source__c;
        c.aiGeneratedAt = l.AI_Generated_At__c;
        c.scoredAt = l.Score_Updated_At__c;
        return c;
    }

    @AuraEnabled
    public static Card rescore(Id leadId) {
        ScoreLeadAction.Request req = new ScoreLeadAction.Request();
        req.leadId = leadId;
        ScoreLeadAction.score(new List<ScoreLeadAction.Request>{ req });
        return getCard(leadId);
    }

    @AuraEnabled
    public static LeadAiService.AiResult explain(Id leadId) {
        return LeadAiService.explain(leadId);
    }

    @AuraEnabled
    public static LeadAiService.AiResult draft(Id leadId, String channel) {
        return LeadAiService.draftFirstTouch(leadId, channel);
    }
}
