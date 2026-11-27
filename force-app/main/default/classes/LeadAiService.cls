/**
 * The AI layer. Builds grounded prompts from the deterministic score, calls the
 * configured provider, and always falls back to rule based text when AI is off
 * or unavailable. The score itself never comes from AI.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class LeadAiService {
    public static final String SOURCE_FALLBACK = 'Rules fallback';

    public class AiUnavailableException extends Exception {
    }

    public class AiResult {
        @AuraEnabled
        public String text;
        @AuraEnabled
        public String subject;
        @AuraEnabled
        public String source;
        @AuraEnabled
        public Boolean usedAi = false;
        @AuraEnabled
        public String fallbackReason;
    }

    @TestVisible
    private static List<LeadAiProvider> testProviders;

    public static AiResult explain(Id leadId) {
        Lead l = LeadScoringEngine.queryLead(leadId);
        LeadScoringEngine.Result score = LeadScoringEngine.evaluate(l);
        AiResult result = run(providers(false), explainPrompt(l, score), leadId);
        if (result == null) {
            result = fallback(explainFallback(l, score), lastError);
        }
        save(new Lead(Id = leadId, AI_Explanation__c = result.text, AI_Source__c = result.source, AI_Generated_At__c = Datetime.now()));
        return result;
    }

    public static AiResult draftFirstTouch(Id leadId, String channel) {
        String mode = channel == 'SMS' ? 'SMS' : 'Email';
        Lead l = LeadScoringEngine.queryLead(leadId);
        LeadScoringEngine.Result score = LeadScoringEngine.evaluate(l);
        AiResult result = run(providers(mode == 'Email'), draftPrompt(l, score, mode), leadId);
        if (result == null) {
            result = fallback(draftFallback(l, score, mode), lastError);
        }
        if (mode == 'Email') {
            splitSubject(result);
        }
        String stored = (result.subject == null ? '' : 'Subject: ' + result.subject + '\n\n') + result.text;
        save(new Lead(Id = leadId, AI_Draft_Message__c = stored, AI_Source__c = result.source, AI_Generated_At__c = Datetime.now()));
        return result;
    }

    private static String lastError;

    // Salesforce blocks AI callouts after DML in the same transaction, so bulk
    // callers (invocable actions) defer the saves until every lead has its text.
    private static Boolean deferSaves = false;
    private static Map<Id, Lead> pending = new Map<Id, Lead>();

    public static void deferSaves() {
        deferSaves = true;
    }

    public static void commitPending() {
        deferSaves = false;
        if (!pending.isEmpty()) {
            Database.update(pending.values(), AccessLevel.USER_MODE);
            pending.clear();
        }
    }

    private static void save(Lead l) {
        if (!deferSaves) {
            Database.update(l, AccessLevel.USER_MODE);
            return;
        }
        Lead existing = pending.get(l.Id);
        if (existing == null) {
            pending.put(l.Id, l);
            return;
        }
        for (String field : l.getPopulatedFieldsAsMap().keySet()) {
            existing.put(field, l.get(field));
        }
    }

    private static AiResult run(List<LeadAiProvider> chain, String prompt, Id leadId) {
        lastError = chain.isEmpty() ? 'AI Mode is Off' : null;
        for (LeadAiProvider p : chain) {
            try {
                String text = p.generate(prompt, leadId);
                if (String.isNotBlank(text)) {
                    AiResult r = new AiResult();
                    r.text = clean(text);
                    r.source = p.name();
                    r.usedAi = true;
                    return r;
                }
                lastError = p.name() + ' returned no text';
            } catch (Exception e) {
                lastError = p.name() + ': ' + e.getMessage();
            }
        }
        return null;
    }

    @TestVisible
    private static List<LeadAiProvider> providers(Boolean allowTemplate) {
        if (testProviders != null) {
            return testProviders;
        }
        String mode = LeadScoreSettings.aiMode();
        List<LeadAiProvider> chain = new List<LeadAiProvider>();
        if (mode == LeadScoreSettings.MODE_PROMPT_TEMPLATE && allowTemplate && String.isNotBlank(LeadScoreSettings.promptTemplateName())) {
            chain.add(new PromptTemplateProvider(LeadScoreSettings.promptTemplateName()));
        }
        if (mode == LeadScoreSettings.MODE_PROMPT_TEMPLATE || mode == LeadScoreSettings.MODE_MODELS_API) {
            chain.add(new ModelsApiProvider(LeadScoreSettings.modelName()));
        }
        return chain;
    }

    private static AiResult fallback(String text, String why) {
        AiResult r = new AiResult();
        r.text = text;
        r.source = SOURCE_FALLBACK;
        r.fallbackReason = why;
        return r;
    }

    @TestVisible
    private static String facts(Lead l, LeadScoringEngine.Result score) {
        List<String> lines = new List<String>{
            'First name: ' + (String.isBlank(l.FirstName) ? 'unknown' : l.FirstName),
            'Channel: ' + valueOr(l.Lead_Channel__c),
            'Intent: ' + valueOr(l.Lead_Intent__c),
            'Timeline: ' + valueOr(l.Buying_Timeline__c),
            'Budget: ' + (l.Budget__c == null ? 'unknown' : '$' + l.Budget__c.format()),
            'Pre approved: ' + (l.Pre_Approved__c == true ? 'yes' : 'no'),
            'Showing requested: ' + (l.Showing_Requested__c == true ? 'yes' : 'no'),
            'Score: ' +
            score.score +
            ' of 100, grade ' +
            score.grade
        };
        for (LeadScoringEngine.Reason r : score.reasons) {
            lines.add('Factor ' + r.factor + ': ' + (r.points >= 0 ? '+' : '') + r.points + ' (' + r.reason + ')');
        }
        lines.add('Recommended next step: ' + score.nextBestAction);
        return String.join(lines, '\n');
    }

    private static String explainPrompt(Lead l, LeadScoringEngine.Result score) {
        return 'You help real estate agents prioritize leads. Using only the facts below, explain in 2 or 3 plain sentences why this lead got its score and what the agent should do next. ' +
            'Do not invent numbers, properties, or facts. Do not use dashes as punctuation.\n\n' +
            facts(l, score);
    }

    private static String draftPrompt(Lead l, LeadScoringEngine.Result score, String mode) {
        String format = mode == 'SMS'
            ? 'a friendly text message under 300 characters'
            : 'a short email under 120 words. Put the subject on the first line as "Subject: ..."';
        return 'Write ' +
            format +
            ' from a real estate agent to this new lead. Use only the facts below. ' +
            'Do not invent property addresses, prices, statistics, or availability. Sign off as [Agent Name]. Do not use dashes as punctuation.\n\n' +
            facts(l, score);
    }

    @TestVisible
    private static String explainFallback(Lead l, LeadScoringEngine.Result score) {
        List<String> parts = new List<String>();
        for (Integer i = 0; i < score.reasons.size() && i < 3; i++) {
            parts.add(score.reasons[i].reason.toLowerCase());
        }
        String name = String.isBlank(l.FirstName) ? 'This lead' : l.FirstName;
        String why = parts.isEmpty() ? 'there are no scoring signals yet' : 'the biggest factors are: ' + String.join(parts, ', ');
        return name + ' scores ' + score.score + ' (grade ' + score.grade + ') because ' + why + '. Next step: ' + score.nextBestAction;
    }

    @TestVisible
    private static String draftFallback(Lead l, LeadScoringEngine.Result score, String mode) {
        String name = String.isBlank(l.FirstName) ? 'there' : l.FirstName;
        String goal = l.Lead_Intent__c == 'Sell'
            ? 'selling your home'
            : l.Lead_Intent__c == 'Rent' ? 'finding a rental' : l.Lead_Intent__c == 'Invest' ? 'your investment search' : 'your home search';
        if (mode == 'SMS') {
            return 'Hi ' +
                name +
                ', this is [Agent Name]. Thanks for reaching out about ' +
                goal +
                '. Do you have 10 minutes today or tomorrow for a quick call?';
        }
        return 'Subject: Next steps for ' +
            goal +
            '\nHi ' +
            name +
            ',\n\nThanks for reaching out about ' +
            goal +
            '. I would love to learn what matters most to you and share a plan for the next few weeks. ' +
            'Would a quick call today or tomorrow work?\n\n[Agent Name]';
    }

    @TestVisible
    private static void splitSubject(AiResult r) {
        if (r.text == null) {
            return;
        }
        String trimmed = r.text.trim();
        if (trimmed.startsWithIgnoreCase('Subject:')) {
            Integer nl = trimmed.indexOf('\n');
            r.subject = (nl < 0 ? trimmed : trimmed.substring(0, nl)).substringAfter(':').trim();
            r.text = nl < 0 ? '' : trimmed.substring(nl + 1).trim();
        }
    }

    @TestVisible
    private static String clean(String text) {
        return text.replaceAll('\\s*\u2014\\s*', ', ').replaceAll('\\s*\u2013\\s*', ' to ').trim();
    }

    private static String valueOr(String v) {
        return String.isBlank(v) ? 'unknown' : v;
    }
}
