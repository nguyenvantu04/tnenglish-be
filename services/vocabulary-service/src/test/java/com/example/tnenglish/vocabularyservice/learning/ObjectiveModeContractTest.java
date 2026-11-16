package com.example.tnenglish.vocabularyservice.learning;

import com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.learning.application.EligibleWordSource;
import com.example.tnenglish.vocabularyservice.learning.application.SessionApplicationService;
import com.example.tnenglish.vocabularyservice.learning.application.VocabularyWriteGate;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.EligibleWord;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

/** Internal engine/application contracts only. Does not enable objective modes at the HTTP boundary. */
class ObjectiveModeContractTest {
    private static final Instant NOW = Instant.parse("2026-11-01T03:00:00Z");
    private static final Clock CLOCK = Clock.fixed(NOW, ZoneOffset.UTC);

    @Test void mixedFlashcardDoesNotLeakUnblankedExampleThroughClozePromptAndReplayKeepsItem() {
        var store = new InMemoryLearningPersistence();
        var service = service(store);
        var learner = new Learner(true, "u", false);
        UUID event = UUID.randomUUID();
        var command = new SessionApplicationService.CreateCommand("WORD_SET", 9L, "SRS", "MIXED", 1, 0);
        // Seed zero resolves FLASHCARD; nonmatching example must not leak via the optional cloze field.
        var created = service.create(learner, event, command,
                List.of(word(1, "apple", "This example discloses the Vietnamese meaning fruit.", null)));
        assertThat(created.itemMode()).isEqualTo("FLASHCARD");
        assertThat(created.clozePrompt()).isNull();
        assertThat(created.example()).isNull();
        var replay = service.create(learner, event, command, List.of());
        assertThat(replay.occurrenceId()).isEqualTo(created.occurrenceId());
        assertThat(replay.itemMode()).isEqualTo(created.itemMode());
        assertThat(replay.revision()).isEqualTo(created.revision());
        assertThat(service.get(learner, created.sessionId()).clozePrompt()).isNull();
    }

    @Test void legacyReceiptCannotLeakClozeFieldFromNonClozeItem() throws Exception {
        var store = new InMemoryLearningPersistence();
        var service = service(store);
        var learner = new Learner(true, "u", false);
        UUID event = UUID.randomUUID();
        var command = new SessionApplicationService.CreateCommand("WORD_SET", 9L, "SRS", "MIXED", 1, 0);
        var created = service.create(learner, event, command, List.of(word(1, "apple", "An apple a day.", null)));
        var receipt = store.findReceipt("u", event).orElseThrow();
        var mapper = new ObjectMapper().findAndRegisterModules();
        var legacy = (com.fasterxml.jackson.databind.node.ObjectNode) mapper.readTree(receipt.receiptJson());
        legacy.put("clozePrompt", "Historical unblanked answer fruit");
        store.seedReceipt("u", new com.example.tnenglish.vocabularyservice.learning.application.LearningPersistence.StoredReceipt(
                event, receipt.payloadHash(), mapper.writeValueAsString(legacy)));
        var replay = service.create(learner, event, command, List.of());
        assertThat(replay.clozePrompt()).isNull();
        assertThat(replay.occurrenceId()).isEqualTo(created.occurrenceId());
        assertThat(replay.revision()).isEqualTo(created.revision());
        // Response sanitization must not rewrite the durable receipt or duplicate a mutation.
        assertThat(store.findReceipt("u", event).orElseThrow().receiptJson()).contains("Historical unblanked answer fruit");
        assertThat(store.outbox()).isEmpty();
        assertThat(store.reviewLogs()).isEmpty();
    }

    @Test void listeningEligibilityPrecedesEngineBatchLimit() {
        var planned = new SessionEngine().plan(new SessionEngine.PlanInput(UUID.randomUUID(), "u", "WORD_SET", 9L,
                "SRS", "LISTENING", 1, 1,
                List.of(word(1, "apple", null, " "), word(2, "pear", null, "https://example.com/pear.mp3")), Map.of()), CLOCK);
        assertThat(planned.items()).extracting(SessionEngine.SessionItem::vocabularyId).containsExactly(2L);
    }

    @Test void clozeNeverBlanksAnEmbeddedSubstringAndEligibilityPrecedesLimit() {
        assertThat(SessionEngine.makeClozePrompt("art", "We started early.")).isNull();
        var planned = new SessionEngine().plan(new SessionEngine.PlanInput(UUID.randomUUID(), "u", "WORD_SET", 9L,
                "SRS", "CLOZE", 1, 1,
                List.of(word(1, "art", "We started early.", null), word(2, "take off", "We TAKE OFF at noon.", null)), Map.of()), CLOCK);
        assertThat(planned.items()).extracting(SessionEngine.SessionItem::vocabularyId).containsExactly(2L);
        assertThat(planned.items().getFirst().clozePrompt()).isEqualTo("We ______ at noon.");
    }

    @Test void reverseQuestionRedactsMediaAndExampleUntilReveal() {
        var service = service(new InMemoryLearningPersistence());
        var learner = new Learner(true, "u", false);
        var created = service.create(learner, UUID.randomUUID(),
                new SessionApplicationService.CreateCommand("WORD_SET", 9L, "CRAM", "REVERSE", 1, 0),
                List.of(word(1, "apple", "An apple a day.", "https://example.com/apple.mp3")));
        assertThat(created.answer()).isNull();
        assertThat(created.ipa()).isNull();
        assertThat(created.audioUrl()).isNull();
        assertThat(created.imageUrl()).isNull();
        assertThat(created.example()).isNull();
        var revealed = service.reveal(learner, created.sessionId(), UUID.randomUUID(), created.occurrenceId(), 0);
        assertThat(revealed.answer()).isEqualTo("apple");
        assertThat(revealed.example()).isEqualTo("An apple a day.");
        assertThat(revealed.audioUrl()).isEqualTo("https://example.com/apple.mp3");
        assertThat(revealed.scheduleImpact()).isEqualTo("NONE");
    }

    @Test void objectiveChecksReplayWithoutSchedulingUntilExplicitRateAndCramNeverWritesProgress() {
        for (String mode : List.of("TYPING", "LISTENING", "CLOZE")) {
            for (String intent : List.of("SRS", "CRAM")) {
                var store = new InMemoryLearningPersistence();
                var service = service(store);
                var learner = new Learner(true, "u", false);
                var created = service.create(learner, UUID.randomUUID(),
                        new SessionApplicationService.CreateCommand("WORD_SET", 9L, intent, mode, 1, 0),
                        List.of(word(1, "apple", "An apple a day.", "https://example.test/a.mp3")));
                assertThat(created.answer()).isNull();
                UUID checkEvent = UUID.randomUUID();
                String answer = "  ＡＰＰＬＥ  ";
                var checked = service.check(learner, created.sessionId(), checkEvent, created.occurrenceId(), 0, answer);
                assertThat(checked.checkOutcome()).isEqualTo("CORRECT");
                assertThat(checked.answer()).isEqualTo("apple");
                assertThat(checked.userAnswer()).isEqualTo(answer);
                assertThat(checked.revision()).isEqualTo(1);
                assertThat(store.progress("u", 1)).isEmpty();
                assertThat(store.reviewLogs()).isEmpty();
                assertThat(store.outbox()).isEmpty();
                var replay = service.check(learner, created.sessionId(), checkEvent, created.occurrenceId(), 0, answer);
                assertThat(replay).isEqualTo(checked);
                assertThat(service.get(learner, created.sessionId()).checkOutcome()).isEqualTo("CORRECT");
                UUID rateEvent = UUID.randomUUID();
                var rated = service.rate(learner, created.sessionId(), rateEvent, created.occurrenceId(), 1, 0, "GOOD");
                assertThat(rated.revision()).isEqualTo(2);
                if ("CRAM".equals(intent)) {
                    assertThat(rated.scheduleImpact()).isEqualTo("NONE");
                    assertThat(store.progress("u", 1)).isEmpty();
                    assertThat(store.reviewLogs()).isEmpty();
                    assertThat(store.outbox()).isEmpty();
                } else {
                    assertThat(store.progress("u", 1)).isPresent();
                    assertThat(store.reviewLogs()).hasSize(1);
                    assertThat(store.outbox()).hasSize(1);
                }
                assertThat(service.rate(learner, created.sessionId(), rateEvent, created.occurrenceId(), 1, 0, "GOOD"))
                        .isEqualTo(rated);
                assertThat(store.reviewLogs()).hasSize("CRAM".equals(intent) ? 0 : 1);
                assertThat(store.outbox()).hasSize("CRAM".equals(intent) ? 0 : 1);
            }
        }
    }

    private static EligibleWord word(long id, String word, String example, String audio) {
        return new EligibleWord(id, word, "fruit", "/ipa/", (int) id, false, true, example,
                "https://example.com/image.png", audio);
    }

    private static SessionApplicationService service(InMemoryLearningPersistence persistence) {
        EligibleWordSource access = mock(EligibleWordSource.class);
        when(access.access(anyLong())).thenReturn(EligibleWordSource.WordAccess.open());
        return new SessionApplicationService(new VocabularyWriteGate(true), persistence, user -> EntitlementLookup.PREMIUM,
                new SessionEngine(), CLOCK, new ObjectMapper().findAndRegisterModules(), access);
    }
}
