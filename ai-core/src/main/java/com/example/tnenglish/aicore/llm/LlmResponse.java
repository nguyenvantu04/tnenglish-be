package com.example.tnenglish.aicore.llm;

/** Kết quả trả về từ LLM kèm số liệu token và định danh provider/model. */
public record LlmResponse(
        String text,
        long inputTokens,
        long outputTokens,
        String provider,
        String model
) {
}
