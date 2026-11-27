package com.example.tnenglish.speakingservice.operations;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

import java.sql.Timestamp;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/** Aggregates only; no user IDs, raw transcripts, audio or provider secrets. */
@Service
public class SpeakingStatistics {
    private static final ZoneId ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    private final JdbcTemplate jdbc;
    public SpeakingStatistics(JdbcTemplate jdbc) { this.jdbc = jdbc; }

    public Map<String, Object> summary() { return summary(null, null, null, null); }

    public Map<String, Object> summary(LocalDate from, LocalDate to, UUID scenarioId, String mode) {
        return summary(from, to, scenarioId, mode, null, null, null);
    }

    public Map<String, Object> summary(LocalDate from, LocalDate to, UUID scenarioId, String mode,
                                      String lessonMode, String purpose, Integer scenarioVersion) {
        if ((lessonMode != null && !lessonMode.isBlank() && !Set.of("ROLEPLAY", "TOPIC", "FREE_TALK").contains(lessonMode))
                || (purpose != null && !purpose.isBlank() && !Set.of("LEARNER", "ADMIN_TEST").contains(purpose))
                || (scenarioVersion != null && scenarioVersion < 0)) {
            throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        }
        LocalDate end = to == null ? LocalDate.now(ZONE) : to;
        LocalDate start = from == null ? end.minusDays(29) : from;
        if (end.isBefore(start) || start.plusDays(366).isBefore(end)
                || (mode != null && !mode.isBlank() && !Set.of("REALTIME", "TURN_BASED").contains(mode))) {
            throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        }
        // Only constant SQL fragments are composed; all request values are bound parameters.
        var args = new ArrayList<Object>();
        args.add(Timestamp.from(start.atStartOfDay(ZONE).toInstant()));
        args.add(Timestamp.from(end.plusDays(1).atStartOfDay(ZONE).toInstant()));
        String where = "s.deleted_at IS NULL AND s.created_at>=? AND s.created_at<?";
        if (scenarioId != null) { where += " AND s.scenario_id=?"; args.add(scenarioId.toString()); }
        if (mode != null && !mode.isBlank()) { where += " AND s.mode=?"; args.add(mode); }
        if (lessonMode != null && !lessonMode.isBlank()) { where += " AND s.lesson_mode=?"; args.add(lessonMode); }
        if (purpose != null && !purpose.isBlank()) { where += " AND s.purpose=?"; args.add(purpose); }
        if (scenarioVersion != null) { where += " AND s.scenario_version=?"; args.add(scenarioVersion); }
        Object[] values = args.toArray();
        var body = new LinkedHashMap<String, Object>();
        body.put("from", start.toString()); body.put("to", end.toString());
        body.put("windowDays", java.time.temporal.ChronoUnit.DAYS.between(start, end) + 1);
        body.put("sessions", jdbc.queryForList("SELECT s.status,COUNT_BIG(*) AS total FROM speaking_sessions s WHERE "
                + where + " AND s.purpose='LEARNER' GROUP BY s.status ORDER BY s.status", values));
        body.put("sandboxSessions", jdbc.queryForList("SELECT s.status,COUNT_BIG(*) AS total FROM speaking_sessions s WHERE "
                + where + " AND s.purpose='ADMIN_TEST' GROUP BY s.status ORDER BY s.status", values));
        body.put("reports", jdbc.queryForList("SELECT r.status,COUNT_BIG(*) AS total FROM speaking_reports r JOIN speaking_sessions s ON s.id=r.session_id WHERE "
                + where + " AND s.purpose='LEARNER' GROUP BY r.status ORDER BY r.status", values));
        body.put("catalog", jdbc.queryForList("SELECT status,COUNT_BIG(*) AS total FROM speaking_scenarios GROUP BY status ORDER BY status"));
        body.put("usage", jdbc.queryForList("""
                SELECT u.purpose,u.stage,u.provider,u.model_name,u.unit_type,
                    COUNT_BIG(*) AS calls,SUM(CASE WHEN u.status='FAILED' THEN CONVERT(bigint,1) ELSE 0 END) AS failures,
                    SUM(u.input_units) AS inputUnits,SUM(u.output_units) AS outputUnits,
                    SUM(u.estimated_cost_usd) AS estimatedCostUsd
                FROM speaking_usage_logs u JOIN speaking_sessions s ON s.id=u.session_id WHERE
                """ + where + " GROUP BY u.purpose,u.stage,u.provider,u.model_name,u.unit_type ORDER BY u.purpose,u.stage", values));
        body.put("latency", jdbc.queryForList("""
                SELECT DISTINCT u.purpose,u.stage,
                    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY u.duration_ms) OVER (PARTITION BY u.purpose,u.stage) AS p50Ms,
                    PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY u.duration_ms) OVER (PARTITION BY u.purpose,u.stage) AS p95Ms
                FROM speaking_usage_logs u JOIN speaking_sessions s ON s.id=u.session_id WHERE
                """ + where, values));
        // Chỉ đếm đánh giá tích lũy hợp lệ mới nhất; không trả transcript hay nội dung bằng chứng.
        // Ghép nhãn SAU tổng hợp để không nhân số phiên; luôn dùng đúng phiên bản đã xuất bản, không dùng bản nháp hiện tại.
        body.put("objectiveRates", jdbc.queryForList("""
                SELECT rates.*, NULLIF(LTRIM(RTRIM(v.title)),N'') AS scenarioTitle,
                    COALESCE(objective.title,legacy.title) AS objectiveTitle
                FROM (
                    SELECT CONVERT(varchar(36),s.scenario_id) AS scenarioId,s.scenario_version AS scenarioVersion,
                        JSON_VALUE(o.value,'$.id') AS objectiveId,
                        COUNT_BIG(*) AS evaluatedSessions,
                        SUM(CASE WHEN JSON_VALUE(o.value,'$.status')='ACHIEVED' THEN CONVERT(bigint,1) ELSE 0 END) AS achievedSessions
                    FROM speaking_sessions s
                    CROSS APPLY (SELECT TOP (1) t.feedback_json FROM speaking_turns t
                        WHERE t.session_id=s.id AND t.role='ASSISTANT' AND t.feedback_json IS NOT NULL
                            AND t.turn_order >= COALESCE((SELECT MAX(u.turn_order) FROM speaking_turns u
                                WHERE u.session_id=s.id AND u.role='USER' AND u.raw_text IS NOT NULL),0)
                        ORDER BY t.turn_order DESC) e
                    CROSS APPLY OPENJSON(e.feedback_json,'$.objectives') o
                    WHERE
                """ + where + """
                     AND s.purpose='LEARNER' AND s.purged_at IS NULL
                    GROUP BY s.scenario_id,s.scenario_version,JSON_VALUE(o.value,'$.id')
                ) rates
                LEFT JOIN speaking_scenario_versions v
                    ON v.scenario_id=rates.scenarioId AND v.version_no=rates.scenarioVersion
                OUTER APPLY (
                    SELECT TOP (1) NULLIF(LTRIM(RTRIM(JSON_VALUE(item.value,'$.title'))),N'') AS title
                    FROM OPENJSON(v.content_json,'$.objectives') item
                    WHERE JSON_VALUE(item.value,'$.id') COLLATE Latin1_General_100_BIN2
                        =rates.objectiveId COLLATE Latin1_General_100_BIN2
                    ORDER BY TRY_CONVERT(int,item.[key])
                ) objective
                OUTER APPLY (
                    -- Tương thích EvaluationPolicy: goal-1, goal-2... chỉ khi phiên bản chưa có checklist có cấu trúc.
                    SELECT TOP (1) NULLIF(LTRIM(RTRIM(goal.value)),N'') AS title
                    FROM (
                        SELECT value,ROW_NUMBER() OVER (ORDER BY TRY_CONVERT(int,[key])) AS ordinal
                        FROM OPENJSON(v.goals_json)
                        WHERE type=1 AND NULLIF(LTRIM(RTRIM(value)),N'') IS NOT NULL
                    ) goal
                    WHERE NOT EXISTS (SELECT 1 FROM OPENJSON(v.content_json,'$.objectives'))
                        AND CONCAT('goal-',goal.ordinal)=rates.objectiveId
                ) legacy
                ORDER BY scenarioTitle,rates.scenarioId,rates.scenarioVersion,rates.objectiveId
                """, values));
        body.put("objectiveRatesAvailable", true); body.put("latencyAvailable", true);
        body.put("objectiveRateLimit", "Latest validated cumulative feedback only; sessions awaiting evaluation, purged sessions and sandbox sessions are excluded. These are not teacher-calibrated proficiency rates.");
        body.put("monetaryCostsAvailable", false);
        body.put("usageLimit", "Provider-reported tokens where available; STT bytes are not audio seconds. Realtime media token usage and monetary billing are not available.");
        return body;
    }
}
