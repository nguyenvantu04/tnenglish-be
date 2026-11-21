package com.example.tnenglish.topics;

import com.example.tnenglish.dto.response.ApiResponse;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.server.ResponseStatusException;

/** Preserve retry/conflict statuses instead of the legacy catch-all converting them to 500. */
@RestControllerAdvice(basePackageClasses = TopicController.class)
@Order(Ordered.HIGHEST_PRECEDENCE)
public class TopicErrors {
    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<ApiResponse<Void>> status(ResponseStatusException error) {
        return ResponseEntity.status(error.getStatusCode()).body(ApiResponse.error(
                error.getReason() == null ? "Topic request failed" : error.getReason(), error.getStatusCode().value()));
    }
}
