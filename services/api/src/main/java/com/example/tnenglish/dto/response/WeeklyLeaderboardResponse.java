package com.example.tnenglish.dto.response;

import java.time.LocalDate;
import java.util.List;

public record WeeklyLeaderboardResponse(
        LocalDate from,
        LocalDate to,
        List<WeeklyLeaderboardEntryResponse> topUsers,
        WeeklyLeaderboardEntryResponse currentUser
) {
}
