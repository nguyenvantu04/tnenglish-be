package com.example.tnenglish.dto.response;

public record ResultTokenResponse(
        String refreshToken,
        TokenResponse tokenResponse
) {
}
