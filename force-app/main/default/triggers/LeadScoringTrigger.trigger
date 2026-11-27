trigger LeadScoringTrigger on Lead(before insert, before update) {
    LeadScoringTriggerHandler.handle(Trigger.new, Trigger.isUpdate ? Trigger.oldMap : null);
}
