/**
 * Agent action: Suggest Next Best Action. Rule based, so the recommendation is
 * consistent and auditable.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class SuggestNextBestActionAction {
    public class Request {
        @InvocableVariable(label='Lead ID' description='Salesforce ID of the lead.' required=true)
        public Id leadId;
    }

    public class Response {
        @InvocableVariable(label='Next Best Action' description='What the agent should do next.')
        public String nextBestAction;
        @InvocableVariable(label='Grade' description='A, B, C, or D.')
        public String grade;
        @InvocableVariable(label='Rationale' description='Top reasons behind the score.')
        public String rationale;
    }

    @InvocableMethod(
        label='Suggest Next Best Action'
        description='Returns the recommended next step for a lead based on its score, intent, financing, and response history.'
        category='Lead Scoring'
    )
    public static List<Response> suggest(List<Request> requests) {
        List<Response> out = new List<Response>();
        for (Request req : requests) {
            LeadScoringEngine.Result score = LeadScoringEngine.evaluate(LeadScoringEngine.queryLead(req.leadId));
            Response r = new Response();
            r.nextBestAction = score.nextBestAction;
            r.grade = score.grade;
            r.rationale = score.topReasons;
            out.add(r);
        }
        return out;
    }
}
