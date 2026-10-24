package com.example.tnenglish.dictationworker.dto.response;

import java.time.Instant;
import java.util.List;

public record DictationSentenceResponse(
        Long id,
        Integer orderIndex,
        Double startTime,
        Double endTime,
        String audioUrl,
        String transcript,
        /**
         * Số từ của câu (theo đúng quy tắc chấm điểm của {@code DictationScorer}).
         * <p>Trường này được trả về NGAY cả khi {@code transcript} đang bị ẩn,
         * để giao diện hiển thị được "x/N từ" mà không làm lộ nội dung đáp án.
         */
        Integer wordCount,
        /**
         * Độ dài (số ký tự) của từng từ theo đúng quy tắc chấm điểm.
         * <p>Trường này được trả về NGAY cả khi {@code transcript} đang bị ẩn,
         * để giao diện vẽ được hàng chấm tiến độ theo từng từ ("gõ tới đâu sáng
         * tới đó") mà không làm lộ nội dung đáp án — chỉ lộ độ dài từ.
         */
        List<Integer> wordLengths,
        /**
         * Danh sách từ đích đã chuẩn hoá theo đúng quy tắc chấm điểm.
         * <p>FE dùng để so khớp NGAY khi người học đang gõ (xanh/vàng/đỏ) và cho
         * phím tắt gợi ý, kể cả khi {@code transcript} còn bị ẩn.
         */
        List<String> answerWords,
        /**
         * Mốc thời gian từng từ đã căn chỉnh theo chỉ số từ của câu.
         * <p>CHỈ được trả về cho câu đã mở khoá transcript — cùng điều kiện với
         * {@code transcript}, nên không làm lộ thêm thông tin nào.
         */
        List<WordTimingResponse> wordTimings,
        Instant createdAt
) {
}
