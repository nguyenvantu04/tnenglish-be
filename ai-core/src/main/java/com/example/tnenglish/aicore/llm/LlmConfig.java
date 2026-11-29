package com.example.tnenglish.aicore.llm;

/** Cấu hình kết nối provider LLM chuẩn OpenAI-compatible. */
public record LlmConfig(String baseUrl, String apiKey, String model) {
    public boolean isConfigured() {
        return baseUrl != null && !baseUrl.isBlank()
                && apiKey != null && !apiKey.isBlank()
                && model != null && !model.isBlank();
    }
}
