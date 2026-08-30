package com.example.tnenglish.service.impl;

import com.example.tnenglish.dto.response.WeeklyLeaderboardEntryResponse;
import com.example.tnenglish.dto.response.WeeklyLeaderboardResponse;
import com.example.tnenglish.entity.User;
import com.example.tnenglish.repository.UserDailyActivityRepository;
import com.example.tnenglish.repository.projection.WeeklyStudyMinutesLeaderboardRow;
import com.example.tnenglish.service.interfaces.LeaderboardService;
import com.example.tnenglish.util.CurrentUserProvider;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.List;

@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
@Transactional(readOnly = true)
public class LeaderboardImplement implements LeaderboardService {

    static final ZoneId ZONE = ZoneId.of("Asia/Saigon");
    static final int DEFAULT_LIMIT = 5;
    static final int MAX_LIMIT = 10;

    UserDailyActivityRepository userDailyActivityRepository;
    CurrentUserProvider currentUserProvider;

    @Override
    public WeeklyLeaderboardResponse getWeeklyLeaderboard(int limit) {
        int safeLimit = normalizeLimit(limit);
        LocalDate to = LocalDate.now(ZONE);
        LocalDate from = to.minusDays(6);

        List<WeeklyStudyMinutesLeaderboardRow> rows = userDailyActivityRepository
                .findWeeklyStudyMinutesLeaderboardRows(from, to);

        User currentUser = currentUserProvider.getCurrentUser();
        List<WeeklyLeaderboardEntryResponse> rankedEntries = buildRankedEntries(rows, currentUser.getId());
        List<WeeklyLeaderboardEntryResponse> topUsers = rankedEntries.stream().limit(safeLimit).toList();
        WeeklyLeaderboardEntryResponse currentUserEntry = rankedEntries.stream()
                .filter(WeeklyLeaderboardEntryResponse::currentUser)
                .findFirst()
                .orElseGet(() -> new WeeklyLeaderboardEntryResponse(
                        null,
                        currentUser.getId(),
                        currentUser.getUserName(),
                        currentUser.getAvatarUrl(),
                        0L,
                        true
                ));

        return new WeeklyLeaderboardResponse(from, to, topUsers, currentUserEntry);
    }

    private List<WeeklyLeaderboardEntryResponse> buildRankedEntries(
            List<WeeklyStudyMinutesLeaderboardRow> rows,
            String currentUserId
    ) {
        List<WeeklyLeaderboardEntryResponse> entries = new ArrayList<>();
        long previousMinutes = Long.MIN_VALUE;
        int previousRank = 0;

        for (int index = 0; index < rows.size(); index++) {
            WeeklyStudyMinutesLeaderboardRow row = rows.get(index);
            long totalMinutes = row.getTotalStudyMinutes() == null ? 0L : row.getTotalStudyMinutes();
            int rank = totalMinutes == previousMinutes ? previousRank : index + 1;

            entries.add(new WeeklyLeaderboardEntryResponse(
                    rank,
                    row.getUserId(),
                    row.getUserName(),
                    row.getAvatarUrl(),
                    totalMinutes,
                    row.getUserId().equals(currentUserId)
            ));

            previousMinutes = totalMinutes;
            previousRank = rank;
        }

        return entries;
    }

    private int normalizeLimit(int limit) {
        if (limit <= 0) {
            return DEFAULT_LIMIT;
        }
        return Math.min(limit, MAX_LIMIT);
    }
}
