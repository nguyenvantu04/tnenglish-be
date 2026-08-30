package com.example.tnenglish.dto.response;

public record WeeklyLeaderboardEntryResponse(
        Integer rank,
        String userId,
        String userName,
        String avatarUrl,
        Long totalStudyMinutes,
        boolean currentUser
) {
}
