package com.example.tnenglish.authservice.dto.response;

public record ResultTokenResponse(
        String refreshToken,
        TokenResponse tokenResponse
) {
}
