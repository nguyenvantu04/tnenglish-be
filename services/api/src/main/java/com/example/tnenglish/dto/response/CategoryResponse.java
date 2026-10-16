package com.example.tnenglish.dto.response;

import java.time.Instant;

public record CategoryResponse(
        Long id,
        String name,
        String slug,
        String description,
        Instant createdAt,
        Instant updatedAt,
        Instant revokedAt
) {
}
