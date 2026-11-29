package com.example.tnenglish.ai;

import com.example.tnenglish.common.ai.AiConnectionRegistry;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.http.HttpStatus;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.*;

/** Admin-only metadata queries. Never query provider keys, prompts or learner data. */
@Service
public class AiMonitoringQueryService {
    private final JdbcTemplate jdbc;
    public AiMonitoringQueryService(JdbcTemplate source) {
        jdbc = new JdbcTemplate(Objects.requireNonNull(source.getDataSource()));
        jdbc.setQueryTimeout(5);
    }
    public record Runtime(String instanceId, String task, boolean registryEnabled, String source,
                          String connectionId, Instant startedAt, Instant lastSeenAt, long droppedEvents) {}
    public record Stats(long calls, long successes, Long p50Ms, Long p95Ms, Instant lastCallAt) {}
    public record Failure(String task, String connectionId, String outcome, long latencyMs, Instant occurredAt) {}
    public record Snapshot(Instant fetchedAt, Instant from, Instant to, int freshSeconds, Stats stats,
                           List<Runtime> runtimes, List<Failure> failures, boolean runtimeTruncated,
                           List<AiConnectionRegistry.Binding> savedBindings) {}

    public Snapshot snapshot(int hours, String task, String connection) {
        if (!Set.of(1,24,168).contains(hours)) throw invalid();
        String filterTask = task == null ? "" : task;
        String filterConnection = connection == null ? "" : connection;
        if (!filterTask.isEmpty() && !com.example.tnenglish.common.ai.AiCapabilities.TEXT_TASKS.contains(filterTask)) throw invalid();
        if (!filterConnection.isEmpty() && !filterConnection.equals("module")) {
            try { filterConnection=UUID.fromString(filterConnection).toString(); }
            catch (IllegalArgumentException ex) { throw invalid(); }
        }
        Instant to=Instant.now(), from=to.minusSeconds(hours*3600L);
        String where=" WHERE occurred_at>=? AND occurred_at<=?";
        List<Object> args=new ArrayList<>(List.of(LocalDateTime.ofInstant(from,ZoneOffset.UTC),LocalDateTime.ofInstant(to,ZoneOffset.UTC)));
        if (!filterTask.isEmpty()) { where+=" AND task=?"; args.add(filterTask); }
        if (filterConnection.equals("module")) where+=" AND connection_id IS NULL";
        else if (!filterConnection.isEmpty()) { where+=" AND connection_id=CONVERT(uniqueidentifier,?)"; args.add(filterConnection); }
        try {
            // Aggregate over the complete filtered window, not the recent-error sample.
            Stats stats=jdbc.queryForObject("SELECT COUNT_BIG(*) AS calls,COALESCE(SUM(CAST(CASE WHEN outcome='SUCCESS' THEN 1 ELSE 0 END AS bigint)),0) AS successes,MAX(occurred_at) AS last_call FROM tnenglish.dbo.ai_call_events"+where,
                    (rs,n)->new Stats(rs.getLong("calls"),rs.getLong("successes"),null,null,instant(rs.getObject("last_call",LocalDateTime.class))),args.toArray());
            var percentiles=jdbc.query("SELECT TOP (1) PERCENTILE_CONT(0.5) WITHIN GROUP(ORDER BY latency_ms) OVER() AS p50,PERCENTILE_CONT(0.95) WITHIN GROUP(ORDER BY latency_ms) OVER() AS p95 FROM tnenglish.dbo.ai_call_events"+where,
                    (rs,n)->new long[]{Math.round(rs.getDouble("p50")),Math.round(rs.getDouble("p95"))},args.toArray());
            if (!percentiles.isEmpty()) stats=new Stats(stats.calls(),stats.successes(),percentiles.getFirst()[0],percentiles.getFirst()[1],stats.lastCallAt());
            var failures=jdbc.query("SELECT TOP (20) task,connection_id,outcome,latency_ms,occurred_at FROM tnenglish.dbo.ai_call_events"+where+" AND outcome<>'SUCCESS' ORDER BY occurred_at DESC,id DESC",
                    (rs,n)->new Failure(rs.getString(1),rs.getString(2),rs.getString(3),rs.getLong(4),instant(rs.getObject(5,LocalDateTime.class))),args.toArray());
            // Runtime list intentionally ignores the call-connection filter: a stale/mismatched replica must remain visible.
            String runtimeWhere=" WHERE last_seen_at>=DATEADD(day,-2,SYSUTCDATETIME())";
            List<Object> runtimeArgs=new ArrayList<>();
            if(!filterTask.isEmpty()){runtimeWhere+=" AND task=?";runtimeArgs.add(filterTask);}
            var runtime=jdbc.query("SELECT TOP (201) instance_id,task,registry_enabled,source,connection_id,started_at,last_seen_at,dropped_events FROM tnenglish.dbo.ai_runtime_heartbeats"+runtimeWhere+" ORDER BY last_seen_at DESC",
                    (rs,n)->new Runtime(rs.getString(1),rs.getString(2),rs.getBoolean(3),rs.getString(4),rs.getString(5),instant(rs.getObject(6,LocalDateTime.class)),instant(rs.getObject(7,LocalDateTime.class)),rs.getLong(8)),runtimeArgs.toArray());
            // Read current saved selections with monitoring, not the potentially older registry UI snapshot.
            var bindings=jdbc.query("SELECT task,connection_id,revision FROM tnenglish.dbo.ai_task_bindings",
                    (rs,n)->new AiConnectionRegistry.Binding(rs.getString(1),rs.getString(2),rs.getLong(3)));
            return new Snapshot(to,from,to,90,stats,runtime.stream().limit(200).toList(),failures,runtime.size()>200,bindings);
        } catch (org.springframework.dao.DataAccessException ex) {
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,"AI_MONITORING_UNAVAILABLE");
        }
    }
    private static Instant instant(LocalDateTime value) { return value==null?null:value.toInstant(ZoneOffset.UTC); }
    private static ResponseStatusException invalid(){return new ResponseStatusException(HttpStatus.BAD_REQUEST,"AI_MONITORING_INVALID_FILTER");}
}
