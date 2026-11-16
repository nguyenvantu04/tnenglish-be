package com.example.tnenglish.vocabularyservice.learning.application;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import com.example.tnenglish.vocabularyservice.integration.auth.AuthEntitlementClient;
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
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.function.Function;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

/** Service call protocol only, not database lock lifetime/isolation evidence. */
class LearningCreateCatalogCoordinationTest {
    @Test
    void locksOnlyPlannedIdsBeforeSavingAndResolvesEntitlementOutsideTransaction() {
        Fixture f = new Fixture();
        when(f.tx.lockCreateCatalog("WORD_SET", 9L, List.of(7L)))
                .thenReturn(Map.of(7L, WordAccess.open()));
        var created = f.service.create(f.learner, UUID.randomUUID(), f.command(1), f.rows);
        assertThat(created.uniqueTotal()).isEqualTo(1);
        var order = inOrder(f.entitlements, f.persistence, f.tx);
        order.verify(f.entitlements).lookup("u");
        order.verify(f.persistence).read(any());
        order.verify(f.persistence).write(any(), any());
        order.verify(f.tx).lockCreateCatalog("WORD_SET", 9L, List.of(7L));
        order.verify(f.tx).save(any());
        verify(f.tx, times(1)).lockCreateCatalog(anyString(), any(), anyList());
    }

    @Test
    void lockedFlagsOverrideEarlierAccessAndRejectWholeCreateWithoutSave() {
        for (WordAccess denied : List.of(WordAccess.missing(), new WordAccess(true, false, false),
                new WordAccess(true, true, true))) {
            Fixture f = new Fixture();
            when(f.tx.lockCreateCatalog("WORD_SET", 9L, List.of(7L, 8L)))
                    .thenReturn(Map.of(7L, WordAccess.open(), 8L, denied));
            assertThatThrownBy(() -> f.service.create(f.learner, UUID.randomUUID(), f.command(20), f.rows))
                    .isInstanceOf(AppException.class)
                    .extracting(ex -> ((AppException) ex).getErrorCode())
                    .isEqualTo(denied.published() ? VocabularyErrorCode.PREMIUM_REQUIRED : VocabularyErrorCode.RESOURCE_NOT_FOUND);
            verify(f.tx, never()).save(any());
        }
    }

    @Test
    void missingLockedEntryAndMembershipConflictFailClosedWithoutSave() {
        Fixture missing = new Fixture();
        when(missing.tx.lockCreateCatalog(anyString(), any(), anyList())).thenReturn(Map.of(7L, WordAccess.open()));
        assertThatThrownBy(() -> missing.service.create(missing.learner, UUID.randomUUID(), missing.command(20), missing.rows))
                .isInstanceOf(AppException.class);
        verify(missing.tx, never()).save(any());
        Fixture moved = new Fixture();
        when(moved.tx.lockCreateCatalog(anyString(), any(), anyList()))
                .thenThrow(new AppException(VocabularyErrorCode.REVISION_CONFLICT));
        assertThatThrownBy(() -> moved.service.create(moved.learner, UUID.randomUUID(), moved.command(20), moved.rows))
                .isInstanceOf(AppException.class)
                .extracting(ex -> ((AppException) ex).getErrorCode()).isEqualTo(VocabularyErrorCode.REVISION_CONFLICT);
        verify(moved.tx, never()).save(any());
    }

    @Test
    void exactCreateReceiptReplayDoesNotReselectOrLockCatalogAgain() throws Exception {
        Fixture f = new Fixture();
        when(f.tx.lockCreateCatalog(anyString(), any(), anyList()))
                .thenReturn(Map.of(7L, WordAccess.open(), 8L, WordAccess.open()));
        UUID key = UUID.randomUUID();
        var command = f.command(20);
        var created = f.service.create(f.learner, key, command, f.rows);
        var receipt = new LearningPersistence.StoredReceipt(key, SessionApplicationService.hash("CREATE",
                command.source(), String.valueOf(command.sourceId()), command.intent(), command.mode(),
                String.valueOf(command.limit()), String.valueOf(command.seed())), f.mapper.writeValueAsString(created));
        when(f.read.findReceipt("u", key)).thenReturn(Optional.of(receipt));
        clearInvocations(f.tx, f.persistence);
        var replay = f.service.create(f.learner, key, command, lookup -> {
            throw new AssertionError("receipt replay must not select a new batch");
        });
        assertThat(replay).isEqualTo(created);
        verify(f.tx, never()).lockCreateCatalog(anyString(), any(), anyList());
        verify(f.persistence, never()).write(any(), any());
    }

    private static class Fixture {
        final LearningPersistence persistence = mock(LearningPersistence.class);
        final LearningPersistence.ReadView read = mock(LearningPersistence.ReadView.class);
        final LearningPersistence.WriteView tx = mock(LearningPersistence.WriteView.class);
        final EligibleWordSource access = mock(EligibleWordSource.class);
        final AuthEntitlementClient entitlements = mock(AuthEntitlementClient.class);
        final ObjectMapper mapper = new ObjectMapper().findAndRegisterModules();
        final Learner learner = new Learner(true, "u", false);
        final List<EligibleWord> rows = List.of(new EligibleWord(7, "first", "one", null, 1),
                new EligibleWord(8, "second", "two", null, 2));
        final SessionApplicationService service;

        @SuppressWarnings("unchecked")
        Fixture() {
            when(entitlements.lookup("u")).thenReturn(EntitlementLookup.NOT_PREMIUM);
            when(access.access(anyLong())).thenReturn(WordAccess.open());
            when(read.findReceipt(anyString(), any())).thenReturn(Optional.empty());
            when(tx.findReceipt(anyString(), any())).thenReturn(Optional.empty());
            when(tx.loadProgress(anyString(), anyList())).thenReturn(List.of());
            when(persistence.read(any())).thenAnswer(invocation ->
                    ((Function<LearningPersistence.ReadView, Object>) invocation.getArgument(0)).apply(read));
            when(persistence.write(any(), any())).thenAnswer(invocation ->
                    ((Function<LearningPersistence.WriteView, Object>) invocation.getArgument(1)).apply(tx));
            service = new SessionApplicationService(new VocabularyWriteGate(true), persistence, entitlements,
                    new SessionEngine(), Clock.fixed(Instant.parse("2026-11-01T03:00:00Z"), ZoneOffset.UTC), mapper, access);
        }

        CreateCommand command(int limit) { return new CreateCommand("WORD_SET", 9L, "SRS", "FLASHCARD", limit, 1); }
    }
}
