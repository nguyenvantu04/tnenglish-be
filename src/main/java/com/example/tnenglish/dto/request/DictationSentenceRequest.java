package com.example.tnenglish.dto.request;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

public record DictationSentenceRequest(

        @NotNull(message = "Thứ tự câu không được để trống")
        Integer orderIndex,

        @NotNull(message = "Thời gian bắt đầu không được để trống")
        Double startTime,

        @NotNull(message = "Thời gian kết thúc không được để trống")
        Double endTime,

        @NotBlank(message = "Transcript không được để trống")
        @Size(max = 2000, message = "Transcript tối đa 2000 ký tự")
        String transcript
) {
}
