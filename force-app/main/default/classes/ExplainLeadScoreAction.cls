/**
 * Agent action: Explain Lead Score. Plain language explanation of why a lead
 * has its score. Uses generative AI when enabled, else a rule based sentence.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class ExplainLeadScoreAction {
    public class Request {
        @InvocableVariable(label='Lead ID' description='Salesforce ID of the lead.' required=true)
        public Id leadId;
    }

    public class Response {
        @InvocableVariable(label='Explanation' description='Why the lead has this score and what to do next.')
        public String explanation;
        @InvocableVariable(label='Source' description='Models API, Prompt Template, or Rules fallback.')
        public String source;
    }

    @InvocableMethod(
        label='Explain Lead Score'
        description='Explains in plain language why a lead has its score and what the agent should do next.'
        category='Lead Scoring'
    )
    public static List<Response> explain(List<Request> requests) {
        List<Response> out = new List<Response>();
        LeadAiService.deferSaves();
        for (Request req : requests) {
            LeadAiService.AiResult ai = LeadAiService.explain(req.leadId);
            Response r = new Response();
            r.explanation = ai.text;
            r.source = ai.source;
            out.add(r);
        }
        LeadAiService.commitPending();
        return out;
    }
}
