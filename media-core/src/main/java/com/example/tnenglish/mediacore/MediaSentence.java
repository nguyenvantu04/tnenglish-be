package com.example.tnenglish.mediacore;

import java.util.List;

/** Một câu học liệu đã tách và căn chỉnh mốc thời gian (dùng chung cho Dictation và Shadowing). */
public record MediaSentence(
        int orderIndex,
        double startTime,
        double endTime,
        String transcript,
        List<MediaWordTiming> wordTimings
) {
}
