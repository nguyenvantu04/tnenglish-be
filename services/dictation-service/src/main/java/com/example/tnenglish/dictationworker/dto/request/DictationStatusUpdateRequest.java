package com.example.tnenglish.dictationworker.dto.request;

import com.example.tnenglish.dictationworker.enums.DictationStatus;
import jakarta.validation.constraints.NotNull;

public record DictationStatusUpdateRequest(

        @NotNull(message = "Trạng thái không được để trống")
        DictationStatus status
) {}
