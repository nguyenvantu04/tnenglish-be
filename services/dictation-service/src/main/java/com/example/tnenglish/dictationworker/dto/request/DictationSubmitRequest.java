package com.example.tnenglish.dictationworker.dto.request;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record DictationSubmitRequest(

        @NotBlank(message = "Câu trả lời không được để trống")
        @Size(max = 2000, message = "Câu trả lời tối đa 2000 ký tự")
        String userAnswer,

        /**
         * Người học đã dùng gợi ý (chữ cái đầu / lộ từ / hiện cả câu) hay chưa.
         * <p>Kiểu {@link Boolean} có thể null để tương thích ngược với client cũ
         * chưa gửi trường này — khi null được hiểu là {@code false} (không dùng gợi ý).
         */
        Boolean assisted
) {
}
