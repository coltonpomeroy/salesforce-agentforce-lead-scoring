@IsTest
private class LeadScoringEngineTest {
    @IsTest
    static void hotLeadScoresAWithReasons() {
        Lead l = LeadScoringTestFactory.hotLead();
        insert l;
        l = [
            SELECT Lead_Score__c, Lead_Grade__c, Top_Reasons__c, Score_Reasons__c, Next_Best_Action__c, Score_Updated_At__c
            FROM Lead
            WHERE Id = :l.Id
        ];
        // 20 referral + 10 buy + 25 now + 12 budget + 12 pre approved + 10 showing + 6 views + 5 saved + 5 fast = 105, clamped
        Assert.areEqual(100, l.Lead_Score__c);
        Assert.areEqual('A', l.Lead_Grade__c);
        Assert.isTrue(l.Top_Reasons__c.startsWith('+25 Ready to move now'), l.Top_Reasons__c);
        List<LeadScoringEngine.Reason> reasons = (List<LeadScoringEngine.Reason>) JSON.deserialize(l.Score_Reasons__c, List<LeadScoringEngine.Reason>.class);
        Assert.areEqual(9, reasons.size(), 'one reason per factor group');
        Assert.areEqual('Confirm the showing and send two similar listings.', l.Next_Best_Action__c);
        Assert.isNotNull(l.Score_Updated_At__c);
    }

    @IsTest
    static void coldLeadScoresDAndNegativePointsCount() {
        Lead l = LeadScoringTestFactory.coldLead();
        insert l;
        l = [
            SELECT Lead_Score__c, Lead_Grade__c, Top_Reasons__c, Next_Best_Action__c
            FROM Lead
            WHERE Id = :l.Id
        ];
        // 5 open house + 2 rent - 5 browsing - 8 slow = -6, clamped to 0
        Assert.areEqual(0, l.Lead_Score__c);
        Assert.areEqual('D', l.Lead_Grade__c);
        Assert.isTrue(l.Top_Reasons__c.contains('-8 First response took over an hour'));
        Assert.isTrue(l.Next_Best_Action__c.startsWith('Add to a long term nurture'));
    }

    @IsTest
    static void onlyBestMatchPerGroupAndBetweenBounds() {
        Lead l = new Lead(LastName = 'Budget', Company = 'Fictional Test Co', Budget__c = 250000, Property_Views__c = 9);
        LeadScoringEngine.Result r = LeadScoringEngine.evaluate(l);
        // 250K hits the 250K to 500K band (+8) only; 9 views hits "some" (+3) only
        Assert.areEqual(11, r.score);
        Assert.areEqual(2, r.reasons.size());
        Assert.areEqual('D', r.grade);
        Assert.areEqual('Call now. No agent response is logged yet.', r.nextBestAction);
    }

    @IsTest
    static void updatesRescoreOnlyWhenSignalsChange() {
        Lead l = LeadScoringTestFactory.coldLead();
        insert l;
        l.Buying_Timeline__c = 'Now';
        l.Lead_Intent__c = 'Sell';
        l.First_Response_Minutes__c = 4;
        update l;
        Lead saved = [
            SELECT Lead_Score__c, Lead_Grade__c, Next_Best_Action__c
            FROM Lead
            WHERE Id = :l.Id
        ];
        // 5 open house + 15 sell + 25 now + 5 fast = 50
        Assert.areEqual(50, saved.Lead_Score__c);
        Assert.areEqual('C', saved.Lead_Grade__c);
        Assert.isTrue(saved.Next_Best_Action__c.startsWith('Book a listing consultation'));

        update new Lead(Id = l.Id, Description = 'Not a scoring field');
        Assert.areEqual(50, [SELECT Lead_Score__c FROM Lead WHERE Id = :l.Id].Lead_Score__c);
    }

    @IsTest
    static void nextBestActionBranches() {
        LeadScoringEngine.Result a = new LeadScoringEngine.Result();
        a.grade = 'A';
        Lead buyer = new Lead(Lead_Intent__c = 'Buy', First_Response_Minutes__c = 2, Pre_Approved__c = false);
        Assert.isTrue(LeadScoringEngine.nextBestAction(buyer, a).startsWith('Introduce a lender'));
        buyer.Pre_Approved__c = true;
        Assert.isTrue(LeadScoringEngine.nextBestAction(buyer, a).startsWith('Offer two showing times'));
        LeadScoringEngine.Result b = new LeadScoringEngine.Result();
        b.grade = 'B';
        Assert.isTrue(LeadScoringEngine.nextBestAction(buyer, b).startsWith('Send three listings'));
    }

    @IsTest
    static void customRulesAndBadRulesAreSafe() {
        LeadScoreSettings.testFactors = new List<Lead_Score_Factor__mdt>{
            new Lead_Score_Factor__mdt(
                DeveloperName = 'Bad_Field',
                Factor__c = 'X',
                Field_API_Name__c = 'Not_A_Field__c',
                Operator__c = 'Equals',
                Match_Value__c = 'x',
                Points__c = 50,
                Active__c = true
            ),
            new Lead_Score_Factor__mdt(
                DeveloperName = 'Text_Between',
                Factor__c = 'Y',
                Field_API_Name__c = 'LastName',
                Operator__c = 'Between',
                Min_Value__c = 1,
                Points__c = 50,
                Active__c = true
            ),
            new Lead_Score_Factor__mdt(
                DeveloperName = 'City',
                Field_API_Name__c = 'City',
                Match_Value__c = 'oklahoma city',
                Points__c = 40,
                Reason__c = null,
                Active__c = true
            ),
            new Lead_Score_Factor__mdt(DeveloperName = 'Inactive', Factor__c = 'Z', Field_API_Name__c = 'City', Points__c = 99, Active__c = false)
        };
        LeadScoreSettings.testSetting = new Lead_Score_Setting__mdt(Grade_A_Min__c = 90, Grade_B_Min__c = 30, Grade_C_Min__c = 10, AI_Mode__c = null);
        LeadScoringEngine.Result r = LeadScoringEngine.evaluate(new Lead(LastName = 'Rule', City = 'Oklahoma City', First_Response_Minutes__c = 1));
        Assert.areEqual(40, r.score);
        Assert.areEqual('B', r.grade);
        Assert.areEqual('City', r.reasons[0].reason, 'blank reason falls back to the group name');
        Assert.areEqual(LeadScoreSettings.MODE_OFF, LeadScoreSettings.aiMode());
        Assert.areEqual(LeadScoreSettings.DEFAULT_MODEL, LeadScoreSettings.modelName());
        Assert.isTrue(LeadScoringEngine.requiredFields().contains('City'));
    }

    @IsTest
    static void rescoreBatchScoresEveryone() {
        LeadScoringTriggerHandler.enabled = false;
        insert LeadScoringTestFactory.hotLead();
        LeadScoringTriggerHandler.enabled = true;
        Assert.isNull([SELECT Lead_Score__c FROM Lead LIMIT 1].Lead_Score__c);
        Test.startTest();
        Database.executeBatch(new LeadRescoreBatch(), 200);
        Test.stopTest();
        Assert.areEqual(100, [SELECT Lead_Score__c FROM Lead LIMIT 1].Lead_Score__c);
    }
}
