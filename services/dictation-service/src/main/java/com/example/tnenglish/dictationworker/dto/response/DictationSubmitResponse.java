package com.example.tnenglish.dictationworker.dto.response;

import java.util.List;

public record DictationSubmitResponse(
        Double accuracy,
        String correctTranscript,
        List<WordDifference> differences,
        /**
         * Tổng hợp số lượng từ theo từng loại lỗi để FE hiển thị trực tiếp
         * (kèm tổng "N từ thừa") mà không phải tự đếm lại từ danh sách diff.
         */
        ScoreBreakdown breakdown,
        /**
         * Mốc thời gian từng từ, đã căn chỉnh theo chỉ số từ của câu.
         * <p>Trả về kèm mỗi lần nộp (kể cả khi chưa đạt điểm tuyệt đối) vì
         * response này vốn đã chứa transcript đúng — nên không rò rỉ thêm gì.
         * Giúp giao diện cho phép bấm vào từ gõ sai để nghe đúng từ đó.
         */
        List<WordTimingResponse> wordTimings
) {
    public record WordDifference(
            String type, // "CORRECT", "MISSING", "EXTRA", "SUBSTITUTED"
            String word,
            Integer position
    ) {
    }

    public record ScoreBreakdown(
            int correct,
            int missing,
            int extra,
            int substituted
    ) {
    }

    /** Trả về bản sao kèm mốc thời gian từng từ. */
    public DictationSubmitResponse withWordTimings(List<WordTimingResponse> timings) {
        return new DictationSubmitResponse(
                accuracy, correctTranscript, differences, breakdown, timings);
    }
}
