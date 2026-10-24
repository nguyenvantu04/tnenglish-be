package com.example.tnenglish.common.dto;

import com.fasterxml.jackson.annotation.JsonInclude;

/** Wrapper response thống nhất cho mọi microservice TnEnglish. */
@JsonInclude(JsonInclude.Include.NON_NULL)
public record ApiResponse<T>(String message, T data, int code) {

    public static <T> ApiResponse<T> success(String message) {
        return new ApiResponse<>(message, null, 200);
    }

    public static <T> ApiResponse<T> success(String message, T data) {
        return new ApiResponse<>(message, data, 200);
    }

    public static <T> ApiResponse<T> error(String message, int code) {
        return new ApiResponse<>(message, null, code);
    }
}
