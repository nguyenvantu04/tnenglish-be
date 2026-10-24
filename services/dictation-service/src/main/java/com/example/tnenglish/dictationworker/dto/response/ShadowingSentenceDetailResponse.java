package com.example.tnenglish.dictationworker.dto.response;

/**
 * Chi tiết MỘT câu dictation cho microservice shadowing dùng khi chấm điểm
 * (GET /dictation-lessons/sentences/{sentenceId} — public).
 * Khác với DictationSentenceResponse: luôn lộ transcript (shadowing
 * cần đọc đề bài) và kèm trạng thái bài học để service kia chặn bài chưa publish.
 */
public record ShadowingSentenceDetailResponse(
        Long id,
        Long lessonId,
        String lessonStatus,
        Integer orderIndex,
        Double startTime,
        Double endTime,
        String audioUrl,
        String transcript
) {
}
