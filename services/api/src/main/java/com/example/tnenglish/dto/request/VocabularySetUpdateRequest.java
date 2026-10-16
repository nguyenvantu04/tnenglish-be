package com.example.tnenglish.dto.request;

import com.example.tnenglish.enums.Level;
import com.example.tnenglish.enums.Plan;
import jakarta.validation.constraints.Size;

import java.util.Set;

/**
 * Cập nhật VocabularySet. Mọi field optional (chỉ field non-null mới được áp dụng).
 * categoryIds: nếu khác null sẽ thay thế toàn bộ tập category hiện tại.
 */
public record VocabularySetUpdateRequest(
        @Size(max = 200, message = "Tên bộ từ vựng tối đa 200 ký tự")
        String name,

        @Size(max = 200, message = "Slug tối đa 200 ký tự")
        String slug,

        @Size(max = 1000, message = "Mô tả tối đa 1000 ký tự")
        String description,

        String thumbnailUrl,

        Level level,

        Plan plan,

        Set<Long> categoryIds,

        Integer displayOrder,

        Boolean isPublished
) {
}
