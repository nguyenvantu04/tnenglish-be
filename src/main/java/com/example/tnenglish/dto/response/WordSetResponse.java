package com.example.tnenglish.dto.response;

import java.time.Instant;

/**
 * Unit từ vựng trong 1 bộ. wordCount phục vụ hiển thị số từ của unit.
 */
public record WordSetResponse(
        Long id,
        String name,
        String description,
        Long vocabularySetId,
        String vocabularySetName,
        Integer displayOrder,
        long wordCount,
        Instant createdAt,
        Instant updatedAt,
        Instant revokedAt
) {
}
