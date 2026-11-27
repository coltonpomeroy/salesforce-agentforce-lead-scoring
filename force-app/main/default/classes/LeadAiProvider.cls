/**
 * The seam between this app and any generative AI service. Swap providers in
 * Lead_Score_Setting__mdt (AI Mode) or inject a fake in tests.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public interface LeadAiProvider {
    /** Display name stored in AI Source, for example 'Models API'. */
    String name();

    /** Returns generated text or throws when the service is unavailable. */
    String generate(String prompt, Id leadId);
}
