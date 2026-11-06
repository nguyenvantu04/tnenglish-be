package com.example.tnenglish.vocabularyservice.learning;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import com.example.tnenglish.vocabularyservice.integration.auth.AuthEntitlementClient;
import com.example.tnenglish.vocabularyservice.learning.application.EligibleWordSource;
import com.example.tnenglish.vocabularyservice.learning.application.SessionApplicationService;
import com.example.tnenglish.vocabularyservice.learning.application.SessionApplicationService.CreateCommand;
import com.example.tnenglish.vocabularyservice.learning.application.SessionApplicationService.SessionView;
import com.example.tnenglish.vocabularyservice.learning.application.VocabularyWriteGate;
import com.example.tnenglish.vocabularyservice.learning.domain.LegacySm2Scheduler;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.EligibleWord;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.ProgressState;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class SessionEngineTest {
    private static final Instant NOW = Instant.parse("2026-11-01T03:00:00Z");
    private final Clock clock = Clock.fixed(NOW, ZoneOffset.UTC);
    private final SessionEngine engine = new SessionEngine();
    private final ObjectMapper mapper = new ObjectMapper().findAndRegisterModules();

    @Test
    void legacyHardIsFailureAndEasyCanMaster() {
        LegacySm2Scheduler scheduler = new LegacySm2Scheduler();
        ProgressState fresh = ProgressState.fresh().withVocabularyId(1);
        var hard = scheduler.apply(fresh.easeFactor(), fresh.intervalDays(), fresh.repetitions(), 2, NOW);
        assertThat(hard.intervalDays()).isEqualTo(1);
        assertThat(hard.repetitions()).isZero();
        assertThat(hard.status()).isEqualTo("LEARNING");
        ProgressState reviewing = new ProgressState(1, 2.5, 20, 2, "REVIEWING", NOW, 4, 2, 0, true);
        var easy = scheduler.apply(reviewing.easeFactor(), reviewing.intervalDays(), reviewing.repetitions(), 5, NOW);
        assertThat(easy.intervalDays()).isEqualTo(50);
        assertThat(easy.status()).isEqualTo("MASTERED");
        assertThat(easy.easeFactor()).isCloseTo(2.6, org.assertj.core.data.Offset.offset(0.000_001));
    }

    @Test
    void wordSetQueueIsDueIncludingMasteredThenNewAndDailyExcludesNew() {
        List<EligibleWord> words = List.of(
                word(1, 1), word(2, 2), word(3, 3));
        var dueMastered = new ProgressState(1, 2.5, 21, 3, "MASTERED", NOW.minusSeconds(60), 3, 3, 0, true);
        var notDue = new ProgressState(2, 2.5, 6, 2, "REVIEWING", NOW.plusSeconds(86_400 * 3), 2, 2, 0, true);
        var planned = engine.plan(new SessionEngine.PlanInput(
                UUID.randomUUID(), "u", "WORD_SET", 9L, "SRS", "FLASHCARD", 20, 1, words,
                SessionEngine.index(List.of(dueMastered, notDue))), clock);
        assertThat(planned.items()).extracting(item -> item.vocabularyId()).containsExactly(1L, 3L);
        var daily = engine.plan(new SessionEngine.PlanInput(
                UUID.randomUUID(), "u", "DAILY_DUE", null, "SRS", "REVERSE", 20, 1, words,
                SessionEngine.index(List.of(dueMastered, notDue))), clock);
        assertThat(daily.items()).extracting(item -> item.vocabularyId()).containsExactly(1L);
    }

    @Test
    void revealThenRateAndRejectRatingBeforeReveal() {
        InMemoryLearningPersistence store = new InMemoryLearningPersistence();
        SessionApplicationService service = service(store, true, EntitlementLookup.PREMIUM);
        Learner learner = new Learner(true, "u", false);
        SessionView created = service.create(learner, UUID.randomUUID(), command("SRS"), List.of(word(7, 1)));
        assertThat(created.answer()).isNull();
        assertThatThrownBy(() -> service.rate(learner, created.sessionId(), UUID.randomUUID(), created.occurrenceId(), 0, 0, "GOOD"))
                .extracting(ex -> ((AppException) ex).getErrorCode())
                .isEqualTo(VocabularyErrorCode.INVALID_SESSION_STATE);
        SessionView revealed = service.reveal(learner, created.sessionId(), UUID.randomUUID(), created.occurrenceId(), 0);
        assertThat(revealed.answer()).isEqualTo("meaning-7");
        SessionView rated = service.rate(learner, created.sessionId(), UUID.randomUUID(), created.occurrenceId(), 1, 0, "GOOD");
        assertThat(rated.revision()).isEqualTo(2);
        assertThat(store.progress("u", 7)).get().extracting(ProgressState::status).isEqualTo("LEARNING");
        assertThat(store.outbox()).hasSize(1);
    }

    @Test
    void duplicateEventDoesNotDoubleWriteAndDifferentPayloadConflicts() {
        InMemoryLearningPersistence store = new InMemoryLearningPersistence();
        SessionApplicationService service = service(store, true, EntitlementLookup.PREMIUM);
        Learner learner = new Learner(true, "u", false);
        SessionView created = service.create(learner, UUID.randomUUID(), command("SRS"), List.of(word(7, 1)));
        UUID reveal = UUID.randomUUID();
        service.reveal(learner, created.sessionId(), reveal, created.occurrenceId(), 0);
        SessionView again = service.reveal(learner, created.sessionId(), reveal, created.occurrenceId(), 0);
        assertThat(again.revision()).isEqualTo(1);
        assertThatThrownBy(() -> service.reveal(learner, created.sessionId(), reveal, created.occurrenceId(), 9))
                .extracting(ex -> ((AppException) ex).getErrorCode())
                .isEqualTo(VocabularyErrorCode.IDEMPOTENCY_KEY_REUSED);
    }

    @Test
    void secondRevisionConflictsAndOtherUserIsHidden() {
        InMemoryLearningPersistence store = new InMemoryLearningPersistence();
        SessionApplicationService service = service(store, true, EntitlementLookup.PREMIUM);
        Learner learner = new Learner(true, "u", false);
        SessionView created = service.create(learner, UUID.randomUUID(), command("SRS"), List.of(word(7, 1)));
        service.reveal(learner, created.sessionId(), UUID.randomUUID(), created.occurrenceId(), 0);
        assertThatThrownBy(() -> service.reveal(learner, created.sessionId(), UUID.randomUUID(), created.occurrenceId(), 0))
                .extracting(ex -> ((AppException) ex).getErrorCode())
                .isEqualTo(VocabularyErrorCode.REVISION_CONFLICT);
        assertThatThrownBy(() -> service.get(new Learner(true, "other", false), created.sessionId()))
                .extracting(ex -> ((AppException) ex).getErrorCode())
                .isEqualTo(VocabularyErrorCode.RESOURCE_NOT_FOUND);
    }

    @Test
    void cramDoesNotMutateProgressAndInvalidModeIsRejected() {
        InMemoryLearningPersistence store = new InMemoryLearningPersistence();
        SessionApplicationService service = service(store, true, EntitlementLookup.NOT_PREMIUM);
        Learner learner = new Learner(true, "u", false);
        SessionView created = service.create(learner, UUID.randomUUID(), new CreateCommand("WORD_SET", 9L, "CRAM", "FLASHCARD", 20, 4), List.of(word(7, 1)));
        service.reveal(learner, created.sessionId(), UUID.randomUUID(), created.occurrenceId(), 0);
        service.rate(learner, created.sessionId(), UUID.randomUUID(), created.occurrenceId(), 1, 0, "EASY");
        assertThat(store.progress("u", 7)).isEmpty();
        assertThat(store.outbox()).isEmpty();
        assertThat(store.reviewLogs()).isEmpty();
        assertThatThrownBy(() -> service.create(learner, UUID.randomUUID(), new CreateCommand("WORD_SET", 9L, "SRS", "INVALID_MODE", 20, 1), List.of(word(7, 1))))
                .extracting(ex -> ((AppException) ex).getErrorCode())
                .isEqualTo(VocabularyErrorCode.MODE_NOT_AVAILABLE);
    }

    @Test
    void typingModeCanCheckAnswerAndRate() {
        InMemoryLearningPersistence store = new InMemoryLearningPersistence();
        SessionApplicationService service = service(store, true, EntitlementLookup.PREMIUM);
        Learner learner = new Learner(true, "u", false);
        EligibleWord word = new EligibleWord(7, "apple", "qua tao", "/ˈæp.əl/", 1, false, true, "I ate an apple.", null, "http://audio");
        SessionView created = service.create(learner, UUID.randomUUID(), new CreateCommand("WORD_SET", 9L, "SRS", "TYPING", 20, 1), List.of(word));
        assertThat(created.prompt()).isEqualTo("qua tao");
        assertThat(created.answer()).isNull();
        assertThat(created.itemMode()).isEqualTo("TYPING");

        // Incorrect check
        SessionView checkedWrong = service.check(learner, created.sessionId(), UUID.randomUUID(), created.occurrenceId(), 0, "banana");
        assertThat(checkedWrong.checkOutcome()).isEqualTo("INCORRECT");
        assertThat(checkedWrong.answer()).isEqualTo("apple");
        assertThat(checkedWrong.userAnswer()).isEqualTo("banana");

        // Rate AGAIN
        SessionView rated = service.rate(learner, created.sessionId(), UUID.randomUUID(), created.occurrenceId(), 1, 0, "AGAIN");
        assertThat(rated.againRequeued()).isTrue();
    }

    @Test
    void expiredSessionDoesNotRateAndWritesStayDisabled() {
        InMemoryLearningPersistence store = new InMemoryLearningPersistence();
        SessionApplicationService enabled = service(store, true, EntitlementLookup.PREMIUM);
        Learner learner = new Learner(true, "u", false);
        SessionView created = enabled.create(learner, UUID.randomUUID(), command("SRS"), List.of(word(7, 1)));
        SessionApplicationService later = service(store, true, EntitlementLookup.PREMIUM, Clock.fixed(NOW.plusSeconds(86_400 + 5), ZoneOffset.UTC));
        assertThatThrownBy(() -> later.reveal(learner, created.sessionId(), UUID.randomUUID(), created.occurrenceId(), 0))
                .extracting(ex -> ((AppException) ex).getErrorCode())
                .isEqualTo(VocabularyErrorCode.SESSION_EXPIRED);
        assertThat(store.progress("u", 7)).isEmpty();
        SessionApplicationService closed = service(store, false, EntitlementLookup.PREMIUM);
        assertThatThrownBy(() -> closed.create(learner, UUID.randomUUID(), command("SRS"), List.of(word(8, 1))))
                .extracting(ex -> ((AppException) ex).getErrorCode())
                .isEqualTo(VocabularyErrorCode.WRITES_DISABLED);
    }

    @Test
    void commitFailureRollsBackLocalAdapterAndDeactivatedCannotWrite() {
        InMemoryLearningPersistence store = new InMemoryLearningPersistence();
        store.setFailCommit(true);
        SessionApplicationService service = service(store, true, EntitlementLookup.PREMIUM);
        Learner learner = new Learner(true, "u", false);
        assertThatThrownBy(() -> service.create(learner, UUID.randomUUID(), command("SRS"), List.of(word(7, 1))))
                .isInstanceOf(IllegalStateException.class);
        assertThat(store.findSession(UUID.randomUUID())).isEmpty();
        assertThat(store.outbox()).isEmpty();
        store.setFailCommit(false);
        SessionApplicationService deactivated = service(store, true, EntitlementLookup.DEACTIVATED);
        assertThatThrownBy(() -> deactivated.create(learner, UUID.randomUUID(), command("SRS"), List.of(word(7, 1))))
                .extracting(ex -> ((AppException) ex).getErrorCode())
                .isEqualTo(VocabularyErrorCode.ACCOUNT_DEACTIVATED);
    }

    @Test
    void againStopsAfterThreeAppearancesAndCompleteIsImmutable() {
        InMemoryLearningPersistence store = new InMemoryLearningPersistence();
        SessionApplicationService service = service(store, true, EntitlementLookup.PREMIUM);
        Learner learner = new Learner(true, "u", false);
        SessionView view = service.create(learner, UUID.randomUUID(), command("SRS"), List.of(word(7, 1)));
        int progressRevision = 0;
        for (int appearance = 1; appearance <= 3; appearance++) {
            view = service.reveal(learner, view.sessionId(), UUID.randomUUID(), view.occurrenceId(), view.revision());
            SessionView rated = service.rate(learner, view.sessionId(), UUID.randomUUID(), view.occurrenceId(),
                    view.revision(), progressRevision, "AGAIN");
            progressRevision++;
            if (appearance < 3) {
                assertThat(rated.againRequeued()).isTrue();
                assertThat(rated.occurrenceId()).isNotEqualTo(view.occurrenceId());
                view = rated;
            } else {
                assertThat(rated.againRequeued()).isFalse();
                assertThat(rated.reinforcementCount()).isEqualTo(1);
                view = rated;
            }
        }
        UUID sessionId = view.sessionId();
        int revision = view.revision();
        SessionView completed = service.complete(learner, sessionId, UUID.randomUUID(), revision);
        SessionView repeated = service.complete(learner, sessionId, UUID.randomUUID(), 0);
        assertThat(repeated.status()).isEqualTo("COMPLETED");
        assertThat(repeated.revision()).isEqualTo(completed.revision());
        assertThatThrownBy(() -> service.abandon(learner, sessionId, UUID.randomUUID(), completed.revision()))
                .extracting(ex -> ((AppException) ex).getErrorCode())
                .isEqualTo(VocabularyErrorCode.INVALID_SESSION_STATE);
    }

    @Test
    void sameCreateKeyWithDifferentSeedConflictsAndCramIgnoresProgressRevision() {
        InMemoryLearningPersistence store = new InMemoryLearningPersistence();
        SessionApplicationService service = service(store, true, EntitlementLookup.PREMIUM);
        Learner learner = new Learner(true, "u", false);
        UUID key = UUID.randomUUID();
        service.create(learner, key, new CreateCommand("WORD_SET", 9L, "SRS", "FLASHCARD", 20, 1), List.of(word(7, 1)));
        assertThatThrownBy(() -> service.create(learner, key, new CreateCommand("WORD_SET", 9L, "SRS", "FLASHCARD", 20, 2), List.of(word(7, 1))))
                .extracting(ex -> ((AppException) ex).getErrorCode())
                .isEqualTo(VocabularyErrorCode.IDEMPOTENCY_KEY_REUSED);
        SessionView cram = service.create(learner, UUID.randomUUID(), new CreateCommand("WORD_SET", 9L, "CRAM", "FLASHCARD", 20, 3), List.of(word(7, 1)));
        service.reveal(learner, cram.sessionId(), UUID.randomUUID(), cram.occurrenceId(), 0);
        SessionView rated = service.rate(learner, cram.sessionId(), UUID.randomUUID(), cram.occurrenceId(), 1, 99, "GOOD");
        assertThat(rated.scheduleImpact()).isEqualTo("NONE");
        assertThat(store.reviewLogs()).isEmpty();
    }

    private SessionApplicationService service(InMemoryLearningPersistence store, boolean writes, EntitlementLookup lookup) {
        return service(store, writes, lookup, clock);
    }

    private SessionApplicationService service(InMemoryLearningPersistence store, boolean writes, EntitlementLookup lookup, Clock clock) {
        return new SessionApplicationService(
                new VocabularyWriteGate(writes),
                store,
                userId -> lookup,
                engine,
                clock,
                mapper,
                openAccess());
    }

    private static EligibleWordSource openAccess() {
        return new EligibleWordSource() {
            @Override
            public List<EligibleWord> load(String source, Long sourceId, boolean excludePremium, int limit) {
                return List.of();
            }

            @Override
            public List<EligibleWord> due(String userId, Instant cutoff, boolean excludePremium, int limit) {
                return List.of();
            }

            @Override
            public EligibleWordSource.WordAccess access(long vocabularyId) {
                return EligibleWordSource.WordAccess.open();
            }

            @Override
            public EligibleWordSource.ParentAccess parent(Long sourceId) {
                return EligibleWordSource.ParentAccess.missing();
            }
        };
    }

    private static CreateCommand command(String intent) {
        return new CreateCommand("WORD_SET", 9L, intent, "FLASHCARD", 20, 1);
    }

    private static EligibleWord word(long id, int order) {
        return new EligibleWord(id, "word-" + id, "meaning-" + id, null, order);
    }
}
