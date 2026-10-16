package com.example.tnenglish.dto.response;

public record TokenResponse(
         String accessToken,
         String tokenType,
         Long expiresIn
) {
}
