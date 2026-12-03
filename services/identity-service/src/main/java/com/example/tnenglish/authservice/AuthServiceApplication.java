package com.example.tnenglish.authservice;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;

/**
 * Microservice Identity của TnEnglish — sở hữu toàn bộ dữ liệu tài khoản:
 * bảng {@code users} (credentials + profile + premium + role) và {@code refresh_token}
 * trong database riêng {@code tnenglish_auth}.
 *
 * <p>Trách nhiệm: đăng nhập/đăng ký/refresh/logout (JWT HS512 dùng chung), OAuth2 Google,
 * profile {@code /users/me}, quản trị user {@code /admin/users/**}, và bộ internal API
 * {@code /internal/users/**} cho api đọc summary/batch, cấp premium, deactivate.
 * Các service khác KHÔNG giữ bảng users — chỉ tham chiếu userId từ JWT claims.
 */
@SpringBootApplication
public class AuthServiceApplication {

    public static void main(String[] args) {
        SpringApplication.run(AuthServiceApplication.class, args);
    }
}
