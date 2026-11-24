package com.example.tnenglish.speakingservice.assessment;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import com.example.tnenglish.speakingservice.SpeakingProperties;
import com.example.tnenglish.speakingservice.integration.ProviderClients;
import com.example.tnenglish.speakingservice.session.SessionEntity;
import com.example.tnenglish.speakingservice.session.SessionRepository;
import com.example.tnenglish.speakingservice.session.TurnEntity;
import com.example.tnenglish.speakingservice.session.TurnRepository;
import com.example.tnenglish.speakingservice.usage.ProviderBudget;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.Instant;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@Service
public class ReportService {
    public static final String QUEUE = "speaking.report";
    private final ReportRepository reports;
    private final OutboxRepository outbox;
    private final SessionRepository sessions;
    private final TurnRepository turns;
    private final ProviderClients providers;
    private final SpeakingProperties properties;
    private final ObjectMapper mapper;
    private final RabbitTemplate rabbit;
    private final JdbcTemplate jdbc;
    private final ProviderBudget budget;
    private final TransactionTemplate tx;

    public ReportService(ReportRepository reports, OutboxRepository outbox, SessionRepository sessions, TurnRepository turns,
                         ProviderClients providers, SpeakingProperties properties, ObjectMapper mapper, RabbitTemplate rabbit, JdbcTemplate jdbc, ProviderBudget budget, PlatformTransactionManager transactions) {
        this.reports = reports;
        this.outbox = outbox;
        this.sessions = sessions;
        this.turns = turns;
        this.providers = providers;
        this.properties = properties;
        this.mapper = mapper;
        this.rabbit = rabbit;
        this.jdbc = jdbc;
        this.budget = budget;
        this.tx = new TransactionTemplate(transactions);
    }

    public Map<String, Object> read(String userId, UUID sessionId) {
        SessionEntity session = owned(userId, sessionId);
        return reports.findFirstBySessionIdOrderByCreatedAtDesc(sessionId).map(report -> {
                    Map<String, Object> result = view(report);
                    boolean retryable = properties.reportTextConfigured() && "FAILED".equals(report.getStatus())
                            && session.getTranscriptRevision() == report.getTranscriptRevision()
                            && outbox.findBySessionIdAndTranscriptRevision(sessionId, report.getTranscriptRevision())
                            .filter(job -> "PENDING".equals(job.getStatus()) && job.getAttempts() < 3).isPresent();
                    result.put("retryable", retryable);
                    result.put("sessionStatus", session.getStatus());
                    result.put("reportsEnabled", properties.reportsEnabled());
                    return result;
                })
                .orElseGet(() -> Map.of(
                        "status", properties.reportsEnabled() && ("FINISHING".equals(session.getStatus()) || "SCORING".equals(session.getStatus())) ? "WAITING" : "UNAVAILABLE",
                        "sessionStatus", session.getStatus(), "reportsEnabled", properties.reportsEnabled(), "retryable", false));
    }

    @Transactional
    public Map<String, Object> retry(String userId, UUID sessionId) {
        lockUser(userId);
        SessionEntity session = owned(userId, sessionId);
        ReportEntity report = reports.findFirstBySessionIdOrderByCreatedAtDesc(sessionId)
                .orElseThrow(() -> new AppException(SpeakingErrorCode.REPORT_FAILED));
        if (!"FAILED".equals(report.getStatus())) return view(report);
        OutboxEntity job = outbox.findBySessionIdAndTranscriptRevision(sessionId, report.getTranscriptRevision())
                .orElseThrow(() -> new AppException(SpeakingErrorCode.REPORT_FAILED));
        if (!properties.reportTextConfigured() || session.getTranscriptRevision() != report.getTranscriptRevision()
                || job.getAttempts() >= 3 || !"PENDING".equals(job.getStatus())) {
            throw new AppException(SpeakingErrorCode.REPORT_FAILED);
        }
        // Scheduler claims use JDBC rather than the owner lock: acquire the row conditionally,
        // never overwrite a claim that won after the availability read above.
        int won = jdbc.update("UPDATE speaking_outbox SET attempts=attempts+1, claim_token=NULL, next_attempt_at=? WHERE id=? AND status='PENDING' AND attempts<3",
                java.sql.Timestamp.from(Instant.now()), job.getId().toString());
        if (won != 1) throw new AppException(SpeakingErrorCode.REPORT_FAILED);
        report.setStatus("PENDING");
        session.setStatus("SCORING");
        reports.save(report);
        sessions.save(session);
        return view(report);
    }

    @Scheduled(fixedDelay = 5000)
    public void publishDue() {
        java.sql.Timestamp now = java.sql.Timestamp.from(Instant.now());
        jdbc.update("UPDATE speaking_outbox SET status='PENDING', claim_token=NULL, attempts=attempts+1, next_attempt_at=? WHERE status IN ('CLAIMED','PUBLISHED','PROCESSING') AND next_attempt_at < ? AND attempts < 4", now, now);
        var dead = jdbc.queryForList("SELECT id, session_id FROM speaking_outbox WHERE status IN ('CLAIMED','PUBLISHED','PROCESSING') AND next_attempt_at < ? AND attempts >= 4", now);
        for (var row : dead) failDead(UUID.fromString(String.valueOf(row.get("id"))), UUID.fromString(String.valueOf(row.get("session_id"))), null);
        for (OutboxEntity job : outbox.findTop20ByStatusAndNextAttemptAtBeforeOrderByNextAttemptAtAsc("PENDING", Instant.now())) {
            UUID claim = UUID.randomUUID();
            int claimed = jdbc.update("UPDATE speaking_outbox SET status='CLAIMED', claim_token=?, next_attempt_at=? WHERE id=? AND status='PENDING'",
                    claim.toString(), java.sql.Timestamp.from(Instant.now().plusSeconds(60)), job.getId().toString());
            if (claimed != 1) continue;
            publishConfirmed(job, claim);
        }
    }

    private void publishConfirmed(OutboxEntity job, UUID claim) {
        org.springframework.amqp.rabbit.connection.CorrelationData data = new org.springframework.amqp.rabbit.connection.CorrelationData(claim.toString());
        try {
            rabbit.convertAndSend("", QUEUE, job.getSessionId() + ":" + job.getTranscriptRevision() + ":" + claim, message -> {
                message.getMessageProperties().setCorrelationId(claim.toString());
                return message;
            }, data);
            org.springframework.amqp.rabbit.connection.CorrelationData.Confirm confirm = data.getFuture().get(5, java.util.concurrent.TimeUnit.SECONDS);
            if (confirm == null || !confirm.isAck() || data.getReturned() != null) throw new IllegalStateException("not confirmed");
            jdbc.update("UPDATE speaking_outbox SET status='PUBLISHED' WHERE id=? AND claim_token=? AND status='CLAIMED'", job.getId().toString(), claim.toString());
        } catch (RuntimeException | InterruptedException | java.util.concurrent.ExecutionException | java.util.concurrent.TimeoutException ex) {
            if (ex instanceof InterruptedException) Thread.currentThread().interrupt();
            int attempts = job.getAttempts() + 1;
            if (attempts >= 5) failDead(job.getId(), job.getSessionId(), claim);
            else jdbc.update("UPDATE speaking_outbox SET status='PENDING', claim_token=NULL, attempts=attempts+1, last_error='broker', next_attempt_at=? WHERE id=? AND claim_token=? AND status='CLAIMED'",
                    java.sql.Timestamp.from(Instant.now().plusSeconds(30)), job.getId().toString(), claim.toString());
        }
    }

    @RabbitListener(queues = QUEUE)
    public void consume(String message) {
        String[] parts = message == null ? new String[0] : message.split(":");
        if (parts.length != 3) return;
        UUID sessionId;
        UUID claim;
        int revision;
        try {
            sessionId = UUID.fromString(parts[0]);
            revision = Integer.parseInt(parts[1]);
            claim = UUID.fromString(parts[2]);
        } catch (RuntimeException ex) {
            return;
        }
        OutboxEntity job = outbox.findBySessionIdAndTranscriptRevision(sessionId, revision).orElse(null);
        if (job == null || !claim.equals(job.getClaimToken())) return;
        int won = jdbc.update("UPDATE speaking_outbox SET status='PROCESSING', next_attempt_at=? WHERE id=? AND claim_token=? AND status IN ('CLAIMED','PUBLISHED')",
                java.sql.Timestamp.from(Instant.now().plusSeconds(90)), job.getId().toString(), claim.toString());
        if (won != 1) return;
        SessionEntity session = sessions.findById(sessionId).orElse(null);
        if (session == null || session.getDeletedAt() != null || session.getTranscriptRevision() != revision) {
            jdbc.update("UPDATE speaking_outbox SET status='DONE' WHERE id=? AND claim_token=? AND status='PROCESSING'", job.getId().toString(), claim.toString());
            return;
        }
        ReportEntity report = reports.findBySessionIdAndTranscriptRevisionAndRubricVersion(sessionId, revision, properties.rubricVersion())
                .orElse(null);
        if (report == null || "COMPLETED".equals(report.getStatus()) || "INSUFFICIENT".equals(report.getStatus())) {
            jdbc.update("UPDATE speaking_outbox SET status='DONE' WHERE id=? AND claim_token=? AND status='PROCESSING'", job.getId().toString(), claim.toString());
            return;
        }
        if (!properties.reportTextConfigured()) {
            finishReport(job, claim, report, session, "FAILED", false, "UNKNOWN", "Báo cáo chưa được cấu hình.", "{}");
            return;
        }
        List<TurnEntity> spoken = turns.findBySessionIdOrderByTurnOrderAsc(sessionId).stream()
                .filter(turn -> "USER".equals(turn.getRole()) && ("VOICE".equals(turn.getInputMode()) || "REALTIME".equals(turn.getInputMode())))
                .toList();
        int contentTurns = (int) spoken.stream().filter(turn -> turn.getRawText() != null && turn.getRawText().split("\\s+").length >= 2).count();
        boolean enough = contentTurns >= 3;
        report.setEvidenceSufficient(enough);
        report.setCompleteness(session.getCompleteness() == null ? "UNKNOWN" : session.getCompleteness());
        if (!enough) {
            finishReport(job, claim, report, session, "INSUFFICIENT", false, session.getCompleteness(), "Chưa đủ lượt nói để tổng kết chi tiết. Không có điểm phát âm hay CEFR.", body(session, spoken, null));
            return;
        }
        try {
            budget.reserve(sessionId);
            String feedback = providers.converse(reportInstruction(), transcript(spoken));
            finishReport(job, claim, report, session, "COMPLETED", true, session.getCompleteness(), feedback, body(session, spoken, feedback));
        } catch (RuntimeException ex) {
            finishReport(job, claim, report, session, "FAILED", false, session.getCompleteness(), "Chưa tạo được nhận xét. Có thể thử lại trong giới hạn.", body(session, spoken, null));
        }
    }

    private void failDead(UUID jobId, UUID sessionId, UUID expectedClaim) {
        tx.executeWithoutResult(transaction -> {
            lockSessionOwner(sessionId);
            int updated;
            if (expectedClaim == null) {
                updated = jdbc.update("UPDATE speaking_outbox SET status='DEAD', attempts=attempts+1 WHERE id=? AND status IN ('CLAIMED','PUBLISHED','PROCESSING') AND next_attempt_at < ? AND attempts >= 4",
                        jobId.toString(), java.sql.Timestamp.from(Instant.now()));
            } else {
                updated = jdbc.update("UPDATE speaking_outbox SET status='DEAD', attempts=attempts+1 WHERE id=? AND claim_token=? AND status='CLAIMED'",
                        jobId.toString(), expectedClaim.toString());
            }
            if (updated != 1) return;
            SessionEntity session = sessions.findById(sessionId).orElse(null);
            Integer revision = jdbc.queryForObject("SELECT transcript_revision FROM speaking_outbox WHERE id=?", Integer.class, jobId.toString());
            if (session == null || session.getDeletedAt() != null || revision == null
                    || session.getTranscriptRevision() != revision) return;
            reports.findBySessionIdAndTranscriptRevisionAndRubricVersion(sessionId, revision, properties.rubricVersion()).ifPresent(report -> {
                if ("PENDING".equals(report.getStatus()) || "FAILED".equals(report.getStatus())) {
                    report.setStatus("FAILED");
                    report.setSummaryText("Không gửi được job báo cáo trong giới hạn thử lại.");
                    reports.save(report);
                    session.setStatus("SCORING_FAILED");
                    sessions.save(session);
                }
            });
        });
    }

    private void lockSessionOwner(UUID sessionId) {
        var owners = jdbc.queryForList("SELECT user_id FROM speaking_sessions WHERE id=?", String.class, sessionId.toString());
        if (!owners.isEmpty()) lockUser(owners.getFirst());
    }

    private void finishReport(OutboxEntity job, UUID claim, ReportEntity ignoredReport, SessionEntity ignoredSession, String status, boolean evidence, String completeness, String summary, String body) {
        tx.executeWithoutResult(transaction -> {
            lockSessionOwner(job.getSessionId());
            String next = "FAILED".equals(status) ? "PENDING" : "DONE";
            int updated = jdbc.update("UPDATE speaking_outbox SET status=CASE WHEN ?='FAILED' AND attempts+1>=5 THEN 'DEAD' ELSE ? END, attempts=CASE WHEN ?='FAILED' THEN attempts+1 ELSE attempts END, claim_token=CASE WHEN ?='FAILED' THEN NULL ELSE claim_token END, last_error=CASE WHEN ?='FAILED' THEN 'provider' ELSE NULL END, next_attempt_at=? WHERE id=? AND claim_token=? AND status='PROCESSING'",
                    status, next, status, status, status, java.sql.Timestamp.from(Instant.now().plusSeconds(30)), job.getId().toString(), claim.toString());
            if (updated != 1) return;
            SessionEntity session = sessions.findById(job.getSessionId()).orElse(null);
            ReportEntity report = reports.findBySessionIdAndTranscriptRevisionAndRubricVersion(job.getSessionId(), job.getTranscriptRevision(), properties.rubricVersion()).orElse(null);
            if (session == null || session.getDeletedAt() != null || report == null || session.getTranscriptRevision() != job.getTranscriptRevision()) return;
            report.setStatus(status);
            report.setEvidenceSufficient(evidence);
            report.setCompleteness(completeness == null ? "UNKNOWN" : completeness);
            report.setSummaryText(summary);
            report.setBodyJson(body);
            reports.save(report);
            session.setStatus("FAILED".equals(status) ? "SCORING_FAILED" : "COMPLETED");
            sessions.save(session);
        });
    }

    private void queue(UUID sessionId, int revision) {
        if (outbox.findBySessionIdAndTranscriptRevision(sessionId, revision).isPresent()) return;
        OutboxEntity job = new OutboxEntity();
        job.setId(UUID.randomUUID());
        job.setSessionId(sessionId);
        job.setTranscriptRevision(revision);
        job.setNextAttemptAt(Instant.now());
        job.setCreatedAt(Instant.now());
        outbox.save(job);
    }

    private String body(SessionEntity session, List<TurnEntity> spoken, String feedback) {
        List<Map<String, Object>> evidence = new ArrayList<>();
        for (TurnEntity turn : spoken) {
            evidence.add(Map.of("turnId", turn.getId().toString(), "text", turn.getRawText() == null ? "" : turn.getRawText(),
                    "inputMode", turn.getInputMode()));
        }
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("kind", "transcript-feedback");
        body.put("pronunciationScore", null);
        body.put("cefr", null);
        body.put("spokenDurationSeconds", null);
        body.put("coverage", session.getCompleteness());
        body.put("evidence", evidence);
        body.put("feedback", feedback);
        body.put("limit", "Feedback is based only on transcript text. Speech recognition may normalize learner speech.");
        try { return mapper.writeValueAsString(body); }
        catch (Exception ex) { throw new AppException(SpeakingErrorCode.REPORT_FAILED); }
    }

    private Map<String, Object> view(ReportEntity report) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("id", report.getId().toString());
        body.put("status", report.getStatus());
        body.put("transcriptRevision", report.getTranscriptRevision());
        body.put("rubricVersion", report.getRubricVersion());
        body.put("completeness", report.getCompleteness());
        body.put("evidenceSufficient", report.isEvidenceSufficient());
        body.put("summary", report.getSummaryText());
        body.put("practiceScore", report.getPracticeScore());
        body.put("pronunciationScore", null);
        body.put("cefr", null);
        try { body.put("detail", report.getBodyJson() == null ? null : mapper.readTree(report.getBodyJson())); }
        catch (Exception ex) { body.put("detail", null); }
        return body;
    }

    private void lockUser(String userId) {
        Integer code = jdbc.queryForObject("DECLARE @result int; EXEC @result = sp_getapplock ?, 'Exclusive', 'Transaction', 5000; SELECT @result", Integer.class, "speaking-user:" + userId);
        if (code == null || code < 0) throw new AppException(SpeakingErrorCode.AUTH_UNAVAILABLE);
    }

    private SessionEntity owned(String userId, UUID id) {
        return sessions.findByIdAndUserIdAndDeletedAtIsNull(id, userId)
                .orElseThrow(() -> new AppException(SpeakingErrorCode.SPEAKING_SESSION_NOT_FOUND));
    }

    private static String transcript(List<TurnEntity> turns) {
        StringBuilder builder = new StringBuilder();
        for (TurnEntity turn : turns) builder.append(turn.getId()).append(": ").append(turn.getRawText()).append('\n');
        return builder.toString();
    }

    private static String reportInstruction() {
        return """
                Give adult English practice feedback from the learner transcript only.
                Return plain text with strengths, one supported correction, and next practice.
                Never assign pronunciation, fluency-from-audio, or official CEFR labels.
                If evidence is weak, say so. Do not invent turns.
                """;
    }
}
