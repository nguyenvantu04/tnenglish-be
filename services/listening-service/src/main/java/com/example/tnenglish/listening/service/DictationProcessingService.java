package com.example.tnenglish.listening.service;

import com.example.tnenglish.listening.enums.DictationStatus;
import com.example.tnenglish.listening.dto.DictationProcessingCompletedMessage;

/**
 * Nghiệp vụ dictation phía api — CHỈ nhận kết quả từ media worker rồi QA gate + lưu.
 *
 * <p>Api không còn tải media / transcribe / cắt khoảng lặng: những việc đó nằm ở
 * {@code dictation-service} (worker). Một luồng duy nhất, không nhánh theo mode.
 */
public interface DictationProcessingService {

    /**
     * Lưu completion event từ media worker tách rời mà không phụ thuộc JPA entity của worker.
     */
    DictationStatus saveProcessedResults(DictationProcessingCompletedMessage message);
}
