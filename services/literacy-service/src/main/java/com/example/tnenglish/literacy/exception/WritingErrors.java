package com.example.tnenglish.literacy.exception;
import com.example.tnenglish.common.dto.ApiResponse;
import java.util.Map;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;
import org.springframework.dao.DataAccessException;
@RestControllerAdvice(assignableTypes = {com.example.tnenglish.literacy.controller.WritingController.class, com.example.tnenglish.literacy.controller.WritingCategoriesController.class, com.example.tnenglish.literacy.controller.WritingTaskTypesController.class})
@Order(Ordered.HIGHEST_PRECEDENCE)
public class WritingErrors {
 @ExceptionHandler(WritingFailure.class) ResponseEntity<?> failure(WritingFailure e){return ResponseEntity.status(e.status).header("X-Domain-Code",e.code).header("Cache-Control","no-store").body(new ApiResponse<>(e.code,Map.of("errorCode",e.code),e.status));}
 @ExceptionHandler(ResponseStatusException.class) ResponseEntity<?> status(ResponseStatusException e){return failure(new WritingFailure(e.getStatusCode().value(),"WRITING_REQUEST_REJECTED"));}
 @ExceptionHandler({HttpMessageNotReadableException.class,MethodArgumentTypeMismatchException.class,IllegalArgumentException.class}) ResponseEntity<?> invalid(Exception e){return failure(new WritingFailure(400,"WRITING_REQUEST_INVALID"));}
 @ExceptionHandler(DataAccessException.class) ResponseEntity<?> database(DataAccessException e){return failure(new WritingFailure(503,"WRITING_STORAGE_UNAVAILABLE"));}
}
