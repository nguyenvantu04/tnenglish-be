package com.example.tnenglish.speakingservice;

import org.springframework.boot.context.properties.ConfigurationProperties;

import java.util.List;

/**
 * Policy đề xuất, chưa được chủ dự án duyệt cho production.
 * Mặc định tắt catalog/realtime/fallback/report để không chi phí khi chưa có key.
 */
@ConfigurationProperties(prefix = "app.speaking")
public class SpeakingProperties {
    private boolean catalogEnabled = false;
    private boolean realtimeEnabled = false;
    private boolean turnBasedEnabled = false;
    private boolean reportsEnabled = false;
    private boolean newSessionsEnabled = false;
    private int dailyQuotaSeconds = 1800;
    private int reservationHoldMinutes = 20;
    private int finishingGraceSeconds = 10;
    private int tokenSkewSeconds = 15;
    private int retentionDays = 30;
    private String policyVersion = "speaking-quota-proposal-v1";
    private int maxAudioBytes = 2_000_000;
    private int maxTurnSeconds = 90;
    private String promptVersion = "speaking-conversation-v1";
    private String rubricVersion = "speaking-rubric-v1";
    private String consentVersion = "speaking-consent-2026-11";
    private String geminiApiKey = "";
    private String geminiModel = "";
    private String geminiEndpoint = "https://generativelanguage.googleapis.com";
    private String geminiWebsocket = "wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContentConstrained";
    private String groqApiKey = "";
    private String groqModel = "whisper-large-v3-turbo";
    private String textBaseUrl = "";
    private String textApiKey = "";
    private String textModel = "";
    private String elevenLabsApiKey = "";
    private String elevenLabsVoice = "";
    private String authBaseUrl = "http://localhost:8083";
    private String internalToken = "";
    private String topicsBaseUrl = "http://localhost:8081";
    private String topicsToken = "";
    private String uploadDir = "./uploads/speaking";
    private List<String> voices = List.of("Aoede", "Charon", "Fenrir", "Kore", "Puck");

    public boolean catalogEnabled() { return catalogEnabled; }
    public boolean realtimeEnabled() { return realtimeEnabled; }
    public boolean turnBasedEnabled() { return turnBasedEnabled; }
    public boolean reportsEnabled() { return reportsEnabled; }
    public boolean newSessionsEnabled() { return newSessionsEnabled; }
    public int dailyQuotaSeconds() { return dailyQuotaSeconds; }
    public int reservationHoldMinutes() { return reservationHoldMinutes; }
    public int finishingGraceSeconds() { return finishingGraceSeconds; }
    public int tokenSkewSeconds() { return tokenSkewSeconds; }
    public int retentionDays() { return retentionDays; }
    public String policyVersion() { return policyVersion; }
    public int maxAudioBytes() { return maxAudioBytes; }
    public int maxTurnSeconds() { return maxTurnSeconds; }
    public String promptVersion() { return promptVersion; }
    public String rubricVersion() { return rubricVersion; }
    public String consentVersion() { return consentVersion; }
    public String geminiApiKey() { return geminiApiKey; }
    public String geminiModel() { return geminiModel; }
    public String geminiEndpoint() { return geminiEndpoint; }
    public String geminiWebsocket() { return geminiWebsocket; }
    public String groqApiKey() { return groqApiKey; }
    public String groqModel() { return groqModel; }
    public String textBaseUrl() { return textBaseUrl; }
    public String textApiKey() { return textApiKey; }
    public String textModel() { return textModel; }
    public String elevenLabsApiKey() { return elevenLabsApiKey; }
    public String elevenLabsVoice() { return elevenLabsVoice; }
    public String authBaseUrl() { return authBaseUrl; }
    public String internalToken() { return internalToken; }
    public String topicsBaseUrl() { return topicsBaseUrl; }
    public String topicsToken() { return topicsToken; }
    public String uploadDir() { return uploadDir; }
    public List<String> voices() { return voices; }

    public void setCatalogEnabled(boolean value) { this.catalogEnabled = value; }
    public void setRealtimeEnabled(boolean value) { this.realtimeEnabled = value; }
    public void setTurnBasedEnabled(boolean value) { this.turnBasedEnabled = value; }
    public void setReportsEnabled(boolean value) { this.reportsEnabled = value; }
    public void setNewSessionsEnabled(boolean value) { this.newSessionsEnabled = value; }
    public void setDailyQuotaSeconds(int value) { this.dailyQuotaSeconds = value; }
    public void setReservationHoldMinutes(int value) { this.reservationHoldMinutes = value; }
    public void setFinishingGraceSeconds(int value) { this.finishingGraceSeconds = value; }
    public void setTokenSkewSeconds(int value) { this.tokenSkewSeconds = value; }
    public void setRetentionDays(int value) { this.retentionDays = value; }
    public void setPolicyVersion(String value) { this.policyVersion = value; }
    public void setMaxAudioBytes(int value) { this.maxAudioBytes = value; }
    public void setMaxTurnSeconds(int value) { this.maxTurnSeconds = value; }
    public void setPromptVersion(String value) { this.promptVersion = value; }
    public void setRubricVersion(String value) { this.rubricVersion = value; }
    public void setConsentVersion(String value) { this.consentVersion = value; }
    public void setGeminiApiKey(String value) { this.geminiApiKey = value; }
    public void setGeminiModel(String value) { this.geminiModel = value; }
    public void setGeminiEndpoint(String value) { this.geminiEndpoint = value; }
    public void setGeminiWebsocket(String value) { this.geminiWebsocket = value; }
    public void setGroqApiKey(String value) { this.groqApiKey = value; }
    public void setGroqModel(String value) { this.groqModel = value; }
    public void setTextBaseUrl(String value) { this.textBaseUrl = value; }
    public void setTextApiKey(String value) { this.textApiKey = value; }
    public void setTextModel(String value) { this.textModel = value; }
    public void setElevenLabsApiKey(String value) { this.elevenLabsApiKey = value; }
    public void setElevenLabsVoice(String value) { this.elevenLabsVoice = value; }
    public void setAuthBaseUrl(String value) { this.authBaseUrl = value; }
    public void setInternalToken(String value) { this.internalToken = value; }
    public void setTopicsBaseUrl(String value) { this.topicsBaseUrl = value; }
    public void setTopicsToken(String value) { this.topicsToken = value; }
    public void setUploadDir(String value) { this.uploadDir = value; }
    public void setVoices(List<String> value) { this.voices = value; }

    public boolean geminiConfigured() {
        return realtimeEnabled && geminiCredentialsConfigured();
    }

    public boolean geminiCredentialsConfigured() {
        return notBlank(geminiApiKey) && notBlank(geminiModel);
    }

    public boolean geminiFlashReady() {
        return notBlank(geminiApiKey) && notBlank(geminiEndpoint)
                && geminiEndpoint.startsWith("https://generativelanguage.googleapis.com");
    }

    public boolean groqConfigured() {
        return notBlank(groqApiKey);
    }

    public boolean textConfigured() {
        return textReady();
    }

    public boolean reportTextConfigured() {
        return reportsEnabled && textReady();
    }

    private boolean textReady() {
        return notBlank(textBaseUrl) && notBlank(textApiKey) && notBlank(textModel);
    }

    public boolean ttsConfigured() {
        return notBlank(elevenLabsApiKey) && notBlank(elevenLabsVoice);
    }

    private static boolean notBlank(String value) {
        return value != null && !value.isBlank();
    }
}
