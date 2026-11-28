package com.example.tnenglish.dictationworker.dto.request;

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
        String transcript,

        /**
         * Mốc thời gian từng CUE của câu, dạng JSON: {@code [{"text":"the","start":1.2,"end":1.5}]}.
         * <p>NULL nếu nguồn không có mốc theo từ. Dùng để giao diện tua đến đúng từ
         * mà người học bấm vào.
         */
        String wordTimings,

        /**
         * Đường dẫn file audio riêng cho từng câu (tuỳ chọn, ví dụ bài nhập tay tải từng file câu).
         * Chỉ chấp nhận file thuộc thư mục {@code dictation/{lessonId}/...}.
         */
        @Size(max = 500, message = "Audio URL tối đa 500 ký tự")
        String audioUrl
) {
    /** Constructor cho các nơi không có mốc thời gian theo từ và không có audio riêng. */
    public DictationSentenceRequest(
            Integer orderIndex,
            Double startTime,
            Double endTime,
            String transcript
    ) {
        this(orderIndex, startTime, endTime, transcript, null, null);
    }

    /** Constructor cho các nơi chỉ có mốc thời gian theo từ. */
    public DictationSentenceRequest(
            Integer orderIndex,
            Double startTime,
            Double endTime,
            String transcript,
            String wordTimings
    ) {
        this(orderIndex, startTime, endTime, transcript, wordTimings, null);
    }
}
