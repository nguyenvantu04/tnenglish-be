package com.example.tnenglish.aicore.llm;

/** Yêu cầu gọi LLM độc lập với provider cụ thể. */
public record LlmRequest(
        String systemInstruction,
        String userContent,
        boolean jsonOutput,
        int maxTokens,
        int maxResponseChars,
        double temperature,
        int timeoutSeconds
) {
    public static LlmRequest jsonEvaluation(String systemInstruction, String userContent, int maxTokens) {
        return new LlmRequest(systemInstruction, userContent, true, maxTokens, 16000, 0.2, 30);
    }
}
