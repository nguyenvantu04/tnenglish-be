package com.example.tnenglish.vocabularyservice.topics;

import com.example.tnenglish.common.dto.ApiResponse;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.server.ResponseStatusException;

@RestControllerAdvice(basePackages = "com.example.tnenglish.vocabularyservice.topics")
@Order(Ordered.HIGHEST_PRECEDENCE)
public class TopicErrors {
    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<ApiResponse<Void>> status(ResponseStatusException error) {
        return ResponseEntity.status(error.getStatusCode()).body(ApiResponse.error(
                error.getReason() == null ? "Topic request failed" : error.getReason(), error.getStatusCode().value()));
    }
}
