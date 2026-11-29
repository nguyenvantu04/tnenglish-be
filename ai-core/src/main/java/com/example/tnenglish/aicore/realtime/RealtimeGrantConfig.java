package com.example.tnenglish.aicore.realtime;

/** Cấu hình cấp ephemeral token cho kết nối giọng nói realtime (Gemini Live). */
public record RealtimeGrantConfig(
        String baseUrl,
        String apiKey,
        String model,
        String defaultWebsocketUrl
) {
    public boolean isConfigured() {
        return apiKey != null && !apiKey.isBlank() && model != null && !model.isBlank();
    }
}
