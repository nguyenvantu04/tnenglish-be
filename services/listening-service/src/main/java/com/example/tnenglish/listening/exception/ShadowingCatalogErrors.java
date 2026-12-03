package com.example.tnenglish.listening.exception;

import com.example.tnenglish.common.dto.ApiResponse;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.server.ResponseStatusException;

@RestControllerAdvice(assignableTypes = {com.example.tnenglish.listening.controller.ShadowingCatalogController.class, com.example.tnenglish.listening.controller.ShadowingCatalogMedia.class, com.example.tnenglish.listening.controller.AdminShadowingSettingsController.class, com.example.tnenglish.listening.controller.ShadowingCategoriesController.class})
@Order(Ordered.HIGHEST_PRECEDENCE)
public class ShadowingCatalogErrors {
    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<ApiResponse<Void>> status(ResponseStatusException ex) {
        int status = ex.getStatusCode().value();
        String reason = ex.getReason();
        String message = (reason != null && !reason.isBlank())
                ? reason
                : switch (status) {
                    case 400 -> "Dữ liệu bài học không hợp lệ";
                    case 403 -> "Không có quyền truy cập";
                    case 404 -> "Không tìm thấy nội dung";
                    case 409 -> "Nội dung đã thay đổi; tải lại trước khi sửa hoặc ngừng xuất bản trước khi biên tập";
                    default -> "Chưa xử lý được yêu cầu";
                };
        return ResponseEntity.status(status).body(ApiResponse.error(message, status));
    }
}
