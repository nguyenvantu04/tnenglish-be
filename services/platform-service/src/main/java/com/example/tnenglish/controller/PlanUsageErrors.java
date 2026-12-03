package com.example.tnenglish.controller;

import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.dao.DataAccessException;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.server.ResponseStatusException;

import java.util.Map;

/** Keep unavailable usage and stale-price conflicts distinct; never return SQL or provider details. */
@RestControllerAdvice(assignableTypes = {PlanUsageController.class, PremiumController.class})
@Order(Ordered.HIGHEST_PRECEDENCE)
public class PlanUsageErrors {
    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<?> status(ResponseStatusException error) {
        String code = error.getStatusCode().value() == 409 ? "PLAN_CATALOG_CHANGED" : "PLAN_REQUEST_UNAVAILABLE";
        return ResponseEntity.status(error.getStatusCode()).cacheControl(CacheControl.noStore()).body(Map.of("code", code));
    }

    @ExceptionHandler(DataAccessException.class)
    public ResponseEntity<?> storage(DataAccessException error) {
        return ResponseEntity.status(503).cacheControl(CacheControl.noStore()).body(Map.of("code", "PLAN_STORAGE_UNAVAILABLE"));
    }
}
