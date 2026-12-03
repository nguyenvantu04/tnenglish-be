package com.example.tnenglish.dto.response;

/**
 * Số ngày học liên tục (streak) tính tới hôm nay.
 */
public record StreakResponse(
        int currentStreak
) {
}
