package com.example.tnenglish.dto.response;


public record ProgressStatsResponse(
        long wordsLearned,
        long dueToday,
        long mastered
) {
}
