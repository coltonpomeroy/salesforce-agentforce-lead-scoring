// Loads 60 fictional real estate leads for the AI Lead Scoring demo.
// Every record is fictional and labeled "Fictional Sample Data (Lead Scoring demo)".
// Built by Sooner Tech Solutions, https://soonertechsolutions.com
String company = 'Fictional Sample Data (Lead Scoring demo)';
delete [SELECT Id FROM Lead WHERE Company = :company];
List<String> firstNames = new List<String>{ 'Avery', 'Jordan', 'Riley', 'Casey', 'Morgan', 'Quinn', 'Rowan', 'Emerson', 'Finley', 'Sawyer', 'Hayden', 'Reese' };
List<String> channels = new List<String>{ 'Web Form', 'Phone Call', 'Referral', 'Portal', 'Open House', 'Web Form', 'Portal', 'Phone Call' };
List<String> intents = new List<String>{ 'Buy', 'Sell', 'Invest', 'Rent', 'Buy', 'Buy' };
List<String> timelines = new List<String>{ 'Now', 'Within 3 Months', '3 to 6 Months', '6 to 12 Months', 'Just Browsing', 'Within 3 Months', 'Now' };
List<Decimal> budgets = new List<Decimal>{ 650000, 420000, 310000, 180000, 95000, null, 275000, 525000, 140000 };
List<Integer> responses = new List<Integer>{ 2, 4, 12, 25, 45, 75, 140, null, 3, 8 };
List<Lead> leads = new List<Lead>();
for (Integer i = 1; i <= 60; i++) {
    Integer seed = Math.mod(i * 7 + 3, 97);
    String num = (i < 10 ? '0' : '') + String.valueOf(i);
    leads.add(
        new Lead(
            FirstName = firstNames[Math.mod(i, firstNames.size())],
            LastName = 'Scoring Sample ' + num,
            Company = company,
            Email = 'scoring.sample' + num + '@example.com',
            Status = 'Open - Not Contacted',
            Description = 'Fictional sample lead for the AI Lead Scoring demo. Not a real person.',
            Lead_Channel__c = channels[Math.mod(seed, channels.size())],
            Lead_Intent__c = intents[Math.mod(seed + i, intents.size())],
            Buying_Timeline__c = timelines[Math.mod(seed * 3 + i, timelines.size())],
            Budget__c = budgets[Math.mod(seed + 2 * i, budgets.size())],
            Pre_Approved__c = Math.mod(seed, 3) == 0,
            Showing_Requested__c = Math.mod(seed + i, 4) == 0,
            Property_Views__c = Math.mod(seed * 5, 16),
            Saved_Listings__c = Math.mod(seed, 6),
            First_Response_Minutes__c = responses[Math.mod(seed + i, responses.size())]
        )
    );
}
insert leads;
System.debug('Inserted ' + leads.size() + ' fictional sample leads.');
