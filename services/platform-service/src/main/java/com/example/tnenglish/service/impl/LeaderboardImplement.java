package com.example.tnenglish.service.impl;

import com.example.tnenglish.dto.response.WeeklyLeaderboardEntryResponse;
import com.example.tnenglish.dto.response.WeeklyLeaderboardResponse;
import com.example.tnenglish.client.AuthApiClient;
import com.example.tnenglish.dto.response.InternalUserSummaryView;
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
import java.util.Map;
import java.util.function.Function;
import java.util.stream.Collectors;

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
    AuthApiClient authApiClient;

    @Override
    public WeeklyLeaderboardResponse getWeeklyLeaderboard(int limit) {
        int safeLimit = normalizeLimit(limit);
        LocalDate to = LocalDate.now(ZONE);
        LocalDate from = to.minusDays(6);

        List<WeeklyStudyMinutesLeaderboardRow> rows = userDailyActivityRepository
                .findWeeklyStudyMinutesLeaderboardRows(from, to);

        String currentUserId = currentUserProvider.getCurrentUserId();
        InternalUserSummaryView currentUserSummary = authApiClient.getSummary(currentUserId);
        List<WeeklyLeaderboardEntryResponse> rankedEntries = buildRankedEntries(rows, currentUserId);
        List<WeeklyLeaderboardEntryResponse> topUsers = rankedEntries.stream().limit(safeLimit).toList();
        WeeklyLeaderboardEntryResponse currentUserEntry = rankedEntries.stream()
                .filter(WeeklyLeaderboardEntryResponse::currentUser)
                .findFirst()
                .orElseGet(() -> new WeeklyLeaderboardEntryResponse(
                        null,
                        currentUserId,
                        currentUserSummary == null ? null : currentUserSummary.userName(),
                        currentUserSummary == null ? null : currentUserSummary.avatarUrl(),
                        0L,
                        true
                ));

        return new WeeklyLeaderboardResponse(from, to, topUsers, currentUserEntry);
    }

    private List<WeeklyLeaderboardEntryResponse> buildRankedEntries(
            List<WeeklyStudyMinutesLeaderboardRow> rows,
            String currentUserId
    ) {
        // Enrich userName/avatarUrl + lọc user đã deactivate qua auth-service (1 batch call).
        Map<String, InternalUserSummaryView> summaries = authApiClient
                .getBatch(rows.stream().map(WeeklyStudyMinutesLeaderboardRow::getUserId).toList())
                .stream()
                .filter(summary -> summary == null || !Boolean.TRUE.equals(summary.deactivated()))
                .collect(Collectors.toMap(InternalUserSummaryView::id, Function.identity(), (a, b) -> a));

        List<WeeklyLeaderboardEntryResponse> entries = new ArrayList<>();
        long previousMinutes = Long.MIN_VALUE;
        int previousRank = 0;

        for (int index = 0; index < rows.size(); index++) {
            WeeklyStudyMinutesLeaderboardRow row = rows.get(index);
            InternalUserSummaryView summary = summaries.get(row.getUserId());
            if (summary == null) {
                continue; // user đã deactivate (auth-service lọc) — bỏ khỏi bảng vàng.
            }
            long totalMinutes = row.getTotalStudyMinutes() == null ? 0L : row.getTotalStudyMinutes();
            int rank = totalMinutes == previousMinutes ? previousRank : index + 1;

            entries.add(new WeeklyLeaderboardEntryResponse(
                    rank,
                    row.getUserId(),
                    summary.userName(),
                    summary.avatarUrl(),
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
