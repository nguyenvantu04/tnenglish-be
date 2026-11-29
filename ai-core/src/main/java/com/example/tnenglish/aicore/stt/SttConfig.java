package com.example.tnenglish.aicore.stt;

import com.example.tnenglish.aicore.core.AiEndpointValidator;

/** Cấu hình gọi provider Speech-to-Text chuẩn OpenAI-compatible ({@code /audio/transcriptions}). */
public record SttConfig(
        String transcriptionsUrl,
        String apiKey,
        String model,
        String language,
        int maxAttempts,
        long retryBackoffMillis,
        int timeoutSeconds
) {
    public static final String DEFAULT_GROQ_URL = "https://api.groq.com/openai/v1/audio/transcriptions";
    public static final String DEFAULT_MODEL = "whisper-large-v3-turbo";

    public boolean isConfigured() {
        return (apiKey != null && !apiKey.isBlank())
                || AiEndpointValidator.isLocalBaseUrl(transcriptionsUrl);
    }

    public static SttConfig of(String transcriptionsUrl, String apiKey, String model, int timeoutSeconds) {
        return new SttConfig(transcriptionsUrl, apiKey, model, "en", 3, 1500L, timeoutSeconds);
    }
}
