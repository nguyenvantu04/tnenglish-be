package com.example.tnenglish.dto.request;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record DictationSubmitRequest(

        @NotBlank(message = "Câu trả lời không được để trống")
        @Size(max = 2000, message = "Câu trả lời tối đa 2000 ký tự")
        String userAnswer
) {
}
