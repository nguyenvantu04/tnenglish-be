package com.example.tnenglish.aicore.probe;

/** Kết quả kiểm thử thực tế endpoint STT (/audio/transcriptions với verbose_json). */
public record SttProbeResult(
        boolean ok,
        int statusCode,
        long latencyMs,
        String host,
        String requestedModel,
        boolean supportsVerboseJson,
        boolean supportsSegments,
        boolean supportsWords,
        String preview,
        String errorCode,
        String errorMessage
) {
}
