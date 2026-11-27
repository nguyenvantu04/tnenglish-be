package com.example.tnenglish.vocabularyservice.learning.application;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import com.example.tnenglish.vocabularyservice.integration.auth.AuthEntitlementClient;
import com.example.tnenglish.vocabularyservice.learning.application.EligibleWordSource.WordAccess;
import com.example.tnenglish.vocabularyservice.learning.application.LearningPersistence.CommitBatch;
import com.example.tnenglish.vocabularyservice.learning.application.LearningPersistence.StoredReceipt;
import com.example.tnenglish.vocabularyservice.learning.application.LearningPersistence.StoredSession;
import com.example.tnenglish.vocabularyservice.learning.application.LearningPersistence.UniqueProgressException;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.EligibleWord;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.PlanInput;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.PlannedSession;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.ProgressState;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.SessionItem;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.SessionState;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.Transition;
import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.stereotype.Service;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Clock;
import java.time.Instant;
import java.util.HexFormat;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.BiFunction;
import java.util.function.Function;

@Service
public class SessionApplicationService {
    private final VocabularyWriteGate writes;
    private final LearningPersistence persistence;
    private final AuthEntitlementClient entitlements;
    private final SessionEngine engine;
    private final Clock clock;
    private final ObjectMapper objectMapper;
    private final EligibleWordSource access;

    public SessionApplicationService(
            VocabularyWriteGate writes,
            LearningPersistence persistence,
            AuthEntitlementClient entitlements,
            SessionEngine engine,
            Clock clock,
            ObjectMapper objectMapper,
            EligibleWordSource access) {
        this.writes = writes;
        this.persistence = persistence;
        this.entitlements = entitlements;
        this.engine = engine;
        this.clock = clock;
        this.objectMapper = objectMapper;
        this.access = access;
    }

    public void assertReady(Learner learner) {
        writes.assertEnabled();
        resolveActive(learner);
    }

    /** Availability is read-only: no session, receipt or review schedule is written. */
    public <T> T availability(Learner learner, Function<EntitlementLookup, T> query) {
        return query.apply(resolveActive(learner));
    }

    public SessionView create(Learner learner, UUID idempotencyKey, CreateCommand command, List<EligibleWord> words) {
        return create(learner, idempotencyKey, command, lookup -> words);
    }

    public SessionView create(
            Learner learner,
            UUID idempotencyKey,
            CreateCommand command,
            Function<EntitlementLookup, List<EligibleWord>> words) {
        writes.assertEnabled();
        EntitlementLookup lookup = resolveActive(learner);
        Instant acceptedAt = clock.instant();
        String hash = hash("CREATE", command.source(), String.valueOf(command.sourceId()), command.intent(),
                command.mode(), String.valueOf(command.limit()), String.valueOf(command.seed()));
        StoredReceipt fast = persistence.read(view -> view.findReceipt(learner.userId(), idempotencyKey).orElse(null));
        if (fast != null) {
            return authorizeReceipt(learner, lookup, replay(fast, hash));
        }
        List<EligibleWord> loaded = words.apply(lookup);
        try {
            return persistence.write(acceptedAt, view -> {
                StoredReceipt existing = view.findReceipt(learner.userId(), idempotencyKey).orElse(null);
                if (existing != null) {
                    return authorizeReceipt(learner, lookup, replay(existing, hash));
                }
                List<EligibleWord> allowed = loaded.stream()
                        .filter(word -> allowedBySnapshot(learner, lookup, word))
                        .toList();
                Map<Long, ProgressState> progress = SessionEngine.index(view.loadProgress(
                        learner.userId(), allowed.stream().map(EligibleWord::id).toList()));
                PlannedSession planned = engine.plan(new PlanInput(
                        UUID.randomUUID(), learner.userId(), command.source(), command.sourceId(), command.intent(),
                        command.mode(), command.limit(), command.seed(), allowed, progress), clock);
                // Kiểm tra lại số từ sau khi chọn theo tiến độ hiện tại, trước mọi ghi phiên.
                // Giữ nguyên thuật toán chọn từ, SM2 và các lượt lặp của engine.
                if ("WORD_SET".equals(command.source()) && command.limit() != null && planned.items().stream()
                        .map(SessionItem::vocabularyId).distinct().count() < command.limit()) {
                    throw new AppException(VocabularyErrorCode.INSUFFICIENT_ELIGIBLE_WORDS);
                }
                Map<Long, EligibleWordSource.WordAccess> locked = view.lockCreateCatalog(
                        command.source(), command.sourceId(),
                        planned.items().stream().map(SessionItem::vocabularyId).distinct().toList());
                for (SessionItem item : planned.items()) {
                    // Missing adapter entries fail closed; participating writers share these parent locks.
                    assertLiveWord(learner, lookup, locked == null ? null : locked.get(item.vocabularyId()));
                    assertLiveWord(learner, lookup, access.access(item.vocabularyId()));
                }
                SessionView created = present(learner, lookup, SessionView.from(
                        planned.session(), planned.items(), acceptedAt, false, null), true);
                StoredReceipt raced = view.findReceipt(learner.userId(), idempotencyKey).orElse(null);
                if (raced != null) {
                    return authorizeReceipt(learner, lookup, replay(raced, hash));
                }
                view.save(new CommitBatch(planned.session(), planned.items(), null, null, false,
                        new StoredReceipt(idempotencyKey, hash, write(created)), acceptedAt));
                return created;
            });
        } catch (LearningPersistence.DuplicateReceiptException ex) {
            return reread(learner, idempotencyKey, hash);
        }
    }

    public SessionView get(Learner learner, UUID sessionId) {
        EntitlementLookup lookup = resolveActive(learner);
        return persistence.read(view -> present(learner, lookup, SessionView.from(
                requireOwned(view, learner, sessionId).session(),
                requireOwned(view, learner, sessionId).items(),
                clock.instant(),
                false,
                null), true));
    }

    public SessionView reveal(Learner learner, UUID sessionId, UUID eventId, UUID occurrenceId, int expectedRevision) {
        return act(learner, sessionId, eventId, "REVEAL", occurrenceId, expectedRevision, null, null, (stored, tx) ->
                engine.reveal(stored.session(), stored.items(), occurrenceId, expectedRevision, clock.instant()));
    }

    public SessionView check(
            Learner learner,
            UUID sessionId,
            UUID eventId,
            UUID occurrenceId,
            int expectedRevision,
            String text) {
        return act(learner, sessionId, eventId, "CHECK:" + text, occurrenceId, expectedRevision, null, null, (stored, tx) ->
                engine.check(stored.session(), stored.items(), occurrenceId, expectedRevision, text, clock.instant()));
    }

    public SessionView rate(
            Learner learner,
            UUID sessionId,
            UUID eventId,
            UUID occurrenceId,
            int expectedSessionRevision,
            int expectedProgressRevision,
            String rating) {
        return act(learner, sessionId, eventId, "RATE:" + rating, occurrenceId, expectedSessionRevision,
                expectedProgressRevision, rating, (stored, tx) -> {
                    SessionItem item = stored.items().stream()
                            .filter(candidate -> candidate.occurrenceId().equals(occurrenceId))
                            .findFirst()
                            .orElseThrow(() -> new AppException(VocabularyErrorCode.INVALID_SESSION_STATE));
                    ProgressState progress = "CRAM".equals(stored.session().intent())
                            ? ProgressState.fresh().withVocabularyId(item.vocabularyId())
                            : tx.lockProgress(learner.userId(), item.vocabularyId());
                    return engine.rate(stored.session(), stored.items(), progress, occurrenceId,
                            expectedSessionRevision, expectedProgressRevision, rating, clock.instant());
                });
    }

    public SessionView complete(Learner learner, UUID sessionId, UUID eventId, int expectedRevision) {
        return terminal(learner, sessionId, eventId, expectedRevision, false);
    }

    public SessionView abandon(Learner learner, UUID sessionId, UUID eventId, int expectedRevision) {
        return terminal(learner, sessionId, eventId, expectedRevision, true);
    }

    private SessionView terminal(Learner learner, UUID sessionId, UUID eventId, int expectedRevision, boolean abandon) {
        writes.assertEnabled();
        EntitlementLookup lookup = resolveActive(learner);
        Instant acceptedAt = clock.instant();
        String hash = hash(abandon ? "ABANDON" : "COMPLETE", sessionId.toString(), String.valueOf(expectedRevision));
        try {
            return persistence.write(acceptedAt, tx -> {
                StoredSession stored = lockOwned(tx, learner, sessionId);
                StoredReceipt existing = tx.findReceipt(learner.userId(), eventId).orElse(null);
                if (existing != null) {
                    return authorizeReceipt(learner, lookup, replay(existing, hash));
                }
                SessionState finished = engine.finish(stored.session(), stored.items(), expectedRevision, acceptedAt, abandon)
                        .withSummary(SessionEngine.countSummary(stored.items(), stored.session().reinforcementCount()));
                SessionView result = present(learner, lookup, SessionView.from(
                        finished, stored.items(), acceptedAt, false, null), false);
                tx.save(new CommitBatch(finished, stored.items(), null, null, false,
                        new StoredReceipt(eventId, hash, write(result)), acceptedAt));
                return result;
            });
        } catch (LearningPersistence.DuplicateReceiptException ex) {
            return reread(learner, eventId, hash);
        }
    }

    private SessionView act(
            Learner learner,
            UUID sessionId,
            UUID eventId,
            String action,
            UUID occurrenceId,
            int expectedRevision,
            Integer expectedProgressRevision,
            String rating,
            BiFunction<StoredSession, LearningPersistence.WriteView, Transition> operation) {
        writes.assertEnabled();
        EntitlementLookup lookup = resolveActive(learner);
        Instant acceptedAt = clock.instant();
        String hash = hash(action, sessionId.toString(), String.valueOf(occurrenceId), String.valueOf(expectedRevision),
                String.valueOf(expectedProgressRevision), String.valueOf(rating));
        try {
            return persistence.write(acceptedAt, tx -> {
                StoredSession stored = lockOwned(tx, learner, sessionId);
                StoredReceipt existing = tx.findReceipt(learner.userId(), eventId).orElse(null);
                if (existing != null) {
                    return authorizeReceipt(learner, lookup, replay(existing, hash));
                }
                assertLiveAccess(learner, lookup, stored.items(), occurrenceId);
                Transition transition = operation.apply(stored, tx);
                int reinforcement = stored.session().reinforcementCount() + (transition.reinforcement() ? 1 : 0);
                SessionState counted = transition.session()
                        .withReinforcement(reinforcement)
                        .withSummary(SessionEngine.countSummary(transition.items(), reinforcement));
                SessionView result = present(learner, lookup, SessionView.from(
                        counted, transition.items(), acceptedAt,
                        transition.againRequeued(), transition.reinforcement()), true);
                tx.save(new CommitBatch(
                        counted,
                        transition.items(),
                        transition.progressWrite(),
                        transition.review(),
                        transition.review() != null,
                        new StoredReceipt(eventId, hash, write(result)),
                        acceptedAt));
                return result;
            });
        } catch (UniqueProgressException ex) {
            throw new AppException(VocabularyErrorCode.REVISION_CONFLICT);
        } catch (LearningPersistence.DuplicateReceiptException ex) {
            return reread(learner, eventId, hash);
        }
    }

    private StoredSession lockOwned(LearningPersistence.WriteView tx, Learner learner, UUID sessionId) {
        StoredSession stored;
        try {
            stored = tx.lockSession(sessionId);
        } catch (UniqueProgressException ex) {
            throw new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND);
        }
        if (stored == null || stored.session() == null || !learner.userId().equals(stored.session().userId())) {
            throw new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND);
        }
        return stored;
    }

    private StoredSession requireOwned(LearningPersistence.ReadView view, Learner learner, UUID sessionId) {
        StoredSession stored = view.findSession(sessionId)
                .orElseThrow(() -> new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND));
        if (!learner.userId().equals(stored.session().userId())) {
            throw new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND);
        }
        return stored;
    }

    private SessionView reread(Learner learner, UUID eventId, String hash) {
        EntitlementLookup lookup = resolveActive(learner);
        return persistence.read(view -> authorizeReceipt(learner, lookup, replay(view.findReceipt(learner.userId(), eventId)
                .orElseThrow(() -> new AppException(VocabularyErrorCode.REVISION_CONFLICT)), hash)));
    }

    private SessionView authorizeReceipt(Learner learner, EntitlementLookup lookup, SessionView replayed) {
        return present(learner, lookup, replayed, true);
    }

    private SessionView replay(StoredReceipt receipt, String hash) {
        if (!receipt.payloadHash().equals(hash)) {
            throw new AppException(VocabularyErrorCode.IDEMPOTENCY_KEY_REUSED);
        }
        try {
            var payload = objectMapper.readTree(receipt.receiptJson());
            if (payload instanceof com.fasterxml.jackson.databind.node.ObjectNode fields) {
                String itemMode = fields.path("itemMode").isTextual()
                        ? fields.path("itemMode").asText() : fields.path("mode").asText();
                if (!"CLOZE".equals(itemMode)) fields.putNull("clozePrompt");
            }
            // Sanitize response-only legacy fields; do not rewrite receipts or create another event.
            return objectMapper.treeToValue(payload, SessionView.class);
        } catch (JsonProcessingException ex) {
            throw new AppException(VocabularyErrorCode.DEPENDENCY_UNAVAILABLE);
        }
    }

    private void assertLiveAccess(Learner learner, EntitlementLookup lookup, List<SessionItem> items, UUID occurrenceId) {
        SessionItem item = items.stream().filter(candidate -> candidate.occurrenceId().equals(occurrenceId)).findFirst()
                .orElseThrow(() -> new AppException(VocabularyErrorCode.INVALID_SESSION_STATE));
        assertLiveWord(learner, lookup, access.access(item.vocabularyId()));
    }

    private SessionView present(Learner learner, EntitlementLookup lookup, SessionView view, boolean failClosed) {
        if (view.vocabularyId() == null) {
            return hasProtected(view) ? view.redacted() : view;
        }
        try {
            assertLiveWord(learner, lookup, access.access(view.vocabularyId()));
            return view;
        } catch (AppException ex) {
            if (failClosed) {
                throw ex;
            }
            return view.redacted();
        }
    }

    private void assertLiveWord(Learner learner, EntitlementLookup lookup, WordAccess live) {
        if (live == null || !live.exists() || !live.published()) {
            throw new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND);
        }
        if (live.premium() && !learner.admin() && lookup != EntitlementLookup.PREMIUM) {
            throw new AppException(VocabularyErrorCode.PREMIUM_REQUIRED);
        }
    }

    private boolean allowedBySnapshot(Learner learner, EntitlementLookup lookup, EligibleWord word) {
        if (!word.published()) {
            return false;
        }
        if (!word.premium() || learner.admin()) {
            return true;
        }
        return lookup == EntitlementLookup.PREMIUM;
    }

    private EntitlementLookup resolveActive(Learner learner) {
        if (!learner.authenticated()) {
            throw new AppException(VocabularyErrorCode.AUTH_REQUIRED);
        }
        EntitlementLookup lookup = entitlements.lookup(learner.userId());
        if (lookup == EntitlementLookup.UNAVAILABLE || lookup == EntitlementLookup.NOT_CONSULTED) {
            throw new AppException(VocabularyErrorCode.ENTITLEMENT_UNAVAILABLE);
        }
        if (lookup == EntitlementLookup.DEACTIVATED) {
            throw new AppException(VocabularyErrorCode.ACCOUNT_DEACTIVATED);
        }
        if (lookup == EntitlementLookup.ABSENT) {
            throw new AppException(VocabularyErrorCode.ACCOUNT_NOT_FOUND);
        }
        if (lookup != EntitlementLookup.PREMIUM && lookup != EntitlementLookup.NOT_PREMIUM) {
            throw new AppException(VocabularyErrorCode.ENTITLEMENT_UNAVAILABLE);
        }
        return lookup;
    }

    private static boolean hasProtected(SessionView view) {
        return view.prompt() != null || view.answer() != null || view.ipa() != null || view.example() != null
                || view.imageUrl() != null || view.audioUrl() != null || view.listeningText() != null
                || (view.summary() != null && !view.summary().isBlank());
    }

    private String write(SessionView view) {
        try {
            return objectMapper.writeValueAsString(view);
        } catch (JsonProcessingException ex) {
            throw new AppException(VocabularyErrorCode.DEPENDENCY_UNAVAILABLE);
        }
    }

    static String hash(String... parts) {
        try {
            MessageDigest digest = MessageDigest.getInstance("SHA-256");
            StringBuilder canonical = new StringBuilder();
            for (String part : parts) {
                String value = part == null ? "" : part;
                canonical.append(value.length()).append(':').append(value).append(';');
            }
            return HexFormat.of().formatHex(digest.digest(canonical.toString().getBytes(StandardCharsets.UTF_8)));
        } catch (Exception ex) {
            throw new IllegalStateException(ex);
        }
    }

    public record CreateCommand(String source, Long sourceId, String intent, String mode, Integer limit, long seed) {
    }

    /** Counts derived from persisted occurrences, not answer correctness or client clicks. */
    public record QueueProgress(int completedTurns, int remainingTurns, int repeatTurns,
                                int currentExposure, int maxExposures) { }

    public record SessionView(
            UUID sessionId,
            String status,
            int revision,
            String intent,
            String mode,
            String source,
            UUID occurrenceId,
            Long vocabularyId,
            String itemState,
            Integer expectedProgressRevision,
            String prompt,
            String ipa,
            String answer,
            String example,
            String imageUrl,
            String audioUrl,
            List<SessionEngine.RatingPreview> ratingPreviews,
            int uniqueTotal,
            int uniqueCompleted,
            int reinforcementCount,
            boolean againRequeued,
            String againPolicy,
            String scheduleImpact,
            Instant expiresAt,
            String summary,
            Instant previewAsOf,
            Instant asOf,
            String itemMode,
            String clozePrompt,
            String checkOutcome,
            String userAnswer,
            String listeningText,
            QueueProgress queueProgress) {
        /** Compatibility with the listening DTO; historical receipts omit queueProgress. */
        public SessionView(
                UUID sessionId, String status, int revision, String intent, String mode, String source,
                UUID occurrenceId, Long vocabularyId, String itemState, Integer expectedProgressRevision,
                String prompt, String ipa, String answer, String example, String imageUrl, String audioUrl,
                List<SessionEngine.RatingPreview> ratingPreviews, int uniqueTotal, int uniqueCompleted,
                int reinforcementCount, boolean againRequeued, String againPolicy, String scheduleImpact,
                Instant expiresAt, String summary, Instant previewAsOf, Instant asOf,
                String itemMode, String clozePrompt, String checkOutcome, String userAnswer, String listeningText) {
            this(sessionId, status, revision, intent, mode, source, occurrenceId, vocabularyId, itemState,
                    expectedProgressRevision, prompt, ipa, answer, example, imageUrl, audioUrl, ratingPreviews,
                    uniqueTotal, uniqueCompleted, reinforcementCount, againRequeued, againPolicy,
                    scheduleImpact, expiresAt, summary, previewAsOf, asOf, itemMode, clozePrompt,
                    checkOutcome, userAnswer, listeningText, null);
        }

        /** Retains the previous Java DTO constructor; older receipts also omit listeningText. */
        public SessionView(
                UUID sessionId, String status, int revision, String intent, String mode, String source,
                UUID occurrenceId, Long vocabularyId, String itemState, Integer expectedProgressRevision,
                String prompt, String ipa, String answer, String example, String imageUrl, String audioUrl,
                List<SessionEngine.RatingPreview> ratingPreviews, int uniqueTotal, int uniqueCompleted,
                int reinforcementCount, boolean againRequeued, String againPolicy, String scheduleImpact,
                Instant expiresAt, String summary, Instant previewAsOf, Instant asOf,
                String itemMode, String clozePrompt, String checkOutcome, String userAnswer) {
            this(sessionId, status, revision, intent, mode, source, occurrenceId, vocabularyId, itemState,
                    expectedProgressRevision, prompt, ipa, answer, example, imageUrl, audioUrl, ratingPreviews,
                    uniqueTotal, uniqueCompleted, reinforcementCount, againRequeued, againPolicy,
                    scheduleImpact, expiresAt, summary, previewAsOf, asOf, itemMode, clozePrompt,
                    checkOutcome, userAnswer, null);
        }

        static SessionView from(SessionState session, List<SessionItem> items, Instant now, boolean requeued, Boolean reinforcement) {
            boolean expired = "ACTIVE".equals(session.status()) && !now.isBefore(session.expiresAt());
            SessionItem active = expired ? null : items.stream()
                    .filter(item -> "QUESTION".equals(item.state()) || "REVEALED".equals(item.state()))
                    .findFirst()
                    .orElse(null);
            boolean showAnswer = active != null && "REVEALED".equals(active.state());
            String activeItemMode = active != null ? (active.itemMode() != null ? active.itemMode() : session.mode()) : session.mode();
            boolean reverse = "REVERSE".equals(activeItemMode);
            boolean typing = "TYPING".equals(activeItemMode);
            boolean listening = "LISTENING".equals(activeItemMode);
            boolean cloze = "CLOZE".equals(activeItemMode);
            boolean cram = "CRAM".equals(session.intent());
            String prompt = null;
            String answer = null;
            String ipa = null;
            String audioUrl = null;
            if (active != null) {
                if (reverse || typing) {
                    prompt = active.promptMeaning();
                    if (showAnswer) {
                        answer = active.promptWord();
                        ipa = active.promptIpa();
                        audioUrl = active.audioUrl();
                    }
                } else if (listening) {
                    prompt = null;
                    audioUrl = active.audioUrl();
                    if (showAnswer) {
                        answer = active.promptWord();
                        ipa = active.promptIpa();
                    }
                } else if (cloze) {
                    prompt = active.clozePrompt() != null ? active.clozePrompt() : active.promptMeaning();
                    if (showAnswer) {
                        answer = active.promptWord();
                        ipa = active.promptIpa();
                        audioUrl = active.audioUrl();
                    }
                } else {
                    prompt = active.promptWord();
                    ipa = active.promptIpa();
                    audioUrl = active.audioUrl();
                    if (showAnswer) {
                        answer = active.promptMeaning();
                    }
                }
            }
            String status = expired ? "EXPIRED" : session.status();
            int unique = (int) items.stream().map(SessionItem::vocabularyId).distinct().count();
            int done = SessionEngine.uniqueCompleted(items);
            Instant previewAsOf = null;
            List<SessionEngine.RatingPreview> previews = List.of();
            if (!cram && showAnswer && active != null && active.previewAsOf() != null && active.pinnedStatus() != null) {
                previewAsOf = active.previewAsOf();
                ProgressState pinned = new ProgressState(
                        active.vocabularyId(), active.pinnedEase(), active.pinnedInterval(), active.pinnedRepetitions(),
                        active.pinnedStatus(), active.pinnedNextReviewAt(), active.expectedProgressRevision(), 0, 0, true);
                previews = SessionEngine.previews(pinned, previewAsOf);
            }
            String schedule = cram ? "NONE" : "SRS";
            String summary = session.summary() == null
                    ? SessionEngine.countSummary(items, session.reinforcementCount())
                    : session.summary();
            return new SessionView(
                    session.id(), status, session.revision(), session.intent(), session.mode(), session.source(),
                    active == null ? null : active.occurrenceId(),
                    active == null ? null : active.vocabularyId(),
                    active == null ? null : active.state(),
                    active == null ? null : active.expectedProgressRevision(),
                    prompt, ipa, answer,
                    showAnswer && active != null ? active.example() : null,
                    showAnswer && active != null ? active.imageUrl() : null,
                    showAnswer && active != null ? active.audioUrl() : audioUrl,
                    previews, unique, done, session.reinforcementCount(),
                    requeued, SessionEngine.AGAIN_POLICY, schedule, session.expiresAt(), summary, previewAsOf, now,
                    activeItemMode,
                    active != null && cloze ? active.clozePrompt() : null,
                    active != null ? active.checkOutcome() : null,
                    active != null ? active.userAnswer() : null,
                    active != null && listening ? active.promptWord() : null,
                    new QueueProgress(
                            (int) items.stream().filter(item -> "DONE".equals(item.state())).count(),
                            (int) items.stream().filter(item -> "QUESTION".equals(item.state())
                                    || "REVEALED".equals(item.state()) || "QUEUED".equals(item.state())).count(),
                            (int) items.stream().filter(item -> item.exposureCount() > 1
                                    && ("QUESTION".equals(item.state()) || "REVEALED".equals(item.state())
                                    || "QUEUED".equals(item.state()))).count(),
                            active == null ? 0 : active.exposureCount(), SessionEngine.MAX_AGAIN));
        }

        SessionView redacted() {
            return new SessionView(
                    sessionId, status, revision, intent, mode, source,
                    null, null, null, null,
                    null, null, null, null, null, null,
                    List.of(), uniqueTotal, uniqueCompleted, reinforcementCount, againRequeued,
                    againPolicy, scheduleImpact, expiresAt, summary, null, asOf,
                    null, null, null, null, null, null);
        }
    }
}
