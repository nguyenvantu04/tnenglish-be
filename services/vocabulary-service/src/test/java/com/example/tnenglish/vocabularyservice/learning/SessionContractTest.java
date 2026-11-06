package com.example.tnenglish.vocabularyservice.learning;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import com.example.tnenglish.vocabularyservice.learning.application.EligibleWordSource;
import com.example.tnenglish.vocabularyservice.learning.application.SessionApplicationService;
import com.example.tnenglish.vocabularyservice.learning.application.SessionApplicationService.CreateCommand;
import com.example.tnenglish.vocabularyservice.learning.application.SessionApplicationService.SessionView;
import com.example.tnenglish.vocabularyservice.learning.application.VocabularyWriteGate;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.EligibleWord;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.ProgressState;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.RatingPreview;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicInteger;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class SessionContractTest {
    private static final Instant NOW = Instant.parse("2026-11-01T03:00:00Z");
    private final Clock clock = Clock.fixed(NOW, ZoneOffset.UTC);
    private final SessionEngine engine = new SessionEngine();
    private final ObjectMapper mapper = new ObjectMapper().findAndRegisterModules();

    @Test
    void oldCardPreviewUsesPinnedIntervalAndRefreshDoesNotShiftTime() {
        InMemoryLearningPersistence store = new InMemoryLearningPersistence();
        store.seedProgress("u", new ProgressState(7, 2.5, 20, 2, "REVIEWING", NOW.minusSeconds(60), 4, 2, 0, true));
        SessionApplicationService service = service(store, clock);
        Learner learner = new Learner(true, "u", false);
        EligibleWord word = new EligibleWord(7, "old-card", "nghia", "ipa", 1, false, true, "vi-du", "img", "aud");
        SessionView created = service.create(learner, UUID.randomUUID(), command("SRS"), List.of(word));
        assertThat(created.ratingPreviews()).isEmpty();
        SessionView revealed = service.reveal(learner, created.sessionId(), UUID.randomUUID(), created.occurrenceId(), 0);
        RatingPreview good = revealed.ratingPreviews().stream().filter(preview -> "GOOD".equals(preview.rating())).findFirst().orElseThrow();
        assertThat(good.intervalDays()).isEqualTo(50);
        assertThat(good.nextReviewAt()).isEqualTo(NOW.plus(50, ChronoUnit.DAYS));
        assertThat(revealed.example()).isEqualTo("vi-du");
        assertThat(revealed.imageUrl()).isEqualTo("img");
        assertThat(revealed.summary()).doesNotContain("old-card");

        SessionApplicationService later = service(store, Clock.fixed(NOW.plusSeconds(3_600), ZoneOffset.UTC));
        SessionView refreshed = later.get(learner, created.sessionId());
        RatingPreview again = refreshed.ratingPreviews().stream().filter(preview -> "GOOD".equals(preview.rating())).findFirst().orElseThrow();
        assertThat(again.nextReviewAt()).isEqualTo(good.nextReviewAt());
        assertThat(again.intervalDays()).isEqualTo(50);
        assertThat(refreshed.previewAsOf()).isEqualTo(NOW);
    }

    @Test
    void freshPreviewIsOneDayAndStaleProgressConflictsWithoutRebase() {
        InMemoryLearningPersistence store = new InMemoryLearningPersistence();
        SessionApplicationService service = service(store, clock);
        Learner learner = new Learner(true, "u", false);
        SessionView created = service.create(learner, UUID.randomUUID(), command("SRS"), List.of(new EligibleWord(8, "new", "m", null, 1)));
        SessionView revealed = service.reveal(learner, created.sessionId(), UUID.randomUUID(), created.occurrenceId(), 0);
        RatingPreview good = revealed.ratingPreviews().stream().filter(preview -> "GOOD".equals(preview.rating())).findFirst().orElseThrow();
        assertThat(good.intervalDays()).isEqualTo(1);

        store.seedProgress("u", new ProgressState(8, 1.3, 9, 4, "REVIEWING", NOW, 6, 4, 0, true));
        assertThatThrownBy(() -> service.rate(learner, created.sessionId(), UUID.randomUUID(), created.occurrenceId(), 1, 0, "GOOD"))
                .extracting(ex -> ((AppException) ex).getErrorCode())
                .isEqualTo(VocabularyErrorCode.REVISION_CONFLICT);
        assertThat(store.progress("u", 8).orElseThrow().revision()).isEqualTo(6);
        assertThat(store.progress("u", 8).orElseThrow().intervalDays()).isEqualTo(9);
    }

    @Test
    void cramHasNoSchedulePreviewAndRequeueDoesNotCountCompleted() {
        InMemoryLearningPersistence store = new InMemoryLearningPersistence();
        SessionApplicationService service = service(store, clock);
        Learner learner = new Learner(true, "u", false);
        SessionView cram = service.create(learner, UUID.randomUUID(), new CreateCommand("WORD_SET", 9L, "CRAM", "FLASHCARD", 20, 3),
                List.of(new EligibleWord(3, "c", "m", null, 1)));
        SessionView revealed = service.reveal(learner, cram.sessionId(), UUID.randomUUID(), cram.occurrenceId(), 0);
        assertThat(revealed.ratingPreviews()).isEmpty();
        assertThat(revealed.scheduleImpact()).isEqualTo("NONE");

        SessionView srs = service.create(learner, UUID.randomUUID(), command("SRS"), List.of(new EligibleWord(4, "a", "m", null, 1)));
        srs = service.reveal(learner, srs.sessionId(), UUID.randomUUID(), srs.occurrenceId(), 0);
        SessionView rated = service.rate(learner, srs.sessionId(), UUID.randomUUID(), srs.occurrenceId(), 1, 0, "AGAIN");
        assertThat(rated.againRequeued()).isTrue();
        assertThat(rated.uniqueCompleted()).isZero();
        assertThat(service.get(learner, srs.sessionId()).uniqueCompleted()).isZero();
        assertThat(service.get(learner, srs.sessionId()).reinforcementCount()).isZero();
    }

    @Test
    void expiredGetDropsPromptAndCreateReplayDoesNotReloadPool() {
        InMemoryLearningPersistence store = new InMemoryLearningPersistence();
        SessionApplicationService service = service(store, clock);
        Learner learner = new Learner(true, "u", false);
        SessionView created = service.create(learner, UUID.randomUUID(), command("SRS"),
                List.of(new EligibleWord(5, "secret-word", "m", null, 1)));
        SessionApplicationService later = service(store, Clock.fixed(NOW.plusSeconds(86_400 + 5), ZoneOffset.UTC));
        SessionView expired = later.get(learner, created.sessionId());
        assertThat(expired.status()).isEqualTo("EXPIRED");
        assertThat(expired.prompt()).isNull();
        assertThat(expired.answer()).isNull();
        assertThat(expired.summary()).doesNotContain("secret-word");

        AtomicInteger loads = new AtomicInteger();
        UUID key = UUID.randomUUID();
        service.create(learner, key, command("SRS"), lookup -> {
            loads.incrementAndGet();
            return List.of(new EligibleWord(6, "once", "m", null, 1));
        });
        SessionView replayed = service.create(learner, key, command("SRS"), lookup -> {
            loads.incrementAndGet();
            throw new AssertionError("replay must not requery");
        });
        assertThat(replayed.prompt()).isEqualTo("once");
        assertThat(loads.get()).isEqualTo(1);
    }

    private SessionApplicationService service(InMemoryLearningPersistence store, Clock clock) {
        return new SessionApplicationService(
                new VocabularyWriteGate(true),
                store,
                userId -> EntitlementLookup.PREMIUM,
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
}
