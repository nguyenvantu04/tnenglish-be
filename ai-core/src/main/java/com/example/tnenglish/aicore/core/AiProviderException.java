package com.example.tnenglish.aicore.core;

/**
 * Ngoại lệ chuẩn của {@code tnenglish-ai-core}.
 * Từng microservice (Speaking, Shadowing, Dictation...) tự ánh xạ sang ErrorCode miền nghiệp vụ của riêng mình.
 */
public class AiProviderException extends RuntimeException {
    private final AiErrorCode code;
    private final int httpStatus;

    public AiProviderException(AiErrorCode code, String message) {
        this(code, 0, message, null);
    }

    public AiProviderException(AiErrorCode code, int httpStatus, String message) {
        this(code, httpStatus, message, null);
    }

    public AiProviderException(AiErrorCode code, String message, Throwable cause) {
        this(code, 0, message, cause);
    }

    public AiProviderException(AiErrorCode code, int httpStatus, String message, Throwable cause) {
        super(message, cause);
        this.code = code;
        this.httpStatus = httpStatus;
    }

    public AiErrorCode code() {
        return code;
    }

    public int httpStatus() {
        return httpStatus;
    }
}
