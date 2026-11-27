// Rescores every open lead with the current Lead Score Factor rules.
// Built by Sooner Tech Solutions, https://soonertechsolutions.com
Database.executeBatch(new LeadRescoreBatch(), 200);
