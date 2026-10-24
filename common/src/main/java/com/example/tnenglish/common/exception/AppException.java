package com.example.tnenglish.common.exception;

import lombok.Getter;

@Getter
public class AppException extends RuntimeException {

    private final ErrorCodeContract errorCode;

    public AppException(ErrorCodeContract errorCode) {
        super(errorCode.message());
        this.errorCode = errorCode;
    }

    public AppException(ErrorCodeContract errorCode, String detail) {
        super(detail != null ? detail : errorCode.message());
        this.errorCode = errorCode;
    }
}
