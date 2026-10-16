package com.example.tnenglish.dto.request;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

/**
 * Tạo mới 1 WordSet (unit / chapter) bên trong 1 VocabularySet.
 */
public record WordSetCreateRequest(
        @NotBlank(message = "Tên unit không được để trống")
        @Size(max = 200, message = "Tên unit tối đa 200 ký tự")
        String name,

        @Size(max = 500, message = "Mô tả tối đa 500 ký tự")
        String description,

        @NotNull(message = "VocabularySet không được để trống")
        Long vocabularySetId,

        Integer displayOrder
) {
}
