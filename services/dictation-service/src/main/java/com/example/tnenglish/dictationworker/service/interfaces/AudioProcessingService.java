package com.example.tnenglish.dictationworker.service.interfaces;

/**
 * Tiện ích YouTube còn lại của api.
 *
 * <p>Mọi việc xử lý media (tải audio/thumbnail/phụ đề, Groq Whisper, phát hiện khoảng lặng,
 * snap biên câu) đều nằm ở {@code dictation-service} — worker là CHỦ DUY NHẤT của thuật toán
 * media, nên api không còn bản sao nào để lệch.
 */
public interface AudioProcessingService {

    /**
     * Lấy tiêu đề video YouTube để đặt tên bài dictation.
     *
     * @return tiêu đề đã làm sạch; {@code null} nếu không lấy được (không ném lỗi).
     */
    String fetchYoutubeTitle(String youtubeUrl);
}
