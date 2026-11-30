package com.example.tnenglish.controller;

import com.example.tnenglish.dto.response.ApiResponse;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

import java.sql.Date;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/** Read-only overview of credited activity, not online presence or completed attempts. */
@RestController
@RequestMapping("/admin/dashboard/learning")
@PreAuthorize("hasRole('ADMIN')")
public class AdminLearningOverviewController {
    private static final ZoneId ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    private static final List<String> SKILLS = List.of(
            "VOCABULARY", "DICTATION", "SHADOWING", "SPEAKING", "READING", "WRITING");
    private final JdbcTemplate jdbc;

    public AdminLearningOverviewController(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public record Counts(long activeLearners, long trackedSessions, long activeSeconds) {}
    public record Skill(String skill, long activeLearners, long trackedSessions, long activeSeconds) {}
    public record Day(LocalDate date, long activeLearners, long trackedSessions, long activeSeconds) {}
    public record Overview(String timezone, LocalDate from, LocalDate to, Instant generatedAt,
                           Counts totals, List<Skill> skills, List<Day> days) {}
    private record Aggregate(String skill, LocalDate date, boolean skillGrouped,
                             boolean dateGrouped, Counts counts) {}

    @GetMapping
    public ResponseEntity<ApiResponse<Overview>> overview(@RequestParam(defaultValue = "7") int days) {
        if (days != 7 && days != 30) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "days must be 7 or 30");
        }
        LocalDate to = LocalDate.now(ZONE);
        LocalDate from = to.minusDays(days - 1L);
        // One aggregate statement: DISTINCT learners are not summed across skills/days.
        // Only receipts with credited time count; no user identifiers leave this endpoint.
        var rows = jdbc.query(connection -> {
            var statement = connection.prepareStatement("""
                    SELECT skill, activity_date, GROUPING(skill) AS skill_grouped,
                           GROUPING(activity_date) AS date_grouped,
                           COUNT_BIG(DISTINCT user_id) AS learners,
                           COUNT_BIG(*) AS receipts,
                           SUM(CAST(active_seconds AS bigint)) AS seconds
                    FROM dbo.learning_active_sessions
                    WHERE activity_date BETWEEN ? AND ? AND active_seconds > 0
                    GROUP BY GROUPING SETS ((skill), (activity_date), ())
                    """);
            statement.setDate(1, Date.valueOf(from));
            statement.setDate(2, Date.valueOf(to));
            statement.setQueryTimeout(5);
            return statement;
        }, (rs, index) -> new Aggregate(rs.getString("skill"),
                rs.getDate("activity_date") == null ? null : rs.getDate("activity_date").toLocalDate(),
                rs.getBoolean("skill_grouped"), rs.getBoolean("date_grouped"),
                new Counts(rs.getLong("learners"), rs.getLong("receipts"), rs.getLong("seconds"))));

        Counts empty = new Counts(0, 0, 0);
        Counts totals = empty;
        Map<String, Counts> bySkill = new HashMap<>();
        Map<LocalDate, Counts> byDay = new HashMap<>();
        for (var row : rows) {
            if (row.skillGrouped() && row.dateGrouped()) totals = row.counts();
            else if (row.dateGrouped()) bySkill.put(row.skill(), row.counts());
            else byDay.put(row.date(), row.counts());
        }
        List<Skill> skills = SKILLS.stream().map(skill -> {
            Counts counts = bySkill.getOrDefault(skill, empty);
            return new Skill(skill, counts.activeLearners(), counts.trackedSessions(), counts.activeSeconds());
        }).toList();
        List<Day> daily = new ArrayList<>();
        for (LocalDate date = from; !date.isAfter(to); date = date.plusDays(1)) {
            Counts counts = byDay.getOrDefault(date, empty);
            daily.add(new Day(date, counts.activeLearners(), counts.trackedSessions(), counts.activeSeconds()));
        }
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(ApiResponse.success(
                "Recorded learning activity", new Overview(ZONE.getId(), from, to, Instant.now(), totals, skills, daily)));
    }
}
