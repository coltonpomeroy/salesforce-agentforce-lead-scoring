@IsTest
private class LeadScoringActionsTest {
    @IsTest
    static void allFourAgentActionsWork() {
        LeadScoringTestFactory.grantAppPermissions();
        Lead l = LeadScoringTestFactory.hotLead();
        insert l;
        LeadAiService.testProviders = new List<LeadAiProvider>{ new LeadScoringTestFactory.FakeProvider('Subject: Hello\nBody text') };

        System.runAs(new User(Id = UserInfo.getUserId())) {
            ScoreLeadAction.Request s = new ScoreLeadAction.Request();
            s.leadId = l.Id;
            ScoreLeadAction.Response scored = ScoreLeadAction.score(new List<ScoreLeadAction.Request>{ s })[0];
            Assert.areEqual(100, scored.score);
            Assert.areEqual('A', scored.grade);
            Assert.isNotNull(scored.topReasons);

            ExplainLeadScoreAction.Request e = new ExplainLeadScoreAction.Request();
            e.leadId = l.Id;
            ExplainLeadScoreAction.Response explained = ExplainLeadScoreAction.explain(new List<ExplainLeadScoreAction.Request>{ e })[0];
            Assert.areEqual('Fake AI', explained.source);

            SuggestNextBestActionAction.Request n = new SuggestNextBestActionAction.Request();
            n.leadId = l.Id;
            SuggestNextBestActionAction.Response next = SuggestNextBestActionAction.suggest(new List<SuggestNextBestActionAction.Request>{ n })[0];
            Assert.areEqual('Confirm the showing and send two similar listings.', next.nextBestAction);
            Assert.areEqual('A', next.grade);

            DraftFirstTouchMessageAction.Request d = new DraftFirstTouchMessageAction.Request();
            d.leadId = l.Id;
            DraftFirstTouchMessageAction.Response drafted = DraftFirstTouchMessageAction.draft(new List<DraftFirstTouchMessageAction.Request>{ d })[0];
            Assert.areEqual('Hello', drafted.subject);
            Assert.areEqual('Body text', drafted.body);
        }
    }

    @IsTest
    static void missingLeadThrows() {
        LeadScoringTestFactory.grantAppPermissions();
        Lead l = LeadScoringTestFactory.coldLead();
        insert l;
        delete l;
        ScoreLeadAction.Request s = new ScoreLeadAction.Request();
        s.leadId = l.Id;
        Boolean threw = false;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            try {
                ScoreLeadAction.score(new List<ScoreLeadAction.Request>{ s });
            } catch (AuraHandledException ex) {
                threw = true;
            }
        }
        Assert.isTrue(threw);
    }
}
