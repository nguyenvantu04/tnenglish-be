package com.example.tnenglish.authservice.dto.request;

import jakarta.validation.constraints.Size;

/** Bỏ qua được ghi nhận trên tài khoản; không gửi kèm ID hoặc dữ liệu hồ sơ khác. */
public record WelcomeRequest(
        @Size(max = 60, message = "Tên hiển thị tối đa 30 ký tự Unicode") String displayName,
        boolean skip
) {
}
