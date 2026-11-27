@IsTest
private class LeadScoreControllersTest {
    @IsTest
    static void cardLoadsRescoresAndRunsAi() {
        LeadScoringTestFactory.grantAppPermissions();
        Lead l = LeadScoringTestFactory.hotLead();
        insert l;
        LeadAiService.testProviders = new List<LeadAiProvider>{ new LeadScoringTestFactory.FakeProvider('Explained.') };
        System.runAs(new User(Id = UserInfo.getUserId())) {
            LeadScoreController.Card card = LeadScoreController.getCard(l.Id);
            Assert.areEqual(100, card.result.score);
            Assert.isNotNull(card.aiMode);
            Assert.areEqual(100, LeadScoreController.rescore(l.Id).result.score);
            Assert.areEqual('Explained.', LeadScoreController.explain(l.Id).text);
            Assert.areEqual('Explained.', LeadScoreController.draft(l.Id, 'SMS').text);
            Assert.areEqual('Explained.', LeadScoreController.getCard(l.Id).aiExplanation);
        }
    }

    @IsTest
    static void dashboardAggregates() {
        LeadScoringTestFactory.grantAppPermissions();
        Lead noChannel = LeadScoringTestFactory.coldLead();
        noChannel.Lead_Channel__c = null;
        insert new List<Lead>{ LeadScoringTestFactory.hotLead(), LeadScoringTestFactory.hotLead(), LeadScoringTestFactory.coldLead(), noChannel };
        LeadScoreDashboardController.Dashboard d;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            d = LeadScoreDashboardController.getDashboard();
        }
        Assert.areEqual(4, d.scored);
        Assert.areEqual(50.0, d.averageScore);
        Assert.areEqual(2, d.grades[0].count, 'two A leads');
        Assert.areEqual(2, d.grades[3].count, 'two D leads');
        Assert.areEqual(10, d.histogram.size());
        Assert.areEqual(2, d.histogram[9].count);
        Assert.areEqual(2, d.histogram[0].count);
        Assert.areEqual(3, d.byChannel.size());
        Assert.areEqual(100, d.hotLeads[0].score);
    }

    @IsTest
    static void emptyDashboard() {
        LeadScoringTestFactory.grantAppPermissions();
        LeadScoreDashboardController.Dashboard d;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            d = LeadScoreDashboardController.getDashboard();
        }
        Assert.areEqual(0, d.scored);
        Assert.isNull(d.averageScore);
    }
}
