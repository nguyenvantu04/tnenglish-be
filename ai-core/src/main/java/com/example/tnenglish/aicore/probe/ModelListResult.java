package com.example.tnenglish.aicore.probe;

import java.util.List;

/** Kết quả tải danh sách model từ provider OpenAI-compatible hoặc Gemini Live. */
public record ModelListResult(
        boolean ok,
        int statusCode,
        long latencyMs,
        String host,
        List<String> models,
        String errorCode,
        String errorMessage
) {
}
