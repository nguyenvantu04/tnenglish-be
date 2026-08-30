package com.example.tnenglish.dto.request;

import com.example.tnenglish.enums.Level;
import com.example.tnenglish.enums.Plan;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.Size;

import java.util.Set;

/**
 * Tạo mới 1 VocabularySet (bộ từ vựng / sách).
 * slug optional: nếu để trống, service tự sinh từ name.
 */
public record VocabularySetCreateRequest(
        @NotBlank(message = "Tên bộ từ vựng không được để trống")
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
