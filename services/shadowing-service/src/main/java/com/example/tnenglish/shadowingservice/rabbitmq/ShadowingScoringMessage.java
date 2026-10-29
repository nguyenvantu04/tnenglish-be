package com.example.tnenglish.shadowingservice.rabbitmq;

/**
 * Job chấm điểm một bản ghi shadowing — service publish ngay sau khi transaction
 * lưu attempt PENDING commit xong, consumer trong CHÍNH service này tiêu thụ.
 * Transcript nhúng sẵn để lúc chấm không phụ thuộc api có đang chạy hay không.
 */
public record ShadowingScoringMessage(
        Long attemptId,
        String userId,
        Long lessonId,
        Long sentenceId,
        /** Transcript câu gốc (đề bài) — lấy từ api lúc submit. */
        String transcript,
        /** Tên file bản ghi đã lưu trong thư mục upload của service. */
        String audioFileName,
        /** Content-Type bản ghi gốc (để gửi đúng cho Groq khi không transcode được). */
        String mimeType,
        /** Engine người dùng chọn, mặc định whisper cho message cũ. */
        String requestedScorer,
        /** Snapshot quyền Premium đã kiểm tra tại lúc submit, không nhận từ client. */
        boolean allowFallback) {
}
