package com.example.tnenglish.dictationworker.dto.request;

import com.example.tnenglish.dictationworker.enums.Level;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.Size;

import java.util.List;

public record DictationLessonUpdateRequest(

        @NotBlank(message = "Tiêu đề không được để trống")
        @Size(max = 255, message = "Tiêu đề tối đa 255 ký tự")
        String title,

        @Size(max = 1000, message = "Mô tả tối đa 1000 ký tự")
        String description,

        @Size(max = 500, message = "YouTube URL tối đa 500 ký tự")
        String youtubeUrl,

        Level level,

        /** Chủ đề của bài (bảng categories). Null = giữ nguyên chủ đề cũ. */
        Long categoryId,

        @NotEmpty(message = "Danh sách câu không được để trống")
        @Valid
        List<DictationSentenceRequest> sentences
) {
    public DictationLessonUpdateRequest(
            String title,
            String description,
            Level level,
            Long categoryId,
            List<DictationSentenceRequest> sentences
    ) {
        this(title, description, null, level, categoryId, sentences);
    }
}
