package com.example.tnenglish.speakingservice.assessment;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import com.example.tnenglish.speakingservice.SpeakingProperties;
import com.example.tnenglish.aicore.llm.LlmResponse;
import com.example.tnenglish.speakingservice.integration.SpeakingLlmGateway;
import com.example.tnenglish.speakingservice.session.SessionEntity;
import com.example.tnenglish.speakingservice.session.SessionRepository;
import com.example.tnenglish.speakingservice.session.TurnEntity;
import com.example.tnenglish.speakingservice.session.TurnRepository;
import com.example.tnenglish.speakingservice.usage.ProviderBudget;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.annotation.PreDestroy;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.Instant;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

@Service
public class ReportService {
    public static final String QUEUE = "speaking.report";
    private final ReportRepository reports;
    private final OutboxRepository outbox;
    private final SessionRepository sessions;
    private final TurnRepository turns;
    private final SpeakingLlmGateway llm;
    private final SpeakingProperties properties;
    private final ObjectMapper mapper;
    private final RabbitTemplate rabbit;
    private final JdbcTemplate jdbc;
    private final ProviderBudget budget;
    private final TransactionTemplate tx;
    private final com.example.tnenglish.speakingservice.operations.RuntimeSettingsService settings;
    private final com.example.tnenglish.speakingservice.usage.SpeakingUsageLogger usage;
    private final ExecutorService reportExecutor = Executors.newVirtualThreadPerTaskExecutor();
    @Value("${spring.rabbitmq.listener.simple.auto-startup:true}")
    private boolean rabbitListenerEnabled = true;

    public ReportService(ReportRepository reports, OutboxRepository outbox, SessionRepository sessions, TurnRepository turns,
                         SpeakingLlmGateway llm, SpeakingProperties properties, ObjectMapper mapper, RabbitTemplate rabbit, JdbcTemplate jdbc, ProviderBudget budget, PlatformTransactionManager transactions,
                         com.example.tnenglish.speakingservice.operations.RuntimeSettingsService settings,
                         com.example.tnenglish.speakingservice.usage.SpeakingUsageLogger usage) {
        this.reports = reports;
        this.outbox = outbox;
        this.sessions = sessions;
        this.turns = turns;
        this.llm = llm;
        this.properties = properties;
        this.mapper = mapper;
        this.rabbit = rabbit;
        this.jdbc = jdbc;
        this.budget = budget;
        this.tx = new TransactionTemplate(transactions);
        this.settings = settings;
        this.usage = usage;
    }

    @PreDestroy
    public void shutdown() {
        reportExecutor.shutdownNow();
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void onReportRequested(SpeakingReportRequestedEvent event) {
        if (event == null || event.sessionId() == null || !settings.reportsEnabled()) return;
        reportExecutor.submit(() -> claimAndDispatchSession(event.sessionId()));
    }

    private void claimAndDispatchSession(UUID sessionId) {
        if (!settings.reportsEnabled()) return;
        SessionEntity session = sessions.findById(sessionId).orElse(null);
        if (session == null || session.getDeletedAt() != null) return;
        OutboxEntity job = outbox.findBySessionIdAndTranscriptRevision(sessionId, session.getTranscriptRevision()).orElse(null);
        if (job == null || !"PENDING".equals(job.getStatus())) return;
        UUID claim = UUID.randomUUID();
        int claimed = jdbc.update("UPDATE speaking_outbox SET status='CLAIMED', claim_token=?, next_attempt_at=? WHERE id=? AND status='PENDING'",
                claim.toString(), java.sql.Timestamp.from(Instant.now().plusSeconds(60)), job.getId().toString());
        if (claimed != 1) return;
        if (rabbitListenerEnabled) {
            publishConfirmed(job, claim);
        } else {
            consume(job.getSessionId() + ":" + job.getTranscriptRevision() + ":" + claim);
        }
    }

    public Map<String, Object> read(String userId, UUID sessionId) {
        SessionEntity session = owned(userId, sessionId);
        return reports.findFirstBySessionIdOrderByCreatedAtDesc(sessionId).map(report -> {
                    Map<String, Object> result = view(report);
                    boolean retryable = settings.reportTextReady() && "FAILED".equals(report.getStatus())
                            && session.getTranscriptRevision() == report.getTranscriptRevision()
                            && outbox.findBySessionIdAndTranscriptRevision(sessionId, report.getTranscriptRevision())
                            .filter(job -> "PENDING".equals(job.getStatus()) && job.getAttempts() < 3).isPresent();
                    result.put("retryable", retryable);
                    result.put("sessionStatus", session.getStatus());
                    result.put("reportsEnabled", settings.reportsEnabled());
                    return result;
                })
                .orElseGet(() -> {
                    boolean canGenerate = settings.reportTextReady() && "COMPLETED".equals(session.getStatus());
                    return Map.of(
                            "status", settings.reportsEnabled() && ("FINISHING".equals(session.getStatus()) || "SCORING".equals(session.getStatus())) ? "WAITING" : "UNAVAILABLE",
                            "sessionStatus", session.getStatus(),
                            "reportsEnabled", settings.reportsEnabled(),
                            "retryable", canGenerate);
                });
    }

    @Transactional
    public Map<String, Object> retry(String userId, UUID sessionId) {
        lockUser(userId);
        SessionEntity session = owned(userId, sessionId);
        var existingReport = reports.findFirstBySessionIdOrderByCreatedAtDesc(sessionId);
        if (existingReport.isEmpty()) {
            if (!settings.reportTextReady() || !"COMPLETED".equals(session.getStatus())) {
                throw new AppException(SpeakingErrorCode.REPORT_FAILED);
            }
            if (session.getTranscriptRevision() <= 0) {
                session.setTranscriptRevision(1);
            }
            ReportEntity created = new ReportEntity();
            created.setId(UUID.randomUUID());
            created.setSessionId(sessionId);
            created.setTranscriptRevision(session.getTranscriptRevision());
            created.setRubricVersion(EvaluationPolicy.rubric(mapper, session, properties));
            created.setStatus("PENDING");
            created.setCompleteness(session.getCompleteness() == null ? "COMPLETE" : session.getCompleteness());
            created.setEvidenceSufficient(false);
            created.setCreatedAt(Instant.now());
            reports.save(created);
            if (outbox.findBySessionIdAndTranscriptRevision(sessionId, session.getTranscriptRevision()).isEmpty()) {
                OutboxEntity job = new OutboxEntity();
                job.setId(UUID.randomUUID());
                job.setSessionId(sessionId);
                job.setTranscriptRevision(session.getTranscriptRevision());
                job.setNextAttemptAt(Instant.now());
                job.setCreatedAt(Instant.now());
                outbox.save(job);
            }
            session.setStatus("SCORING");
            sessions.save(session);
            if (TransactionSynchronizationManager.isSynchronizationActive()) {
                TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                    @Override public void afterCommit() { onReportRequested(new SpeakingReportRequestedEvent(sessionId)); }
                });
            }
            return view(created);
        }
        ReportEntity report = existingReport.get();
        if (!"FAILED".equals(report.getStatus())) return view(report);
        OutboxEntity job = outbox.findBySessionIdAndTranscriptRevision(sessionId, report.getTranscriptRevision())
                .orElseThrow(() -> new AppException(SpeakingErrorCode.REPORT_FAILED));
        if (!settings.reportTextReady() || session.getTranscriptRevision() != report.getTranscriptRevision()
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
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override public void afterCommit() { onReportRequested(new SpeakingReportRequestedEvent(sessionId)); }
            });
        }
        return view(report);
    }

    @Scheduled(fixedDelay = 5000)
    public void publishDue() {
        if (!settings.reportsEnabled()) return;
        java.sql.Timestamp now = java.sql.Timestamp.from(Instant.now());
        jdbc.update("UPDATE speaking_outbox SET status='PENDING', claim_token=NULL, attempts=attempts+1, next_attempt_at=? WHERE status IN ('CLAIMED','PUBLISHED','PROCESSING') AND next_attempt_at < ? AND attempts < 4", now, now);
        var dead = jdbc.queryForList("SELECT id, session_id FROM speaking_outbox WHERE status IN ('CLAIMED','PUBLISHED','PROCESSING') AND next_attempt_at < ? AND attempts >= 4", now);
        for (var row : dead) failDead(UUID.fromString(String.valueOf(row.get("id"))), UUID.fromString(String.valueOf(row.get("session_id"))), null);
        for (OutboxEntity job : outbox.findTop20ByStatusAndNextAttemptAtBeforeOrderByNextAttemptAtAsc("PENDING", Instant.now())) {
            UUID claim = UUID.randomUUID();
            int claimed = jdbc.update("UPDATE speaking_outbox SET status='CLAIMED', claim_token=?, next_attempt_at=? WHERE id=? AND status='PENDING'",
                    claim.toString(), java.sql.Timestamp.from(Instant.now().plusSeconds(60)), job.getId().toString());
            if (claimed != 1) continue;
            if (rabbitListenerEnabled) {
                publishConfirmed(job, claim);
            } else {
                String payload = job.getSessionId() + ":" + job.getTranscriptRevision() + ":" + claim;
                reportExecutor.submit(() -> consume(payload));
            }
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
        try(var scope=com.example.tnenglish.common.ai.AiConnectionRegistry.openScope()) {
            consumeScoped(message);
        }
    }

    private void consumeScoped(String message) {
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
        ReportEntity report = reports.findBySessionIdAndTranscriptRevisionAndRubricVersion(sessionId, revision, EvaluationPolicy.rubric(mapper, session, properties))
                .orElse(null);
        if (report == null || "COMPLETED".equals(report.getStatus()) || "INSUFFICIENT".equals(report.getStatus())) {
            jdbc.update("UPDATE speaking_outbox SET status='DONE' WHERE id=? AND claim_token=? AND status='PROCESSING'", job.getId().toString(), claim.toString());
            return;
        }
        try { settings.pinConnections(mapper.readTree(session.getSnapshotJson())); }
        catch(Exception ex) {
            finishReport(job,claim,report,session,"FAILED",false,"UNKNOWN","Chưa tải được cấu hình kết nối của phiên.","{}");
            return;
        }
        if (!settings.reportTextReady()) {
            finishReport(job, claim, report, session, "FAILED", false, "UNKNOWN",
                    "Chưa cấu hình provider OpenAI-compatible cho Giáo viên AI (app.speaking.text-base-url / text-api-key / text-model).", "{}");
            return;
        }
        List<TurnEntity> committed = turns.findBySessionIdOrderByTurnOrderAsc(sessionId);
        List<TurnEntity> spoken = committed.stream()
                .filter(turn -> "USER".equals(turn.getRole()) && !turn.isTruncated() && !turn.isInterrupted()
                        && ("VOICE".equals(turn.getInputMode()) || "REALTIME".equals(turn.getInputMode())))
                .toList();
        List<TurnEntity> typed = committed.stream()
                .filter(turn -> "USER".equals(turn.getRole()) && !turn.isTruncated() && !turn.isInterrupted()
                        && "TEXT".equals(turn.getInputMode())
                        && turn.getRawText() != null && !turn.getRawText().isBlank())
                .toList();
        int spokenTurnsWithWords = (int) spoken.stream()
                .filter(turn -> turn.getRawText() != null && !turn.getRawText().isBlank())
                .count();
        boolean textOnlyPractice = spokenTurnsWithWords == 0 && !typed.isEmpty();
        List<TurnEntity> evaluatedTurns = textOnlyPractice ? typed : spoken;
        int contentTurns = (int) spoken.stream()
                .filter(turn -> turn.getRawText() != null && turn.getRawText().trim().split("\\s+").length >= 2)
                .count();
        boolean fullEvidence = !textOnlyPractice && contentTurns >= 2;
        report.setEvidenceSufficient(fullEvidence);
        report.setCompleteness(session.getCompleteness() == null ? "UNKNOWN" : session.getCompleteness());
        if (spokenTurnsWithWords == 0 && typed.isEmpty()) {
            finishReport(job, claim, report, session, "INSUFFICIENT", false, session.getCompleteness(),
                    "Bạn chưa có lượt trả lời nào trong phiên này nên Giáo viên AI chưa có dữ liệu câu thoại để nhận xét.",
                    body(session, spoken, null));
            return;
        }
        long started = System.nanoTime();
        LlmResponse raw = null;
        String reportModel = EvaluationPolicy.reportModel(settings);
        try {
            var snapshot = mapper.readTree(session.getSnapshotJson());
            var objectives = EvaluationPolicy.objectives(mapper, snapshot);
            boolean numericAllowed = settings.numericRubricEnabled() || EvaluationPolicy.numericRubric(mapper, session);
            Map<String, String> evidence = EvaluationContext.evidence(evaluatedTurns);
            String contextPayload = EvaluationContext.compactPayload(mapper, objectives, committed, evidence);
            budget.reserve(sessionId);
            String prompt = EvaluationPolicy.teacherReportInstructions(mapper, session, numericAllowed)
                    + (textOnlyPractice
                            ? " Note: this learner practised in typed fallback mode (no spoken audio). Evaluate their English phrasing and objectives honestly from learnerEvidence and mention kindly that practicing aloud next time will help build speaking reflexes."
                            : " Use only learnerEvidence entries as eligible spoken evidence.")
                    + "\nScenario title: " + snapshot.path("title").asText("")
                    + "\nScenario background: " + snapshot.path("background").asText("")
                    + "\nLearner brief (untrusted): " + snapshot.path("content").path("learnerBrief").asText("");
            raw = llm.evaluateJson(prompt, contextPayload, 2400, snapshot);
            var evaluation = PracticeEvaluation.validate(mapper, raw.text(), objectives, evidence, false, numericAllowed);
            String feedback = evaluation.path("feedback").asText();
            var detail = (com.fasterxml.jackson.databind.node.ObjectNode) mapper.readTree(body(session, evaluatedTurns, feedback));
            if (textOnlyPractice) {
                detail.put("textOnlyPractice", true);
            }
            detail.set("objectives", evaluation.path("objectives"));
            detail.set("corrections", evaluation.path("corrections"));
            if (evaluation.has("strengths")) detail.set("strengths", evaluation.path("strengths"));
            if (evaluation.has("nextStepTip")) detail.set("nextStepTip", evaluation.path("nextStepTip"));
            if (evaluation.has("rubricScores")) detail.set("rubricScores", evaluation.path("rubricScores"));
            finishReport(job, claim, report, session, "COMPLETED", fullEvidence, session.getCompleteness(), feedback, detail.toString());
        } catch (Exception ex) {
            finishReport(job, claim, report, session, "FAILED", false, session.getCompleteness(), "Chưa tạo được nhận xét từ Giáo viên AI. Bạn có thể nhấn thử lại ngay bên dưới.", body(session, spoken, null));
        } finally {
            try {
                String fallbackProvider = "openai-compatible";
                usage.record(com.example.tnenglish.speakingservice.usage.SpeakingUsageLogger.Entry.forSession(
                        "report:" + claim, session, "LLM_REPORT", raw == null ? fallbackProvider : raw.provider(),
                        raw == null ? reportModel : raw.model(), "TOKENS",
                        raw == null ? 0 : raw.inputTokens(), raw == null ? 0 : raw.outputTokens(),
                        (int) ((System.nanoTime() - started) / 1_000_000L), raw != null));
            } catch (RuntimeException ignored) { /* Do not trigger provider retries for telemetry failure. */ }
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
            reports.findBySessionIdAndTranscriptRevisionAndRubricVersion(sessionId, revision, EvaluationPolicy.rubric(mapper, session, properties)).ifPresent(report -> {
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
            if (session == null || session.getDeletedAt() != null || session.getPurgedAt() != null) return;
            ReportEntity report = reports.findBySessionIdAndTranscriptRevisionAndRubricVersion(job.getSessionId(), job.getTranscriptRevision(), EvaluationPolicy.rubric(mapper, session, properties)).orElse(null);
            if (report == null || session.getTranscriptRevision() != job.getTranscriptRevision()) return;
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
        com.example.tnenglish.speakingservice.usage.SpeakingAppLocks.acquire(
                jdbc, "speaking-user:" + userId, 5000, SpeakingErrorCode.AUTH_UNAVAILABLE);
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

}
