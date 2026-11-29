package com.example.tnenglish.aicore.probe;

/** Kết quả kiểm thử kết nối LLM hoặc Gemini Live (Verify-before-Save cho Admin). */
public record ConnectionProbeResult(
        boolean ok,
        int statusCode,
        long latencyMs,
        String provider,
        String host,
        String requestedModel,
        String resolvedModel,
        boolean jsonModeSupported,
        String preview,
        String errorCode,
        String errorMessage
) {
}
