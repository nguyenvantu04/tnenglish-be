package com.example.tnenglish.dto.request;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;


public record StudyMinutesRequest(
        @NotNull(message = "Số phút không được để trống")
        @Min(value = 1, message = "Số phút tối thiểu là 1")
        @Max(value = 1440, message = "Số phút tối đa là 1440 (1 ngày)")
        Integer minutes
) {
}
