package com.example.tnenglish.dto.request;

import jakarta.validation.constraints.Size;

public record CategoryUpdateRequest(
        @Size(max = 100, message = "Tên chủ đề tối đa 100 ký tự")
        String name,

        @Size(max = 500, message = "Mô tả tối đa 500 ký tự")
        String description
) {
}
