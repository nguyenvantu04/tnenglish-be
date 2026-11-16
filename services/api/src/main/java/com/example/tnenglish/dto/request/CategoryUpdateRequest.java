package com.example.tnenglish.dto.request;

import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

public record CategoryUpdateRequest(
        // Null preserves the existing name; an explicit value must contain non-whitespace text.
        @Pattern(regexp = "(?s).*\\S.*", message = "Tên chủ đề không được để trống")
        @Size(max = 100, message = "Tên chủ đề tối đa 100 ký tự")
        String name,

        @Size(max = 500, message = "Mô tả tối đa 500 ký tự")
        String description
) {
}
