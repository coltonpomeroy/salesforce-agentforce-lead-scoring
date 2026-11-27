// Removes the fictional sample leads created by load-sample-data.apex.
// Built by Sooner Tech Solutions, https://soonertechsolutions.com
delete [SELECT Id FROM Lead WHERE Company = 'Fictional Sample Data (Lead Scoring demo)'];
