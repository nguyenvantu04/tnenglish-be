package com.example.tnenglish.controller;

import com.example.tnenglish.dto.response.ApiResponse;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.dao.DataAccessException;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.server.ResponseStatusException;

/** Narrow advice: never expose SQL errors or turn unavailable data into zero. */
@RestControllerAdvice(assignableTypes = {AdminDashboardController.class, AdminLearningOverviewController.class})
@Order(Ordered.HIGHEST_PRECEDENCE)
public class AdminDashboardErrors {
    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<ApiResponse<Void>> status(ResponseStatusException error) {
        return ResponseEntity.status(error.getStatusCode()).cacheControl(CacheControl.noStore()).body(
                ApiResponse.error("Dashboard request unavailable or invalid", error.getStatusCode().value()));
    }

    @ExceptionHandler(DataAccessException.class)
    public ResponseEntity<ApiResponse<Void>> databaseUnavailable(DataAccessException error) {
        return ResponseEntity.status(503).cacheControl(CacheControl.noStore()).body(
                ApiResponse.error("Dashboard data unavailable", 503));
    }
}
