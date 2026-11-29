package com.example.tnenglish.speakingservice.integration;

import com.example.tnenglish.aicore.tts.ElevenLabsTtsAdapter;

/**
 * Giữ lại duy nhất hằng {@link #TTS_MODEL} để tương thích ngược với {@code ConversationPolicyTest}.
 * Toàn bộ tích hợp AI đã được tách theo Port/Adapter vào {@code tnenglish-ai-core} và các gateway chuyên biệt:
 * {@link SpeakingLlmGateway}, {@link SpeakingSttGateway}, {@link SpeakingTtsGateway}, {@link SpeakingRealtimeGateway}.
 */
public final class ProviderClients {
    public static final String TTS_MODEL = ElevenLabsTtsAdapter.DEFAULT_MODEL;

    private ProviderClients() {
    }
}
