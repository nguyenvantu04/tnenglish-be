package com.example.tnenglish.authservice.controller;

import com.example.tnenglish.common.dto.ApiResponse;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.server.ResponseStatusException;

/** Preserve internal grant rejection/uncertainty statuses without exposing storage details. */
@RestControllerAdvice(assignableTypes = InternalUserController.class)
@Order(Ordered.HIGHEST_PRECEDENCE)
public class InternalPremiumErrors {
    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<ApiResponse<Void>> status(ResponseStatusException error) {
        return ResponseEntity.status(error.getStatusCode()).cacheControl(CacheControl.noStore())
                .body(ApiResponse.error("Internal user request rejected or unavailable", error.getStatusCode().value()));
    }
}
