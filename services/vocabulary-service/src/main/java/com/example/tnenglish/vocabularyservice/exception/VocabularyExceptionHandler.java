package com.example.tnenglish.vocabularyservice.exception;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.common.exception.ErrorCodeContract;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;

@RestControllerAdvice
@Order(Ordered.HIGHEST_PRECEDENCE)
public class VocabularyExceptionHandler {

    @ExceptionHandler(AppException.class)
    ResponseEntity<ApiResponse<Void>> handleApp(AppException ex) {
        ErrorCodeContract code = ex.getErrorCode();
        String domain = code instanceof VocabularyErrorCode vocabularyCode
                ? vocabularyCode.domainCode()
                : "APP_ERROR";
        return ResponseEntity.status(code.httpStatus())
                .header("X-Domain-Code", domain)
                .body(ApiResponse.error(ex.getMessage(), code.httpStatus()));
    }

    @ExceptionHandler({
            MethodArgumentTypeMismatchException.class,
            HttpMessageNotReadableException.class,
            MethodArgumentNotValidException.class
    })
    ResponseEntity<ApiResponse<Void>> handleMalformed(Exception ex) {
        VocabularyErrorCode code = VocabularyErrorCode.REQUEST_INVALID;
        return ResponseEntity.status(code.httpStatus())
                .header("X-Domain-Code", code.domainCode())
                .body(ApiResponse.error(code.message(), code.httpStatus()));
    }

    @ExceptionHandler(AccessDeniedException.class)
    ResponseEntity<ApiResponse<Void>> handleDenied(AccessDeniedException ex) {
        return ResponseEntity.status(403)
                .header("X-Domain-Code", "FORBIDDEN")
                .body(ApiResponse.error("Không có quyền truy cập", 403));
    }
}
