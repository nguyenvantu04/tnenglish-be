package com.example.tnenglish.dictationworker.message;

public record DictationSentencePayload(
        Integer orderIndex,
        Double startTime,
        Double endTime,
        String audioUrl,
        String transcript
) {
}
