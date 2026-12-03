package com.example.tnenglish.dto.response;

import java.time.LocalDate;

/**
 * Hoạt động học trong 1 ngày của user. dailyGoalMinutes lấy từ profile để FE so sánh tiến độ.
 */
public record DailyActivityResponse(
        LocalDate activityDate,
        Integer newWordsLearned,
        Integer wordsReviewed,
        Integer studyMinutes,
        Boolean goalReached,
        Integer dailyGoalMinutes,
        Boolean checkedIn
) {
}
