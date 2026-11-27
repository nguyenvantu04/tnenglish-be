package com.example.tnenglish.speakingservice.usage;

import com.example.tnenglish.speakingservice.session.SessionEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.UUID;

/**
 * Independent usage/latency ledger (PLAN §6 ai_usage_logs & §10).
 * Commits in REQUIRES_NEW so failed provider calls still record latency and error rate.
 */
@Service
public class SpeakingUsageLogger {
    private final JdbcTemplate jdbc;

    public SpeakingUsageLogger(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public record Entry(String operationKey, UUID sessionId, UUID scenarioId, Integer scenarioVersion,
                        String purpose, String sessionMode, String lessonMode, String stage,
                        String provider, String modelName, String unitType,
                        long inputUnits, long outputUnits, int durationMs,
                        BigDecimal estimatedCostUsd, boolean succeeded) {
        public static Entry forSession(String operationKey, SessionEntity session, String stage,
                                       String provider, String modelName, String unitType,
                                       long inputUnits, long outputUnits, int durationMs, boolean succeeded) {
            return new Entry(operationKey, session.getId(), session.getScenarioId(), session.getScenarioVersion(),
                    session.getPurpose() == null ? "LEARNER" : session.getPurpose(),
                    session.getMode(), session.getLessonMode() == null ? "ROLEPLAY" : session.getLessonMode(),
                    stage, provider == null || provider.isBlank() ? "unknown" : provider,
                    modelName == null || modelName.isBlank() ? "unknown" : modelName,
                    unitType, Math.max(0, inputUnits), Math.max(0, outputUnits), Math.max(0, durationMs),
                    null, succeeded);
        }
    }

    /** At-most-once live evaluation reservation: a crash remains FAILED/unknown, never auto-replayed. */
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public boolean claim(Entry entry) {
        SpeakingAppLocks.acquire(jdbc, "speaking-usage:" + entry.operationKey(), 3000,
                com.example.tnenglish.speakingservice.SpeakingErrorCode.AUTH_UNAVAILABLE);
        Integer exists = jdbc.queryForObject("SELECT COUNT(*) FROM speaking_usage_logs WHERE operation_key=?",
                Integer.class, entry.operationKey());
        if (exists != null && exists > 0) return false;
        record(entry);
        return true;
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void record(Entry entry) {
        if (entry == null || entry.operationKey() == null || entry.operationKey().isBlank()) return;
        String opKey = entry.operationKey().substring(0, Math.min(120, entry.operationKey().length()));
        SpeakingAppLocks.acquire(jdbc, "speaking-usage:" + opKey, 3000,
                com.example.tnenglish.speakingservice.SpeakingErrorCode.AUTH_UNAVAILABLE);
        int updated = jdbc.update("""
                UPDATE speaking_usage_logs SET input_units=?,output_units=?,duration_ms=?,status=?,provider=?,model_name=?
                WHERE operation_key=? AND status='FAILED'
                """, entry.inputUnits(), entry.outputUnits(), entry.durationMs(), entry.succeeded() ? "SUCCEEDED" : "FAILED",
                entry.provider(), entry.modelName(), opKey);
        if (updated == 1) return;
        jdbc.update("""
                INSERT INTO speaking_usage_logs (
                    id, operation_key, session_id, scenario_id, scenario_version,
                    purpose, session_mode, lesson_mode, stage, provider, model_name,
                    unit_type, input_units, output_units, duration_ms, estimated_cost_usd, status, created_at
                )
                SELECT ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?
                WHERE NOT EXISTS (SELECT 1 FROM speaking_usage_logs WITH (UPDLOCK, HOLDLOCK) WHERE operation_key = ?)
                """,
                UUID.randomUUID().toString(),
                opKey,
                entry.sessionId() == null ? null : entry.sessionId().toString(),
                entry.scenarioId() == null ? null : entry.scenarioId().toString(),
                entry.scenarioVersion(),
                entry.purpose(),
                entry.sessionMode(),
                entry.lessonMode(),
                entry.stage(),
                entry.provider(),
                entry.modelName(),
                entry.unitType(),
                entry.inputUnits(),
                entry.outputUnits(),
                entry.durationMs(),
                entry.estimatedCostUsd(),
                entry.succeeded() ? "SUCCEEDED" : "FAILED",
                Timestamp.from(Instant.now()),
                opKey);
    }
}
