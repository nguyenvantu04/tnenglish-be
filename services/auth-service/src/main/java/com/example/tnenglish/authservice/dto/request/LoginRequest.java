package com.example.tnenglish.authservice.dto.request;

import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record LoginRequest(
        @Email(message = "Email phải đúng định dạng")
        @NotBlank(message = "Email không được để trống")
        @Size(max = 255, message = "Email tối đa 255 ký tự")
        String email,

        // Không ép tối thiểu 8 ký tự lúc đăng nhập: mật khẩu cũ ngắn hơn vẫn phải đăng nhập được.
        // Độ dài tối đa khớp cột lưu và chặn payload quá dài.
        @NotBlank(message = "Mật khẩu không được để trống")
        @Size(max = 100, message = "Mật khẩu tối đa 100 ký tự")
        String password
) {
}
