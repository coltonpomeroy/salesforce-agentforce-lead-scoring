@IsTest
private class LeadAiServiceTest {
    private static Id insertHot() {
        Lead l = LeadScoringTestFactory.hotLead();
        insert l;
        return l.Id;
    }

    @IsTest
    static void explainUsesProviderAndSavesResult() {
        LeadScoringTestFactory.grantAppPermissions();
        Id leadId = insertHot();
        LeadScoringTestFactory.FakeProvider fake = new LeadScoringTestFactory.FakeProvider('Test is a strong lead \u2014 call today.');
        LeadAiService.testProviders = new List<LeadAiProvider>{ fake };
        LeadAiService.AiResult r;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            r = LeadAiService.explain(leadId);
        }
        Assert.isTrue(r.usedAi);
        Assert.areEqual('Fake AI', r.source);
        Assert.areEqual('Test is a strong lead, call today.', r.text, 'long dashes are removed');
        Assert.isTrue(fake.lastPrompt.contains('Score: 100 of 100, grade A'), 'prompt is grounded on the score');
        Assert.isTrue(fake.lastPrompt.contains('Do not invent'));
        Lead saved = [
            SELECT AI_Explanation__c, AI_Source__c, AI_Generated_At__c
            FROM Lead
            WHERE Id = :leadId
        ];
        Assert.areEqual('Fake AI', saved.AI_Source__c);
        Assert.isNotNull(saved.AI_Generated_At__c);
    }

    @IsTest
    static void outageFallsBackToRules() {
        LeadScoringTestFactory.grantAppPermissions();
        Id leadId = insertHot();
        LeadScoringTestFactory.FakeProvider broken = new LeadScoringTestFactory.FakeProvider('unused');
        broken.fail = true;
        LeadScoringTestFactory.FakeProvider empty = new LeadScoringTestFactory.FakeProvider('');
        LeadAiService.testProviders = new List<LeadAiProvider>{ broken, empty };
        LeadAiService.AiResult r;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            r = LeadAiService.explain(leadId);
        }
        Assert.isFalse(r.usedAi);
        Assert.areEqual(LeadAiService.SOURCE_FALLBACK, r.source);
        Assert.isTrue(r.fallbackReason.contains('returned no text'), r.fallbackReason);
        Assert.isTrue(r.text.startsWith('Test scores 100 (grade A) because the biggest factors are: ready to move now'), r.text);
        Assert.areEqual(1, broken.calls);
    }

    @IsTest
    static void draftEmailSplitsSubjectAndSmsFallback() {
        LeadScoringTestFactory.grantAppPermissions();
        Id leadId = insertHot();
        LeadAiService.testProviders = new List<LeadAiProvider>{
            new LeadScoringTestFactory.FakeProvider('Subject: Homes for you\nHi Test, thanks for reaching out.\n[Agent Name]')
        };
        LeadAiService.AiResult email;
        LeadAiService.AiResult sms;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            email = LeadAiService.draftFirstTouch(leadId, 'Email');
            LeadAiService.testProviders = new List<LeadAiProvider>();
            sms = LeadAiService.draftFirstTouch(leadId, 'SMS');
        }
        Assert.areEqual('Homes for you', email.subject);
        Assert.isTrue(email.text.startsWith('Hi Test'));
        Assert.areEqual(LeadAiService.SOURCE_FALLBACK, sms.source);
        Assert.areEqual('AI Mode is Off', sms.fallbackReason);
        Assert.isTrue(sms.text.contains('your home search'));
        Assert.isNull(sms.subject);
        Assert.isTrue([SELECT AI_Draft_Message__c FROM Lead WHERE Id = :leadId].AI_Draft_Message__c.startsWith('Hi Test, this is [Agent Name]'));
    }

    @IsTest
    static void fallbackTextCoversIntents() {
        LeadScoringEngine.Result score = LeadScoringEngine.evaluate(new Lead(LastName = 'X'));
        Assert.isTrue(
            LeadAiService.explainFallback(new Lead(LastName = 'X'), score).startsWith('This lead scores 0 (grade D) because there are no scoring signals yet')
        );
        Assert.isTrue(LeadAiService.draftFallback(new Lead(Lead_Intent__c = 'Sell'), score, 'Email').contains('selling your home'));
        Assert.isTrue(LeadAiService.draftFallback(new Lead(Lead_Intent__c = 'Rent'), score, 'Email').contains('finding a rental'));
        Assert.isTrue(LeadAiService.draftFallback(new Lead(Lead_Intent__c = 'Invest'), score, 'SMS').contains('your investment search'));
        LeadAiService.AiResult r = new LeadAiService.AiResult();
        r.text = 'Subject: Only a subject';
        LeadAiService.splitSubject(r);
        Assert.areEqual('Only a subject', r.subject);
        Assert.areEqual('', r.text);
        LeadAiService.AiResult none = new LeadAiService.AiResult();
        LeadAiService.splitSubject(none);
        Assert.isNull(none.subject);
    }

    @IsTest
    static void providerChainFollowsMode() {
        LeadScoreSettings.testSetting = new Lead_Score_Setting__mdt(
            AI_Mode__c = 'Prompt Template',
            Prompt_Template_Name__c = 'Lead_First_Touch_Draft',
            Model_Name__c = 'sfdc_ai__DefaultGPT4OmniMini'
        );
        List<LeadAiProvider> chain = LeadAiService.providers(true);
        Assert.areEqual(2, chain.size());
        Assert.areEqual(LeadScoreSettings.MODE_PROMPT_TEMPLATE, chain[0].name());
        Assert.areEqual(LeadScoreSettings.MODE_MODELS_API, chain[1].name());
        Assert.areEqual(1, LeadAiService.providers(false).size());
        LeadScoreSettings.testSetting = new Lead_Score_Setting__mdt(AI_Mode__c = 'Off');
        Assert.areEqual(0, LeadAiService.providers(true).size());
    }

    @IsTest
    static void realProvidersFailGracefullyInTests() {
        // Generative AI calls are not available inside Apex tests, so both real
        // providers must throw and the service must fall back.
        LeadScoringTestFactory.grantAppPermissions();
        Id leadId = insertHot();
        LeadScoreSettings.testSetting = new Lead_Score_Setting__mdt(
            AI_Mode__c = 'Prompt Template',
            Prompt_Template_Name__c = 'Lead_First_Touch_Draft',
            Model_Name__c = 'sfdc_ai__DefaultGPT4OmniMini'
        );
        LeadAiService.AiResult r;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            r = LeadAiService.draftFirstTouch(leadId, 'Email');
        }
        Assert.isNotNull(r.text);
        Assert.isNotNull(r.source);
    }

    @IsTest
    static void providerRequestsAndResponsesAreMapped() {
        aiplatform.ModelsAPI.createGenerations_Request req = ModelsApiProvider.buildRequest('sfdc_ai__DefaultGPT4OmniMini', 'Hello');
        Assert.areEqual('sfdc_ai__DefaultGPT4OmniMini', req.modelName);
        Assert.areEqual('Hello', req.body.prompt);
        aiplatform.ModelsAPI.createGenerations_Response res = new aiplatform.ModelsAPI.createGenerations_Response();
        res.Code200 = new aiplatform.ModelsAPI_GenerationResponse();
        res.Code200.generation = new aiplatform.ModelsAPI_GenerationRepresentation();
        res.Code200.generation.generatedText = 'Generated';
        Assert.areEqual('Generated', ModelsApiProvider.extract(res));
        try {
            ModelsApiProvider.extract(null);
            Assert.fail('Expected an exception');
        } catch (LeadAiService.AiUnavailableException e) {
            Assert.isTrue(e.getMessage().contains('no generation'));
        }

        Id fakeId = '00Q000000000001AAA';
        ConnectApi.EinsteinPromptTemplateGenerationsInput input = PromptTemplateProvider.buildInput(fakeId);
        Assert.isTrue(input.inputParams.containsKey('Input:Lead'));
        ConnectApi.EinsteinPromptTemplateGenerationsRepresentation out = new ConnectApi.EinsteinPromptTemplateGenerationsRepresentation();
        ConnectApi.EinsteinLLMGenerationItemOutput item = new ConnectApi.EinsteinLLMGenerationItemOutput();
        item.text = 'Template text';
        out.generations = new List<ConnectApi.EinsteinLLMGenerationItemOutput>{ item };
        Assert.areEqual('Template text', PromptTemplateProvider.extract(out));
        try {
            PromptTemplateProvider.extract(null);
            Assert.fail('Expected an exception');
        } catch (LeadAiService.AiUnavailableException e) {
            Assert.isTrue(e.getMessage().contains('no generation'));
        }
        Assert.areEqual('Models API', new ModelsApiProvider('m').name());
        Assert.areEqual('Prompt Template', new PromptTemplateProvider('t').name());
    }

    @IsTest
    static void deferredSavesMergeIntoOneUpdate() {
        LeadScoringTestFactory.grantAppPermissions();
        Id leadId = insertHot();
        LeadAiService.testProviders = new List<LeadAiProvider>{ new LeadScoringTestFactory.FakeProvider('Grounded text.') };
        System.runAs(new User(Id = UserInfo.getUserId())) {
            LeadAiService.deferSaves();
            LeadAiService.explain(leadId);
            LeadAiService.draftFirstTouch(leadId, 'SMS');
            Lead before = [SELECT AI_Explanation__c FROM Lead WHERE Id = :leadId];
            Assert.isNull(before.AI_Explanation__c, 'nothing is saved until commit');
            LeadAiService.commitPending();
        }
        Lead saved = [SELECT AI_Explanation__c, AI_Draft_Message__c FROM Lead WHERE Id = :leadId];
        Assert.areEqual('Grounded text.', saved.AI_Explanation__c);
        Assert.areEqual('Grounded text.', saved.AI_Draft_Message__c);
    }
}
