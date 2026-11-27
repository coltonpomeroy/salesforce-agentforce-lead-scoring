/**
 * Runs a Prompt Builder template (Flex type, input "Lead") through
 * ConnectApi.EinsteinLLM. The prompt text passed in is ignored because the
 * template owns the instructions; it grounds itself on the Lead record.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class PromptTemplateProvider implements LeadAiProvider {
    private String templateName;

    public PromptTemplateProvider(String templateName) {
        this.templateName = templateName;
    }

    public String name() {
        return LeadScoreSettings.MODE_PROMPT_TEMPLATE;
    }

    public String generate(String prompt, Id leadId) {
        return extract(ConnectApi.EinsteinLLM.generateMessagesForPromptTemplate(templateName, buildInput(leadId)));
    }

    @TestVisible
    private static ConnectApi.EinsteinPromptTemplateGenerationsInput buildInput(Id leadId) {
        ConnectApi.WrappedValue leadValue = new ConnectApi.WrappedValue();
        leadValue.value = new Map<String, String>{ 'id' => leadId };
        ConnectApi.EinsteinPromptTemplateGenerationsInput input = new ConnectApi.EinsteinPromptTemplateGenerationsInput();
        input.isPreview = false;
        input.inputParams = new Map<String, ConnectApi.WrappedValue>{ 'Input:Lead' => leadValue };
        input.additionalConfig = new ConnectApi.EinsteinLlmAdditionalConfigInput();
        input.additionalConfig.applicationName = 'PromptBuilderPreview';
        return input;
    }

    @TestVisible
    private static String extract(ConnectApi.EinsteinPromptTemplateGenerationsRepresentation output) {
        if (output == null || output.generations == null || output.generations.isEmpty()) {
            throw new LeadAiService.AiUnavailableException('Prompt template returned no generation.');
        }
        return output.generations[0].text;
    }
}
