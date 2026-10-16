package com.example.tnenglish.rabbitmq.message;

import com.example.tnenglish.entity.DictationLesson;
import com.example.tnenglish.entity.DictationSentence;

import java.util.List;

/**
 * Kết quả của bước xử lý file (audio/thumbnail/subtitle/split).
 * Dùng để truyền giữa bước non-transactional và bước @Transactional.
 */
public record DictationProcessingResult(
        DictationLesson lesson,
        String audioUrl,
        String thumbnailUrl,
        List<DictationSentence> sentences,
        boolean subtitlesAvailable
) {
}
