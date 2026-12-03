package com.example.tnenglish.listening.dto.request;

import com.example.tnenglish.listening.enums.DictationStatus;
import jakarta.validation.constraints.NotNull;

public record DictationStatusUpdateRequest(

        @NotNull(message = "Trạng thái không được để trống")
        DictationStatus status
) {}
