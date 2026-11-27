package com.example.tnenglish.speakingservice;

import com.example.tnenglish.common.dto.ApiResponse;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.server.ResponseStatusException;

/** Keep intentional HTTP failures out of the shared catch-all, without exposing internal reasons. */
@RestControllerAdvice(basePackages = "com.example.tnenglish.speakingservice")
@Order(Ordered.HIGHEST_PRECEDENCE)
public class SpeakingStatusExceptionHandler {
    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<ApiResponse<Void>> handleStatus(ResponseStatusException exception) {
        int status = exception.getStatusCode().value();
        String message = switch (status) {
            case 400 -> "Dữ liệu không hợp lệ";
            case 401 -> "Chưa đăng nhập";
            case 403 -> "Không có quyền truy cập";
            case 404 -> "Không tìm thấy dữ liệu";
            case 409 -> "Dữ liệu đã thay đổi; tải lại trước khi thử lại";
            case 429 -> "Đã đạt hạn mức; vui lòng thử lại sau";
            case 503 -> "Dịch vụ phụ thuộc chưa sẵn sàng; vui lòng thử lại sau";
            default -> "Không xử lý được yêu cầu; vui lòng thử lại sau";
        };
        return ResponseEntity.status(exception.getStatusCode()).body(ApiResponse.error(message, status));
    }
}
