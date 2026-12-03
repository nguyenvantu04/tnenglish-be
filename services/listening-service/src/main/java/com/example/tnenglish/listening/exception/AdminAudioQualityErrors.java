package com.example.tnenglish.listening.exception;

import com.example.tnenglish.listening.controller.AdminDictationController;

import com.example.tnenglish.common.dto.ApiResponse;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.server.ResponseStatusException;

/** Keep actionable review conflicts (409) out of the shared runtime-error catch-all (500). */
@RestControllerAdvice(assignableTypes = AdminDictationController.class)
@Order(Ordered.HIGHEST_PRECEDENCE)
public class AdminAudioQualityErrors {
    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<ApiResponse<Void>> status(ResponseStatusException error) {
        return ResponseEntity.status(error.getStatusCode()).body(ApiResponse.error(
                error.getReason() == null ? "Không thực hiện được thao tác với bài nghe" : error.getReason(),
                error.getStatusCode().value()));
    }
}
