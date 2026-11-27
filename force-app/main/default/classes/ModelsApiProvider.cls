/**
 * Calls the Einstein Models API (aiplatform namespace) through the Einstein
 * Trust Layer. Requires Einstein generative AI to be enabled in the org.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class ModelsApiProvider implements LeadAiProvider {
    private String model;

    public ModelsApiProvider(String model) {
        this.model = model;
    }

    public String name() {
        return LeadScoreSettings.MODE_MODELS_API;
    }

    public String generate(String prompt, Id leadId) {
        return extract(new aiplatform.ModelsAPI().createGenerations(buildRequest(model, prompt)));
    }

    @TestVisible
    private static aiplatform.ModelsAPI.createGenerations_Request buildRequest(String model, String prompt) {
        aiplatform.ModelsAPI.createGenerations_Request request = new aiplatform.ModelsAPI.createGenerations_Request();
        request.modelName = model;
        aiplatform.ModelsAPI_GenerationRequest body = new aiplatform.ModelsAPI_GenerationRequest();
        body.prompt = prompt;
        request.body = body;
        return request;
    }

    @TestVisible
    private static String extract(aiplatform.ModelsAPI.createGenerations_Response response) {
        if (response == null || response.Code200 == null || response.Code200.generation == null) {
            throw new LeadAiService.AiUnavailableException('Models API returned no generation.');
        }
        return response.Code200.generation.generatedText;
    }
}
