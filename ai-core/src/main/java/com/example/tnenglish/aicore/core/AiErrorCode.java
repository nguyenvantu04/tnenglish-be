package com.example.tnenglish.aicore.core;

/** Mã lỗi chuẩn hóa khi gọi các AI provider từ xa. */
public enum AiErrorCode {
    MISSING_CONFIG,
    INVALID_URL,
    PAYLOAD_TOO_LARGE,
    INTERRUPTED,
    INVALID_RESPONSE,
    PROVIDER_UNAVAILABLE
}
