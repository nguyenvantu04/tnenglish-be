package com.example.tnenglish.speakingservice.operations;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.sql.Timestamp;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/** Read-only v2 queries. Legacy /statistics and runtime settings keep their existing contracts. */
@Service
@Transactional(readOnly = true)
public class SpeakingStatisticsQuery {
    private static final ZoneId ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    private final JdbcTemplate jdbc;

    public SpeakingStatisticsQuery(JdbcTemplate jdbc) { this.jdbc = jdbc; }

    public record Filter(LocalDate from, LocalDate to, UUID scenarioId, String mode,
                         String lessonMode, String purpose, Integer scenarioVersion) {}
    private record Window(LocalDate from, LocalDate to, String where, Object[] args) {}

    // Cùng quy tắc với thống kê cũ: chỉ lấy đánh giá tích lũy mới nhất sau lượt USER cuối.
    // Không chọn transcript, câu trích dẫn hay thông tin người học vào kết quả API.
    private static final String LATEST_FEEDBACK = """
            CROSS APPLY (SELECT TOP (1) t.feedback_json FROM speaking_turns t
                WHERE t.session_id=s.id AND t.role='ASSISTANT' AND t.feedback_json IS NOT NULL
                    AND t.turn_order >= COALESCE((SELECT MAX(u.turn_order) FROM speaking_turns u
                        WHERE u.session_id=s.id AND u.role='USER' AND u.raw_text IS NOT NULL),0)
                ORDER BY t.turn_order DESC) e
            """;
    private static final String OBJECTIVES = """
            OPENJSON(CASE WHEN ISJSON(e.feedback_json)=1 THEN e.feedback_json ELSE N'{}' END,'$.objectives')
            """;
    private static final String VALID_OBJECTIVE = """
            NULLIF(JSON_VALUE(o.value,'$.id'),N'') IS NOT NULL
            AND JSON_VALUE(o.value,'$.status') IN ('ACHIEVED','NOT_YET','UNCERTAIN')
            """;

    private Window window(Filter filter, boolean learnerOnly) {
        LocalDate end = filter.to() == null ? LocalDate.now(ZONE) : filter.to();
        LocalDate start = filter.from() == null ? end.minusDays(29) : filter.from();
        if (start.isBefore(LocalDate.of(1900, 1, 1)) || end.isAfter(LocalDate.of(9998, 12, 31))
                || end.isBefore(start) || ChronoUnit.DAYS.between(start, end) > 366
                || invalid(filter.mode(), Set.of("REALTIME", "TURN_BASED"))
                || invalid(filter.lessonMode(), Set.of("ROLEPLAY", "TOPIC", "FREE_TALK"))
                || invalid(filter.purpose(), Set.of("LEARNER", "ADMIN_TEST"))
                || (filter.scenarioVersion() != null && filter.scenarioVersion() < 0)
                || (learnerOnly && "ADMIN_TEST".equals(filter.purpose()))) {
            throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        }
        var args = new ArrayList<Object>();
        args.add(Timestamp.from(start.atStartOfDay(ZONE).toInstant()));
        args.add(Timestamp.from(end.plusDays(1).atStartOfDay(ZONE).toInstant()));
        String where = "s.deleted_at IS NULL AND s.created_at>=? AND s.created_at<?";
        if (filter.scenarioId() != null) { where += " AND s.scenario_id=?"; args.add(filter.scenarioId().toString()); }
        if (present(filter.mode())) { where += " AND s.mode=?"; args.add(filter.mode()); }
        if (present(filter.lessonMode())) { where += " AND s.lesson_mode=?"; args.add(filter.lessonMode()); }
        if (filter.scenarioVersion() != null) { where += " AND s.scenario_version=?"; args.add(filter.scenarioVersion()); }
        if (learnerOnly) where += " AND s.purpose='LEARNER'";
        else if (present(filter.purpose())) { where += " AND s.purpose=?"; args.add(filter.purpose()); }
        return new Window(start, end, where, args.toArray());
    }

    private static boolean present(String value) { return value != null && !value.isBlank(); }
    private static boolean invalid(String value, Set<String> allowed) { return present(value) && !allowed.contains(value); }

    private static Map<String, Object> metadata(Window window) {
        var result = new LinkedHashMap<String, Object>();
        result.put("from", window.from().toString());
        result.put("to", window.to().toString());
        result.put("timezone", ZONE.getId());
        result.put("windowDays", ChronoUnit.DAYS.between(window.from(), window.to()) + 1);
        return result;
    }

    public Map<String, Object> summary(Filter filter, String section) {
        if (!Set.of("learning", "operations").contains(section)) throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        Window window = window(filter, "learning".equals(section));
        var result = metadata(window);
        result.put("section", section);
        if ("learning".equals(section)) {
            var counts = jdbc.queryForMap("""
                    SELECT COUNT_BIG(*) AS total,
                        COALESCE(SUM(CASE WHEN s.status IN ('SCORING','COMPLETED','SCORING_FAILED')
                            THEN CONVERT(bigint,1) ELSE 0 END),0) AS completed
                    FROM speaking_sessions s WHERE
                    """ + window.where(), window.args());
            // EXISTS đếm đúng mỗi phiên một lần, không cộng mẫu số các mục tiêu, không tải danh sách rates.
            Long evaluated = jdbc.queryForObject("SELECT COUNT_BIG(*) FROM speaking_sessions s WHERE " + window.where()
                    + " AND s.purged_at IS NULL AND EXISTS (SELECT 1 FROM (SELECT s.id AS session_id) anchor "
                    + LATEST_FEEDBACK + " CROSS APPLY " + OBJECTIVES + " o WHERE " + VALID_OBJECTIVE + ")",
                    Long.class, window.args());
            counts.put("evaluated", evaluated == null ? 0L : evaluated);
            result.put("learning", counts);
            return result;
        }
        String usageFrom = " FROM speaking_usage_logs u JOIN speaking_sessions s ON s.id=u.session_id WHERE " + window.where();
        result.put("operations", jdbc.queryForMap("""
                SELECT COUNT_BIG(*) AS calls,
                    COALESCE(SUM(CASE WHEN u.status='FAILED' THEN CONVERT(bigint,1) ELSE 0 END),0) AS failures
                """ + usageFrom, window.args()));
        result.put("latency", jdbc.queryForList("""
                SELECT DISTINCT PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY u.duration_ms) OVER () AS p95Ms
                """ + usageFrom + " AND u.status='SUCCEEDED'", window.args()));
        result.put("stages", jdbc.queryForList("""
                WITH calls AS (SELECT u.stage,u.duration_ms,u.status
                """ + usageFrom + """
                ), counts AS (
                    SELECT stage,COUNT_BIG(*) AS calls,
                        SUM(CASE WHEN status='FAILED' THEN CONVERT(bigint,1) ELSE 0 END) AS failures,
                        AVG(CASE WHEN status='SUCCEEDED' THEN CONVERT(float,duration_ms) END) AS averageMs
                    FROM calls GROUP BY stage
                ), latency AS (
                    SELECT DISTINCT stage,PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY duration_ms)
                        OVER (PARTITION BY stage) AS p95Ms FROM calls WHERE status='SUCCEEDED'
                ) SELECT c.*,l.p95Ms FROM counts c LEFT JOIN latency l ON l.stage=c.stage ORDER BY c.stage
                """, window.args()));
        result.put("usage", jdbc.queryForList("""
                SELECT u.purpose,u.stage,u.provider,u.model_name AS modelName,u.unit_type AS unitType,
                    COUNT_BIG(*) AS calls,SUM(CASE WHEN u.status='FAILED' THEN CONVERT(bigint,1) ELSE 0 END) AS failures,
                    SUM(u.input_units) AS inputUnits,SUM(u.output_units) AS outputUnits
                """ + usageFrom + " GROUP BY u.purpose,u.stage,u.provider,u.model_name,u.unit_type ORDER BY u.purpose,u.stage,u.provider,u.model_name,u.unit_type", window.args()));
        return result;
    }

    private String ratesCte(Window window) {
        return """
                WITH rates AS (
                    SELECT s.scenario_id,s.scenario_version,
                        JSON_VALUE(o.value,'$.id') COLLATE Latin1_General_100_BIN2 AS objectiveId,
                        COUNT_BIG(*) AS evaluatedSessions,
                        SUM(CASE WHEN JSON_VALUE(o.value,'$.status')='ACHIEVED' THEN CONVERT(bigint,1) ELSE 0 END) AS achievedSessions
                    FROM speaking_sessions s
                """ + LATEST_FEEDBACK + " CROSS APPLY " + OBJECTIVES + " o WHERE " + window.where()
                + " AND s.purged_at IS NULL AND " + VALID_OBJECTIVE + """
                    GROUP BY s.scenario_id,s.scenario_version,JSON_VALUE(o.value,'$.id') COLLATE Latin1_General_100_BIN2
                ), labeled AS (
                    SELECT CONVERT(varchar(36),r.scenario_id) AS scenarioId,r.scenario_version AS scenarioVersion,
                        r.objectiveId,r.evaluatedSessions,r.achievedSessions,
                        100.0*r.achievedSessions/NULLIF(r.evaluatedSessions,0) AS rate,
                        NULLIF(LTRIM(RTRIM(v.title)),N'') AS scenarioTitle,v.level,
                        COALESCE(objective.title,legacy.title) AS objectiveTitle
                    FROM rates r LEFT JOIN speaking_scenario_versions v
                        ON v.scenario_id=r.scenario_id AND v.version_no=r.scenario_version
                    OUTER APPLY (
                        SELECT TOP (1) NULLIF(LTRIM(RTRIM(JSON_VALUE(item.value,'$.title'))),N'') AS title
                        FROM OPENJSON(v.content_json,'$.objectives') item
                        WHERE JSON_VALUE(item.value,'$.id') COLLATE Latin1_General_100_BIN2=r.objectiveId
                        ORDER BY TRY_CONVERT(int,item.[key])
                    ) objective
                    OUTER APPLY (
                        SELECT TOP (1) NULLIF(LTRIM(RTRIM(goal.value)),N'') AS title
                        FROM (SELECT value,ROW_NUMBER() OVER (ORDER BY TRY_CONVERT(int,[key])) AS ordinal
                            FROM OPENJSON(v.goals_json) WHERE type=1 AND NULLIF(LTRIM(RTRIM(value)),N'') IS NOT NULL) goal
                        WHERE NOT EXISTS (SELECT 1 FROM OPENJSON(v.content_json,'$.objectives'))
                            AND CONCAT('goal-',goal.ordinal) COLLATE Latin1_General_100_BIN2=r.objectiveId
                    ) legacy
                )
                """;
    }

    public Map<String, Object> objectives(Filter filter, String query, String sort, int page, int size) {
        if (page < 0 || !Set.of(10, 20, 50).contains(size) || query != null && query.length() > 160) {
            throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        }
        // Tất cả ORDER BY do allowlist quyết định; giá trị tìm kiếm/offset luôn bind parameter.
        String order = switch (sort) {
            case "lesson" -> "scenarioTitle";
            case "rateAsc" -> "rate ASC,scenarioTitle";
            case "rateDesc" -> "rate DESC,scenarioTitle";
            case "evaluated" -> "evaluatedSessions DESC,scenarioTitle";
            default -> throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        };
        Window window = window(filter, true);
        String cte = ratesCte(window);
        var args = new ArrayList<>(List.of(window.args()));
        String search = "";
        if (present(query)) {
            String escaped = query.strip().replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_").replace("[", "\\[");
            search = " WHERE (scenarioTitle LIKE ? ESCAPE '\\' OR objectiveTitle LIKE ? ESCAPE '\\')";
            args.add("%" + escaped + "%"); args.add("%" + escaped + "%");
        }
        Long count = jdbc.queryForObject(cte + " SELECT COUNT_BIG(*) FROM labeled" + search, Long.class, args.toArray());
        long total = count == null ? 0 : count;
        int totalPages = (int) Math.min(Integer.MAX_VALUE, (total + size - 1) / size);
        int currentPage = totalPages == 0 ? 0 : Math.min(page, totalPages - 1);
        args.add((long) currentPage * size); args.add(size);
        var result = metadata(window);
        result.put("items", jdbc.queryForList(cte + " SELECT * FROM labeled" + search + " ORDER BY " + order
                + ",scenarioId,scenarioVersion,objectiveId COLLATE Latin1_General_100_BIN2 OFFSET ? ROWS FETCH NEXT ? ROWS ONLY", args.toArray()));
        result.put("page", currentPage); result.put("size", size);
        result.put("totalElements", total); result.put("totalPages", totalPages);
        return result;
    }

    /** OPS_READ may filter statistics without needing content-write permission or receiving lesson content. */
    public Map<String, Object> filters() {
        var rows = jdbc.queryForList("""
                WITH versions AS (
                    SELECT scenario_id,version_no FROM speaking_scenario_versions
                    UNION SELECT scenario_id,scenario_version FROM speaking_sessions WHERE deleted_at IS NULL AND scenario_id IS NOT NULL
                ) SELECT CONVERT(varchar(36),v.scenario_id) AS id,v.version_no AS version,
                    COALESCE(latest.title,c.title) AS title
                FROM versions v LEFT JOIN speaking_scenarios c ON c.id=v.scenario_id
                OUTER APPLY (SELECT TOP (1) title FROM speaking_scenario_versions published
                    WHERE published.scenario_id=v.scenario_id ORDER BY version_no DESC) latest
                ORDER BY title,id,v.version_no DESC
                """);
        var lessons = new LinkedHashMap<String, Map<String, Object>>();
        for (var row : rows) {
            String id = String.valueOf(row.get("id"));
            var lesson = lessons.computeIfAbsent(id, key -> {
                var value = new LinkedHashMap<String, Object>();
                value.put("id", key); value.put("title", row.get("title"));
                value.put("versions", new ArrayList<Integer>());
                return value;
            });
            @SuppressWarnings("unchecked") var versions = (List<Integer>) lesson.get("versions");
            if (row.get("version") instanceof Number number) versions.add(number.intValue());
        }
        return Map.of("lessons", lessons.values());
    }
}
