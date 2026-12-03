package com.example.tnenglish.literacy.exception;

import com.example.tnenglish.common.dto.ApiResponse;
import java.util.List;
import java.util.Map;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;

@RestControllerAdvice(assignableTypes = {com.example.tnenglish.literacy.controller.ReadingController.class, com.example.tnenglish.literacy.controller.ReadingCategoriesController.class})
@Order(Ordered.HIGHEST_PRECEDENCE)
public class ReadingExceptionHandler {
    @ExceptionHandler(ReadingFailure.class)
    ResponseEntity<ApiResponse<Map<String,Object>>> failure(ReadingFailure error) {
        return ResponseEntity.status(error.status).header("X-Domain-Code",error.code)
                .body(new ApiResponse<>(error.code,Map.of("errorCode",error.code,"fieldErrors",error.fieldErrors),error.status));
    }
    @ExceptionHandler(ResponseStatusException.class)
    ResponseEntity<ApiResponse<Map<String,Object>>> status(ResponseStatusException error) {
        return failure(new ReadingFailure(error.getStatusCode().value(), "READING_REQUEST_REJECTED"));
    }
    @ExceptionHandler({HttpMessageNotReadableException.class,MethodArgumentTypeMismatchException.class,IllegalArgumentException.class})
    ResponseEntity<ApiResponse<Map<String,Object>>> malformed(Exception error) {
        return failure(new ReadingFailure(400,"READING_REQUEST_INVALID"));
    }
}
