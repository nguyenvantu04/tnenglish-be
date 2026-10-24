package com.example.tnenglish.dictationworker.dto.request;

import com.example.tnenglish.dictationworker.enums.Level;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/**
 * Request để admin chỉ cần nhập YouTube URL,
 * hệ thống sẽ tự động tải audio + phụ đề, parse và tách thành các câu dictation.
 */
public record DictationLessonAutoCreateRequest(

        @NotBlank(message = "YouTube URL không được để trống")
        String youtubeUrl,

        /**
         * Tiêu đề admin nhập thủ công. Nếu trống, backend sẽ thử lấy title từ yt-dlp.
         */
        @Size(max = 255, message = "Tiêu đề tối đa 255 ký tự")
        String title,

        Level level,

        /**
         * Chủ đề của bài (bảng categories). Có thể null.
         */
        Long categoryId
) {}
