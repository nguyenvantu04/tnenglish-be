package com.example.tnenglish.repository.projection;

/** Hàng leaderboard: chỉ userId + phút — tên/ảnh enrich từ auth-service. */
public interface WeeklyStudyMinutesLeaderboardRow {
    String getUserId();

    Long getTotalStudyMinutes();
}
