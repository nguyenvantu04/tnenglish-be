package com.example.tnenglish.aicore.pronunciation;

/** Cấu hình chấm phát âm qua Azure Speech Pronunciation Assessment. */
public record PronunciationConfig(String region, String subscriptionKey, String language) {
    public boolean isConfigured() {
        return subscriptionKey != null && !subscriptionKey.isBlank();
    }

    public static PronunciationConfig enUs(String region, String subscriptionKey) {
        return new PronunciationConfig(region, subscriptionKey, "en-US");
    }
}
