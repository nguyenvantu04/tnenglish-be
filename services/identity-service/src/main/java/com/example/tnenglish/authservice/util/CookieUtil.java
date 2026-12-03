package com.example.tnenglish.authservice.util;

import org.springframework.http.ResponseCookie;
import org.springframework.stereotype.Component;

import java.time.Duration;

@Component
public class CookieUtil {
    public ResponseCookie createRefreshTokenCookie(String refreshToken) {
        return createRefreshTokenCookie(refreshToken, false);
    }

    public ResponseCookie createRefreshTokenCookie(String refreshToken, boolean secure) {
        return ResponseCookie.from("refresh_token", refreshToken)
                .httpOnly(true)
                .path("/")
                .secure(secure)
                .sameSite("Lax")
                .maxAge(Duration.ofDays(7))
                .build();
    }

    public ResponseCookie createAccessTokenCookie(String accessToken) {
        return createAccessTokenCookie(accessToken, false);
    }

    public ResponseCookie createAccessTokenCookie(String accessToken, boolean secure) {
        return ResponseCookie.from("access_token", accessToken)
                .httpOnly(true)
                .path("/")
                .secure(secure)
                .sameSite("Lax")
                .maxAge(Duration.ofMinutes(15))
                .build();
    }

    public ResponseCookie deleteRefreshTokenCookie() {
        return deleteRefreshTokenCookie(false);
    }

    public ResponseCookie deleteRefreshTokenCookie(boolean secure) {
        return ResponseCookie.from("refresh_token", "")
                .maxAge(0)
                .path("/")
                .httpOnly(true)
                .secure(secure)
                .sameSite("Lax")
                .build();
    }
}
