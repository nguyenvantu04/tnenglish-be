package com.example.tnenglish.vocabularyservice.learning;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import com.example.tnenglish.vocabularyservice.learning.application.EligibleWordSource;
import com.example.tnenglish.vocabularyservice.learning.application.SessionApplicationService;
import com.example.tnenglish.vocabularyservice.learning.application.VocabularyWriteGate;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.EligibleWord;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicReference;
import java.util.function.Function;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.doAnswer;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.spy;
import static org.mockito.Mockito.when;

/** Characterization only: simulated lock delay is not SQL Server concurrency evidence. */
class SessionRateClockCharacterizationTest {
    private static final Instant NOW = Instant.parse("2026-11-01T03:00:00Z");
    private final AtomicReference<Instant> now = new AtomicReference<>(NOW);
    private final Clock clock = mutableClock(ZoneOffset.UTC);
    private final DelayedProgressLock store = new DelayedProgressLock();
    private final Learner learner = new Learner(true, "user-a", false);

    @Test
    void rateCurrentlyAnchorsScheduleAfterProgressLockButReceiptAsOfBeforeIt() {
        SessionApplicationService service = service();
        var revealed = revealed(service);
        Instant afterLock = NOW.plusSeconds(90);
        store.advanceOnLock = afterLock;
        UUID eventId = UUID.randomUUID();
        var rated = service.rate(learner, revealed.sessionId(), eventId,
                revealed.occurrenceId(), revealed.revision(), revealed.expectedProgressRevision(), "GOOD");

        assertThat(store.lastBatch.acceptedAt()).isEqualTo(NOW);
        assertThat(rated.asOf()).isEqualTo(NOW);
        assertThat(store.progress(learner.userId(), 7).orElseThrow().nextReviewAt())
                .isEqualTo(afterLock.plusSeconds(86_400));
        assertThat(store.lastBatch.review().after().nextReviewAt())
                .isEqualTo(afterLock.plusSeconds(86_400));
        assertThat(store.outbox()).hasSize(1);
        assertThat(store.reviewLogs()).hasSize(1);

        // Replaying the same event later must not recompute its schedule or append effects.
        now.set(afterLock.plusSeconds(30));
        var replay = service.rate(learner, revealed.sessionId(), eventId,
                revealed.occurrenceId(), revealed.revision(), revealed.expectedProgressRevision(), "GOOD");
        assertThat(replay).isEqualTo(rated);
        assertThat(store.progress(learner.userId(), 7).orElseThrow().nextReviewAt())
                .isEqualTo(afterLock.plusSeconds(86_400));
        assertThat(store.outbox()).hasSize(1);
        assertThat(store.reviewLogs()).hasSize(1);
    }

    @Test
    void rateCurrentlyRejectsExpiryReachedWhileWaitingForProgressLockWithoutCommitting() {
        SessionApplicationService service = service();
        var revealed = revealed(service);
        Instant acceptedAt = revealed.expiresAt().minusSeconds(1);
        now.set(acceptedAt);
        store.advanceOnLock = revealed.expiresAt();
        UUID eventId = UUID.randomUUID();

        assertThatThrownBy(() -> service.rate(learner, revealed.sessionId(), eventId,
                revealed.occurrenceId(), revealed.revision(), revealed.expectedProgressRevision(), "GOOD"))
                .isInstanceOf(AppException.class)
                .extracting(error -> ((AppException) error).getErrorCode())
                .isEqualTo(VocabularyErrorCode.SESSION_EXPIRED);
        assertThat(store.findReceipt(learner.userId(), eventId)).isEmpty();
        assertThat(store.progress(learner.userId(), 7)).isEmpty();
        assertThat(store.outbox()).isEmpty();
        assertThat(store.reviewLogs()).isEmpty();
        assertThat(store.findSession(revealed.sessionId()).orElseThrow().session().revision())
                .isEqualTo(revealed.revision());
    }

    private SessionApplicationService.SessionView revealed(SessionApplicationService service) {
        var created = service.create(learner, UUID.randomUUID(),
                new SessionApplicationService.CreateCommand("WORD_SET", 9L, "SRS", "FLASHCARD", 10, 1),
                List.of(new EligibleWord(7, "apple", "meaning", null, 1)));
        return service.reveal(learner, created.sessionId(), UUID.randomUUID(), created.occurrenceId(), 0);
    }

    private Clock mutableClock(ZoneId zone) {
        return new Clock() {
            @Override
            public ZoneId getZone() {
                return zone;
            }

            @Override
            public Clock withZone(ZoneId requestedZone) {
                return mutableClock(java.util.Objects.requireNonNull(requestedZone));
            }

            @Override
            public Instant instant() {
                return now.get();
            }
        };
    }

    private SessionApplicationService service() {
        EligibleWordSource access = mock(EligibleWordSource.class);
        when(access.access(anyLong())).thenReturn(EligibleWordSource.WordAccess.open());
        return new SessionApplicationService(new VocabularyWriteGate(true), store,
                userId -> EntitlementLookup.PREMIUM, new SessionEngine(), clock,
                new ObjectMapper().findAndRegisterModules(), access);
    }

    private class DelayedProgressLock extends InMemoryLearningPersistence {
        private Instant advanceOnLock;
        private CommitBatch lastBatch;

        @Override
        public <T> T write(Instant acceptedAt, Function<WriteView, T> work) {
            return super.write(acceptedAt, inner -> {
                WriteView delayed = spy(inner);
                doAnswer(invocation -> {
                    if (advanceOnLock != null) {
                        now.set(advanceOnLock);
                        advanceOnLock = null;
                    }
                    return invocation.callRealMethod();
                }).when(delayed).lockProgress(anyString(), anyLong());
                return work.apply(delayed);
            });
        }

        @Override
        public void commit(CommitBatch batch) {
            super.commit(batch);
            lastBatch = batch;
        }
    }
}
