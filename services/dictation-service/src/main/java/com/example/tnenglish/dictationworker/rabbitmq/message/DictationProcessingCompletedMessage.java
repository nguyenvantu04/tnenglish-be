package com.example.tnenglish.dictationworker.rabbitmq.message;

import java.util.List;

/**
 * Kết quả thuần của media worker. Message này không chứa User/DictationLesson/
 * DictationSentence entity và có thể version hóa độc lập với persistence model.
 */
public record DictationProcessingCompletedMessage(
        Long lessonId,
        String userId,
        String status,
        String audioUrl,
        String thumbnailUrl,
        boolean subtitlesAvailable,
        List<DictationSentencePayload> sentences,
        String errorMessage
) {

    public static DictationProcessingCompletedMessage completed(
            Long lessonId,
            String userId,
            String audioUrl,
            String thumbnailUrl,
            boolean subtitlesAvailable,
            List<DictationSentencePayload> sentences) {
        return new DictationProcessingCompletedMessage(
                lessonId,
                userId,
                "COMPLETED",
                audioUrl,
                thumbnailUrl,
                subtitlesAvailable,
                sentences == null ? List.of() : List.copyOf(sentences),
                null
        );
    }

    public static DictationProcessingCompletedMessage failed(
            Long lessonId,
            String userId,
            String errorMessage) {
        return new DictationProcessingCompletedMessage(
                lessonId,
                userId,
                "FAILED",
                null,
                null,
                false,
                List.of(),
                errorMessage
        );
    }
}
