package com.example.tnenglish.dto.response;

public record WordSetProgressStatsResponse(
        long totalWords,
        long mastered,
        long learning,
        long newCount,
        long dueToday
) {}
