/**
 * Test data builders and a fake AI provider. Every record is fictional.
 */
@IsTest
public class LeadScoringTestFactory {
    public class FakeProvider implements LeadAiProvider {
        public String reply;
        public Boolean fail = false;
        public Integer calls = 0;
        public String lastPrompt;
        public FakeProvider(String reply) {
            this.reply = reply;
        }
        public String name() {
            return 'Fake AI';
        }
        public String generate(String prompt, Id leadId) {
            calls++;
            lastPrompt = prompt;
            if (fail) {
                throw new LeadAiService.AiUnavailableException('fake outage');
            }
            return reply;
        }
    }

    public static Lead hotLead() {
        return new Lead(
            FirstName = 'Test',
            LastName = 'Hot',
            Company = 'Fictional Test Co',
            Lead_Channel__c = 'Referral',
            Lead_Intent__c = 'Buy',
            Buying_Timeline__c = 'Now',
            Budget__c = 650000,
            Pre_Approved__c = true,
            Showing_Requested__c = true,
            Property_Views__c = 14,
            Saved_Listings__c = 5,
            First_Response_Minutes__c = 3
        );
    }

    public static Lead coldLead() {
        return new Lead(
            FirstName = 'Test',
            LastName = 'Cold',
            Company = 'Fictional Test Co',
            Lead_Channel__c = 'Open House',
            Lead_Intent__c = 'Rent',
            Buying_Timeline__c = 'Just Browsing',
            First_Response_Minutes__c = 90
        );
    }

    public static void grantAppPermissions() {
        PermissionSet ps = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'Lead_Scoring_Admin'
            LIMIT 1
        ];
        Integer existing = [
            SELECT COUNT()
            FROM PermissionSetAssignment
            WHERE AssigneeId = :UserInfo.getUserId() AND PermissionSetId = :ps.Id
        ];
        if (existing == 0) {
            System.runAs(new User(Id = UserInfo.getUserId())) {
                insert new PermissionSetAssignment(AssigneeId = UserInfo.getUserId(), PermissionSetId = ps.Id);
            }
        }
    }
}
