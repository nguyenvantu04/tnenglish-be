package com.example.tnenglish.dto.request;

import jakarta.validation.constraints.Size;

/**
 * Cập nhật WordSet. Mọi field optional (chỉ field non-null mới được áp dụng).
 */
public record WordSetUpdateRequest(
        @Size(max = 200, message = "Tên unit tối đa 200 ký tự")
        String name,

        @Size(max = 500, message = "Mô tả tối đa 500 ký tự")
        String description,

        Long vocabularySetId,

        Integer displayOrder
) {
}
