package com.example.tnenglish.vocabularyservice.learning.application;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import com.example.tnenglish.vocabularyservice.learning.InMemoryLearningPersistence;
import com.example.tnenglish.vocabularyservice.learning.application.EligibleWordSource.WordAccess;
import com.example.tnenglish.vocabularyservice.learning.application.SessionApplicationService.CreateCommand;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.EligibleWord;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/** Deterministic stale-selection interleaving, not a SQL Server concurrency certification. */
class LearningCreateCatalogRaceTest {
    @Test
    void queuedDeletedWordMustRejectTheWholeCreateBeforeSavingReceipt() {
        rejectsQueued(WordAccess.missing(), VocabularyErrorCode.RESOURCE_NOT_FOUND);
    }

    @Test
    void queuedUnpublishedWordMustRejectTheWholeCreateBeforeSavingReceipt() {
        rejectsQueued(new WordAccess(true, false, false), VocabularyErrorCode.RESOURCE_NOT_FOUND);
    }

    @Test
    void queuedPremiumUpgradeMustRejectFreeLearnersWholeCreateBeforeSavingReceipt() {
        rejectsQueued(new WordAccess(true, true, true), VocabularyErrorCode.PREMIUM_REQUIRED);
    }

    @Test
    void twoStillAccessibleSelectedWordsCreateOneAuthoritativeReceipt() {
        InMemoryLearningPersistence persistence = new InMemoryLearningPersistence();
        EligibleWordSource access = mock(EligibleWordSource.class);
        when(access.access(7)).thenReturn(WordAccess.open());
        when(access.access(8)).thenReturn(WordAccess.open());
        UUID key = UUID.randomUUID();
        var created = service(persistence, access).create(new Learner(true, "u", false), key, command(), selected());
        assertThat(created.uniqueTotal()).isEqualTo(2);
        assertThat(persistence.findSession(created.sessionId())).hasValueSatisfying(session ->
                assertThat(session.items()).extracting(SessionEngine.SessionItem::vocabularyId).containsExactly(7L, 8L));
        assertThat(persistence.findReceipt("u", key)).isPresent();
        assertThat(persistence.reviewLogs()).isEmpty();
        assertThat(persistence.outbox()).isEmpty();
    }

    @Test
    void unselectedMissingCandidateDoesNotInvalidateTheActualPlannedBatch() {
        InMemoryLearningPersistence persistence = new InMemoryLearningPersistence();
        EligibleWordSource access = mock(EligibleWordSource.class);
        when(access.access(7)).thenReturn(WordAccess.open());
        when(access.access(8)).thenReturn(WordAccess.missing());
        var created = service(persistence, access).create(new Learner(true, "u", false), UUID.randomUUID(),
                new CreateCommand("WORD_SET", 9L, "SRS", "FLASHCARD", 1, 1), selected());
        assertThat(created.uniqueTotal()).isEqualTo(1);
        assertThat(persistence.findSession(created.sessionId())).hasValueSatisfying(session ->
                assertThat(session.items()).extracting(SessionEngine.SessionItem::vocabularyId).containsExactly(7L));
        verify(access, never()).access(8);
    }

    @Test
    void dailyDueAlsoRejectsAnInaccessibleQueuedItemWithoutChangingExistingProgress() {
        InMemoryLearningPersistence persistence = new InMemoryLearningPersistence();
        var first = new SessionEngine.ProgressState(7, 2.5, 1, 1, "LEARNING",
                Instant.parse("2026-10-31T00:00:00Z"), 3, 2, 0, true);
        var second = new SessionEngine.ProgressState(8, 2.5, 1, 1, "LEARNING",
                Instant.parse("2026-10-31T01:00:00Z"), 4, 2, 1, true);
        persistence.seedProgress("u", first); persistence.seedProgress("u", second);
        EligibleWordSource access = mock(EligibleWordSource.class);
        when(access.access(7)).thenReturn(WordAccess.open());
        when(access.access(8)).thenReturn(WordAccess.missing());
        UUID key = UUID.randomUUID();
        assertThatThrownBy(() -> service(persistence, access).create(new Learner(true, "u", false), key,
                new CreateCommand("DAILY_DUE", null, "SRS", "REVERSE", 20, 1), selected()))
                .isInstanceOf(AppException.class)
                .extracting(ex -> ((AppException) ex).getErrorCode()).isEqualTo(VocabularyErrorCode.RESOURCE_NOT_FOUND);
        assertThat(persistence.findReceipt("u", key)).isEmpty();
        assertThat(persistence.progress("u", 7)).contains(first);
        assertThat(persistence.progress("u", 8)).contains(second);
        assertThat(persistence.reviewLogs()).isEmpty(); assertThat(persistence.outbox()).isEmpty();
    }

    @Test
    void cramChecksEveryPlannedWordRegardlessOfShuffleAndDoesNotSchedule() {
        InMemoryLearningPersistence persistence = new InMemoryLearningPersistence();
        EligibleWordSource access = mock(EligibleWordSource.class);
        when(access.access(7)).thenReturn(WordAccess.open());
        when(access.access(8)).thenReturn(new WordAccess(true, false, false));
        UUID key = UUID.randomUUID();
        assertThatThrownBy(() -> service(persistence, access).create(new Learner(true, "u", false), key,
                new CreateCommand("WORD_SET", 9L, "CRAM", "FLASHCARD", 20, 1), selected()))
                .isInstanceOf(AppException.class)
                .extracting(ex -> ((AppException) ex).getErrorCode()).isEqualTo(VocabularyErrorCode.RESOURCE_NOT_FOUND);
        assertThat(persistence.findReceipt("u", key)).isEmpty();
        assertThat(persistence.progress("u", 7)).isEmpty(); assertThat(persistence.progress("u", 8)).isEmpty();
        assertThat(persistence.reviewLogs()).isEmpty(); assertThat(persistence.outbox()).isEmpty();
    }

    @Test
    void adminRetainsPremiumAccessButNotUnpublishedAccess() {
        InMemoryLearningPersistence persistence = new InMemoryLearningPersistence();
        EligibleWordSource access = mock(EligibleWordSource.class);
        when(access.access(7)).thenReturn(WordAccess.open());
        when(access.access(8)).thenReturn(new WordAccess(true, true, true));
        Learner admin = new Learner(true, "u", true);
        var created = service(persistence, access).create(admin, UUID.randomUUID(), command(), selected());
        assertThat(created.uniqueTotal()).isEqualTo(2);
        when(access.access(8)).thenReturn(new WordAccess(true, false, true));
        UUID rejected = UUID.randomUUID();
        assertThatThrownBy(() -> service(persistence, access).create(admin, rejected, command(), selected()))
                .isInstanceOf(AppException.class)
                .extracting(ex -> ((AppException) ex).getErrorCode()).isEqualTo(VocabularyErrorCode.RESOURCE_NOT_FOUND);
        assertThat(persistence.findReceipt("u", rejected)).isEmpty();
        assertThat(persistence.findSession(created.sessionId())).isPresent();
    }

    private void rejectsQueued(WordAccess queued, VocabularyErrorCode expected) {
        InMemoryLearningPersistence persistence = new InMemoryLearningPersistence();
        EligibleWordSource access = mock(EligibleWordSource.class);
        // Both selection snapshots were public/free, but the second row changed before CREATE persists.
        when(access.access(7)).thenReturn(WordAccess.open());
        when(access.access(8)).thenReturn(queued);
        UUID key = UUID.randomUUID();
        assertThatThrownBy(() -> service(persistence, access).create(
                new Learner(true, "u", false), key, command(), selected()))
                .isInstanceOf(AppException.class)
                .extracting(ex -> ((AppException) ex).getErrorCode()).isEqualTo(expected);
        assertThat(persistence.findReceipt("u", key)).isEmpty();
        assertThat(persistence.progress("u", 7)).isEmpty();
        assertThat(persistence.progress("u", 8)).isEmpty();
        assertThat(persistence.reviewLogs()).isEmpty();
        assertThat(persistence.outbox()).isEmpty();
    }

    private SessionApplicationService service(InMemoryLearningPersistence persistence, EligibleWordSource access) {
        return new SessionApplicationService(new VocabularyWriteGate(true), persistence,
                userId -> EntitlementLookup.NOT_PREMIUM, new SessionEngine(),
                Clock.fixed(Instant.parse("2026-11-01T03:00:00Z"), ZoneOffset.UTC),
                new ObjectMapper().findAndRegisterModules(), access);
    }

    private CreateCommand command() {
        return new CreateCommand("WORD_SET", 9L, "SRS", "FLASHCARD", 20, 1);
    }

    private List<EligibleWord> selected() {
        return List.of(new EligibleWord(7, "first", "one", null, 1),
                new EligibleWord(8, "second", "two", null, 2));
    }
}
