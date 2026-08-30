package com.example.tnenglish.dto.response;

import com.example.tnenglish.enums.Level;
import com.example.tnenglish.enums.Plan;

import java.time.Instant;
import java.util.List;

/**
 * Card / chi tiết bộ từ vựng trên trang Practice Vocabulary.
 * wordSetCount + totalWords phục vụ dòng "82 word sets • 1452 words".
 */
public record VocabularySetResponse(
        Long id,
        String name,
        String slug,
        String description,
        String thumbnailUrl,
        Level level,
        Plan plan,
        List<CategoryResponse> categories,
        Integer displayOrder,
        Boolean isPublished,
        long wordSetCount,
        long totalWords,
        Instant createdAt,
        Instant updatedAt,
        Instant revokedAt
) {
}
