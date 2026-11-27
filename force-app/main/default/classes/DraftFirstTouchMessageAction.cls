/**
 * Agent action: Draft First Touch Message. Writes a first email or text for a
 * lead and saves it on the lead as a draft. It never sends anything.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class DraftFirstTouchMessageAction {
    public class Request {
        @InvocableVariable(label='Lead ID' description='Salesforce ID of the lead.' required=true)
        public Id leadId;
        @InvocableVariable(label='Channel' description='Email or SMS. Defaults to Email.')
        public String channel;
    }

    public class Response {
        @InvocableVariable(label='Subject' description='Email subject, blank for SMS.')
        public String subject;
        @InvocableVariable(label='Body' description='Draft message body. Review before sending.')
        public String body;
        @InvocableVariable(label='Source' description='Models API, Prompt Template, or Rules fallback.')
        public String source;
    }

    @InvocableMethod(
        label='Draft First Touch Message'
        description='Drafts a first email or text for a lead, grounded on its score factors. Saves the draft on the lead and never sends it.'
        category='Lead Scoring'
    )
    public static List<Response> draft(List<Request> requests) {
        List<Response> out = new List<Response>();
        LeadAiService.deferSaves();
        for (Request req : requests) {
            LeadAiService.AiResult ai = LeadAiService.draftFirstTouch(req.leadId, req.channel);
            Response r = new Response();
            r.subject = ai.subject;
            r.body = ai.text;
            r.source = ai.source;
            out.add(r);
        }
        LeadAiService.commitPending();
        return out;
    }
}
