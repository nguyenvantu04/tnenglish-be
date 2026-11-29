package com.example.tnenglish.aicore.probe;

/** Kết quả kiểm thử kết nối Azure Speech Pronunciation Assessment. */
public record AzureProbeResult(
        boolean ok,
        int statusCode,
        long latencyMs,
        String region,
        String message,
        String errorCode
) {
}
