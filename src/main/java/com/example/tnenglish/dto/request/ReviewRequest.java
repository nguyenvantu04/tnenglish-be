package com.example.tnenglish.dto.request;

import com.example.tnenglish.enums.ReviewQuality;
import jakarta.validation.constraints.NotNull;

public record ReviewRequest(
        @NotNull(message = "Mức độ trả lời không được để trống")
        ReviewQuality quality
) {
}
