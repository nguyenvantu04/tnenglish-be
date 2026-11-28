package com.example.tnenglish.dictationworker.dto.request;

import com.example.tnenglish.dictationworker.enums.Level;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

import java.util.List;

/**
 * Request tạo bài dictation thủ công (nhập tay từng câu 1), có thể đính kèm
 * URL YouTube hoặc tải audio riêng (cả bài hoặc từng câu) ngay sau khi tạo bản nháp.
 */
public record DictationLessonManualCreateRequest(
        @NotBlank(message = "Tiêu đề không được để trống")
        @Size(max = 255, message = "Tiêu đề tối đa 255 ký tự")
        String title,

        @Size(max = 1000, message = "Mô tả tối đa 1000 ký tự")
        String description,

        @Size(max = 500, message = "YouTube URL tối đa 500 ký tự")
        String youtubeUrl,

        Level level,

        Long categoryId,

        @Valid
        List<DictationSentenceRequest> sentences
) {
}
