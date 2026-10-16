package com.example.tnenglish.dto.request;

import com.example.tnenglish.enums.DictationStatus;
import jakarta.validation.constraints.NotNull;

public record DictationStatusUpdateRequest(

        @NotNull(message = "Trạng thái không được để trống")
        DictationStatus status
) {}
