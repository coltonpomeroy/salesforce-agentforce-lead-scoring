/**
 * Grade bands and AI settings from Lead_Score_Setting__mdt (Default record),
 * plus the active scoring rules from Lead_Score_Factor__mdt.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class LeadScoreSettings {
    public static final String MODE_OFF = 'Off';
    public static final String MODE_MODELS_API = 'Models API';
    public static final String MODE_PROMPT_TEMPLATE = 'Prompt Template';
    public static final String DEFAULT_MODEL = 'sfdc_ai__DefaultGPT4OmniMini';

    @TestVisible
    private static Lead_Score_Setting__mdt testSetting;
    @TestVisible
    private static List<Lead_Score_Factor__mdt> testFactors;

    public static Lead_Score_Setting__mdt get() {
        if (testSetting != null) {
            return testSetting;
        }
        Lead_Score_Setting__mdt s = Lead_Score_Setting__mdt.getInstance('Default');
        return s == null ? new Lead_Score_Setting__mdt(Grade_A_Min__c = 75, Grade_B_Min__c = 55, Grade_C_Min__c = 35, AI_Mode__c = MODE_OFF) : s;
    }

    public static List<Lead_Score_Factor__mdt> activeFactors() {
        List<Lead_Score_Factor__mdt> source = testFactors != null ? testFactors : Lead_Score_Factor__mdt.getAll().values();
        List<Lead_Score_Factor__mdt> result = new List<Lead_Score_Factor__mdt>();
        for (Lead_Score_Factor__mdt f : source) {
            if (f.Active__c == true && String.isNotBlank(f.Field_API_Name__c) && f.Points__c != null) {
                result.add(f);
            }
        }
        return result;
    }

    public static String grade(Integer score) {
        Lead_Score_Setting__mdt s = get();
        if (score >= value(s.Grade_A_Min__c, 75)) {
            return 'A';
        }
        if (score >= value(s.Grade_B_Min__c, 55)) {
            return 'B';
        }
        if (score >= value(s.Grade_C_Min__c, 35)) {
            return 'C';
        }
        return 'D';
    }

    public static String aiMode() {
        String mode = get().AI_Mode__c;
        return String.isBlank(mode) ? MODE_OFF : mode;
    }

    public static String modelName() {
        String model = get().Model_Name__c;
        return String.isBlank(model) ? DEFAULT_MODEL : model;
    }

    public static String promptTemplateName() {
        return get().Prompt_Template_Name__c;
    }

    private static Integer value(Decimal d, Integer fallback) {
        return d == null ? fallback : d.intValue();
    }
}
