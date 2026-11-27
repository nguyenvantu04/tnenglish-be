package com.example.tnenglish.speakingservice.session;

import com.example.tnenglish.speakingservice.SpeakingProperties;
import com.example.tnenglish.speakingservice.assessment.EvaluationContext;
import com.example.tnenglish.speakingservice.assessment.EvaluationPolicy;
import com.example.tnenglish.speakingservice.assessment.PracticeEvaluation;
import com.example.tnenglish.speakingservice.integration.ProviderClients;
import com.example.tnenglish.speakingservice.operations.RuntimeSettingsService;
import com.example.tnenglish.speakingservice.usage.ProviderBudget;
import com.example.tnenglish.speakingservice.usage.SpeakingAppLocks;
import com.example.tnenglish.speakingservice.usage.SpeakingUsageLogger;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.annotation.PreDestroy;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * Evaluates cumulative committed WebRTC turns in the background without blocking the LiveKit/Gemini media plane.
 * Evaluation attaches to the latest committed ASSISTANT turn when it succeeds, or degrades cleanly if unavailable.
 */
@Service
public class RealtimeObjectiveEvaluator {
    private final SessionRepository sessions;
    private final TurnRepository turns;
    private final ProviderClients providers;
    private final ProviderBudget budget;
    private final SpeakingUsageLogger usage;
    private final RuntimeSettingsService settings;
    private final SpeakingProperties properties;
    private final ObjectMapper mapper;
    private final JdbcTemplate jdbc;
    private final TransactionTemplate tx;
    private final Set<UUID> running = ConcurrentHashMap.newKeySet();
    private final Set<UUID> dirty = ConcurrentHashMap.newKeySet();
    private final ExecutorService executor = Executors.newVirtualThreadPerTaskExecutor();

    public RealtimeObjectiveEvaluator(SessionRepository sessions, TurnRepository turns,
                                      ProviderClients providers, ProviderBudget budget,
                                      SpeakingUsageLogger usage, RuntimeSettingsService settings,
                                      SpeakingProperties properties, ObjectMapper mapper,
                                      JdbcTemplate jdbc, PlatformTransactionManager transactions) {
        this.sessions = sessions;
        this.turns = turns;
        this.providers = providers;
        this.budget = budget;
        this.usage = usage;
        this.settings = settings;
        this.properties = properties;
        this.mapper = mapper;
        this.jdbc = jdbc;
        this.tx = new TransactionTemplate(transactions);
    }

    @PreDestroy
    public void shutdown() {
        executor.shutdownNow();
    }

    public void scheduleIfReady(UUID sessionId) {
        if (sessionId == null || !settings.liveObjectiveEvalEnabled()) return;
        dirty.add(sessionId);
        if (!running.add(sessionId)) return;
        executor.submit(() -> {
            try {
                do {
                    dirty.remove(sessionId);
                    evaluateLatest(sessionId);
                } while (dirty.contains(sessionId) && settings.liveObjectiveEvalEnabled());
            } finally {
                running.remove(sessionId);
                if (dirty.remove(sessionId)) scheduleIfReady(sessionId);
            }
        });
    }

    /** Package-visible for deterministic unit testing without thread sleeps. */
    void evaluateLatest(UUID sessionId) {
        SessionEntity session = sessions.findById(sessionId).orElse(null);
        if (session == null || session.getDeletedAt() != null || !"REALTIME".equals(session.getMode())
                || (!"IN_PROGRESS".equals(session.getStatus()) && !"FINISHING".equals(session.getStatus()))) {
            return;
        }
        JsonNode snapshot = readSnapshot(session);
        JsonNode objectives = EvaluationPolicy.objectives(mapper, snapshot);
        if (!objectives.isArray() || objectives.isEmpty()) return;

        String evalModel = EvaluationPolicy.liveObjectiveModel(settings);
        if (evalModel == null || evalModel.isBlank() || !settings.textConfigured()) return;

        List<TurnEntity> committed = turns.findBySessionIdOrderByTurnOrderAsc(sessionId);
        TurnEntity latestAssistant = null;
        int latestUserOrder = 0;
        int latestEvaluatedOrder = 0;
        for (TurnEntity turn : committed) {
            if ("USER".equals(turn.getRole()) && turn.getRawText() != null && !turn.getRawText().isBlank()
                    && !turn.isInterrupted() && !turn.isTruncated()) {
                latestUserOrder = turn.getTurnOrder();
            }
            if ("ASSISTANT".equals(turn.getRole()) && !"SYSTEM".equals(turn.getInputMode()) && !turn.isInterrupted()) {
                latestAssistant = turn;
                if (turn.getFeedbackJson() != null) latestEvaluatedOrder = turn.getTurnOrder();
            }
        }
        if (latestUserOrder == 0 || latestAssistant == null || latestAssistant.getFeedbackJson() != null
                || latestAssistant.getTurnOrder() < latestUserOrder || latestEvaluatedOrder >= latestAssistant.getTurnOrder()) {
            return;
        }

        int targetOrder = latestAssistant.getTurnOrder();
        List<TurnEntity> prefix = committed.stream()
                .filter(turn -> turn.getTurnOrder() <= targetOrder)
                .toList();
        Map<String, String> evidence = EvaluationContext.evidence(prefix);
        if (evidence.isEmpty()) return;

        boolean numericRubric = EvaluationPolicy.numericRubric(mapper, session);
        String context = EvaluationContext.compactPayload(mapper, objectives, prefix, evidence);
        StringBuilder promptBuilder = new StringBuilder(EvaluationPolicy.instructions(mapper, session, false));
        promptBuilder.append("\nScenario: ").append(snapshot.path("title").asText(""))
                .append(" | ").append(snapshot.path("background").asText(""));
        String latestUserId = prefix.stream().filter(turn -> "USER".equals(turn.getRole()))
                .reduce((first, second) -> second).orElseThrow().getId().toString();
        promptBuilder.append("\nFeedback and corrections must refer only to the latest learner turn ").append(latestUserId)
                .append(". Objective assessment remains cumulative; do not repeat corrections from earlier turns. Keep feedback and reasons concise (1 short sentence).");
        String prompt = promptBuilder.toString();
        UUID targetTurnId = latestAssistant.getId();
        String opKey = "live-eval:" + sessionId + ":" + targetTurnId;
        long startedNs = System.nanoTime();
        try {
            if (!usage.claim(SpeakingUsageLogger.Entry.forSession(opKey, session, "LLM_REALTIME_EVAL",
                    "openai-compatible", evalModel, "TOKENS", 0, 0, 0, false))) return;
            budget.reserve(sessionId);
            ProviderClients.TextResult raw = providers.evaluateWithUsage(prompt, context, evalModel, 1400);
            int durationMs = (int) ((System.nanoTime() - startedNs) / 1_000_000L);
            JsonNode validated = PracticeEvaluation.latestTurnCorrections(
                    PracticeEvaluation.validate(mapper, raw.text(), objectives, evidence, false, numericRubric), latestUserId);
            try {
                usage.record(SpeakingUsageLogger.Entry.forSession(opKey, session, "LLM_REALTIME_EVAL",
                        raw.provider(), raw.model(), "TOKENS", raw.inputTokens(), raw.outputTokens(), durationMs, true));
            } catch (RuntimeException ignoredTelemetry) { /* Preserve validated feedback even if telemetry is unavailable. */ }
            tx.executeWithoutResult(status -> {
                SpeakingAppLocks.acquire(jdbc, "speaking-user:" + session.getUserId(), 5000,
                        com.example.tnenglish.speakingservice.SpeakingErrorCode.AUTH_UNAVAILABLE);
                SessionEntity fresh = sessions.findById(sessionId).orElse(null);
                if (fresh == null || fresh.getDeletedAt() != null || fresh.getPurgedAt() != null) return;
                turns.findByIdAndSessionId(targetTurnId, sessionId)
                        .filter(turn -> "ASSISTANT".equals(turn.getRole()) && turn.getFeedbackJson() == null)
                        .ifPresent(turn -> {
                            turn.setFeedbackJson(validated.toString());
                            turns.save(turn);
                            fresh.setUpdatedAt(Instant.now());
                            sessions.save(fresh);
                        });
            });
        } catch (RuntimeException ignored) {
            int durationMs = (int) ((System.nanoTime() - startedNs) / 1_000_000L);
            String providerName = "openai-compatible";
            try {
                usage.record(SpeakingUsageLogger.Entry.forSession(opKey, session, "LLM_REALTIME_EVAL",
                        providerName, evalModel, "TOKENS", 0, 0, durationMs, false));
            } catch (RuntimeException logEx) {
                // Never fail media or background worker on telemetry error.
            }
        }
    }

    private JsonNode readSnapshot(SessionEntity session) {
        try { return mapper.readTree(session.getSnapshotJson()); }
        catch (Exception ex) { return mapper.createObjectNode(); }
    }
}
