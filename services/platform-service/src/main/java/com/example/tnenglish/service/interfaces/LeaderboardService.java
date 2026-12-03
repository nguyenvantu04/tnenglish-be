package com.example.tnenglish.service.interfaces;

import com.example.tnenglish.dto.response.WeeklyLeaderboardResponse;

public interface LeaderboardService {
    WeeklyLeaderboardResponse getWeeklyLeaderboard(int limit);
}
