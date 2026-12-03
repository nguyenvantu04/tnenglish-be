package com.example.tnenglish.authservice.dto.response;

public record TokenResponse(
        String accessToken,
        String tokenType,
        Long expiresIn
) {
}
