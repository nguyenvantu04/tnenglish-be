package com.example.tnenglish.vocabularyservice.learning.application;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import com.example.tnenglish.vocabularyservice.integration.auth.AuthEntitlementClient;
import com.example.tnenglish.vocabularyservice.learning.InMemoryLearningPersistence;
import com.example.tnenglish.vocabularyservice.learning.application.EligibleWordSource.ParentAccess;
import com.example.tnenglish.vocabularyservice.learning.application.EligibleWordSource.WordAccess;
import com.example.tnenglish.vocabularyservice.learning.application.LearningPersistence.CommitBatch;
import com.example.tnenglish.vocabularyservice.learning.application.LearningPersistence.DuplicateReceiptException;
import com.example.tnenglish.vocabularyservice.learning.application.LearningPersistence.StoredReceipt;
import com.example.tnenglish.vocabularyservice.learning.application.LearningPersistence.StoredSession;
import com.example.tnenglish.vocabularyservice.learning.application.LearningPersistence.WriteView;
import com.example.tnenglish.vocabularyservice.learning.application.SessionApplicationService.CreateCommand;
import com.example.tnenglish.vocabularyservice.learning.application.SessionApplicationService.SessionView;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.EligibleWord;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicInteger;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class LearningAccessLockTest {
    private static final Instant NOW = Instant.parse("2026-11-01T03:00:00Z");
    private static final String SECRET = "secret-word-plaintext";
    private final Clock clock = Clock.fixed(NOW, ZoneOffset.UTC);
    private final SessionEngine engine = new SessionEngine();
    private final ObjectMapper mapper = new ObjectMapper().findAndRegisterModules();

    @Test
    void liveAccessDeniesDowngradeUnpublishedDeletedAndDoesNotReturnPlaintext() {
        MutableAccess words = new MutableAccess();
        InMemoryLearningPersistence store = new InMemoryLearningPersistence();
        AtomicInteger lookups = new AtomicInteger();
        AuthEntitlementClient entitlements = userId -> {
            lookups.incrementAndGet();
            return EntitlementLookup.NOT_PREMIUM;
        };
        SessionApplicationService service = service(store, entitlements, words);
        Learner learner = new Learner(true, "u", false);
        EligibleWord free = new EligibleWord(7, SECRET, "secret-meaning", "secret-ipa", 1, false, true, "secret-example", null, null);
        SessionView created = service.create(learner, UUID.randomUUID(), command(), List.of(free));
        assertThat(created.prompt()).isEqualTo(SECRET);

        words.put(7, new WordAccess(true, true, true));
        assertThatThrownBy(() -> service.get(learner, created.sessionId()))
                .extracting(ex -> ((AppException) ex).getErrorCode())
                .isEqualTo(VocabularyErrorCode.PREMIUM_REQUIRED);
        assertThatThrownBy(() -> service.reveal(learner, created.sessionId(), UUID.randomUUID(), created.occurrenceId(), 0))
                .isInstanceOf(AppException.class)
                .extracting(ex -> ((AppException) ex).getErrorCode())
                .isEqualTo(VocabularyErrorCode.PREMIUM_REQUIRED);
        assertThat(messageOf(() -> service.get(learner, created.sessionId()))).doesNotContain(SECRET);

        words.put(8, new WordAccess(true, true, true));
        UUID deniedKey = UUID.randomUUID();
        EligibleWord looksFree = new EligibleWord(8, SECRET, "secret-meaning", null, 1, false, true, null, null, null);
        assertThatThrownBy(() -> service.create(learner, deniedKey, command(), List.of(looksFree)))
                .extracting(ex -> ((AppException) ex).getErrorCode())
                .isEqualTo(VocabularyErrorCode.PREMIUM_REQUIRED);
        assertThat(store.findReceipt("u", deniedKey)).isEmpty();
        assertThat(messageOf(() -> service.create(learner, deniedKey, command(), List.of(looksFree)))).doesNotContain(SECRET);

        words.put(7, new WordAccess(true, false, false));
        assertThatThrownBy(() -> service.get(learner, created.sessionId()))
                .extracting(ex -> ((AppException) ex).getErrorCode())
                .isEqualTo(VocabularyErrorCode.RESOURCE_NOT_FOUND);
        words.put(7, WordAccess.missing());
        assertThatThrownBy(() -> service.reveal(learner, created.sessionId(), UUID.randomUUID(), created.occurrenceId(), 0))
                .extracting(ex -> ((AppException) ex).getErrorCode())
                .isEqualTo(VocabularyErrorCode.RESOURCE_NOT_FOUND);
        assertThat(lookups.get()).isPositive();
    }

    @Test
    void receiptReplayAndNextItemUseLiveAccessWithoutTrustingSnapshot() {
        MutableAccess words = new MutableAccess();
        InMemoryLearningPersistence store = new InMemoryLearningPersistence();
        SessionApplicationService premium = service(store, userId -> EntitlementLookup.PREMIUM, words);
        Learner learner = new Learner(true, "u", false);
        EligibleWord first = new EligibleWord(1, SECRET, "meaning-1", null, 1);
        EligibleWord second = new EligibleWord(2, "next-secret", "meaning-2", null, 2);
        SessionView created = premium.create(learner, UUID.randomUUID(), command(), List.of(first, second));
        UUID revealEvent = UUID.randomUUID();
        SessionView revealed = premium.reveal(learner, created.sessionId(), revealEvent, created.occurrenceId(), 0);
        assertThat(revealed.answer()).isEqualTo("meaning-1");

        words.put(1, WordAccess.missing());
        SessionApplicationService stillPremium = service(store, userId -> EntitlementLookup.PREMIUM, words);
        assertThatThrownBy(() -> stillPremium.reveal(learner, created.sessionId(), revealEvent, created.occurrenceId(), 0))
                .extracting(ex -> ((AppException) ex).getErrorCode())
                .isEqualTo(VocabularyErrorCode.RESOURCE_NOT_FOUND);
        assertThat(messageOf(() -> stillPremium.reveal(learner, created.sessionId(), revealEvent, created.occurrenceId(), 0)))
                .doesNotContain("meaning-1");

        words.clear();
        SessionApplicationService free = service(store, userId -> EntitlementLookup.NOT_PREMIUM, words);
        words.put(2, new WordAccess(true, true, true));
        assertThatThrownBy(() -> free.rate(learner, created.sessionId(), UUID.randomUUID(), created.occurrenceId(), 1, 0, "GOOD"))
                .extracting(ex -> ((AppException) ex).getErrorCode())
                .isEqualTo(VocabularyErrorCode.PREMIUM_REQUIRED);
        assertThat(store.progress("u", 1)).isEmpty();
        assertThat(messageOf(() -> free.rate(learner, created.sessionId(), UUID.randomUUID(), created.occurrenceId(), 1, 0, "GOOD")))
                .doesNotContain("next-secret");
    }

    @Test
    void actionAndTerminalLockBeforeReceiptAndDoNotCallEntitlementUnderLock() {
        MutableAccess words = new MutableAccess();
        InMemoryLearningPersistence delegate = new InMemoryLearningPersistence();
        List<String> calls = new ArrayList<>();
        AtomicBoolean inWrite = new AtomicBoolean();
        AtomicInteger lookupsDuringWrite = new AtomicInteger();
        AuthEntitlementClient entitlements = userId -> {
            if (inWrite.get()) {
                lookupsDuringWrite.incrementAndGet();
            }
            return EntitlementLookup.PREMIUM;
        };
        LearningPersistence tracking = new LearningPersistence() {
            @Override
            public Optional<StoredSession> findSession(UUID id) {
                return delegate.findSession(id);
            }

            @Override
            public Optional<StoredReceipt> findReceipt(String userId, UUID clientEventId) {
                return delegate.findReceipt(userId, clientEventId);
            }

            @Override
            public List<com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.ProgressState> loadProgress(
                    String userId, List<Long> vocabularyIds) {
                return delegate.loadProgress(userId, vocabularyIds);
            }

            @Override
            public void commit(CommitBatch batch) {
                delegate.commit(batch);
            }

            @Override
            public <T> T write(Instant acceptedAt, java.util.function.Function<WriteView, T> work) {
                inWrite.set(true);
                try {
                    return delegate.write(acceptedAt, inner -> work.apply(new WriteView() {
                        @Override
                        public Map<Long, WordAccess> lockCreateCatalog(String source, Long sourceId, List<Long> vocabularyIds) {
                            calls.add("lockCreateCatalog");
                            return inner.lockCreateCatalog(source, sourceId, vocabularyIds);
                        }

                        @Override
                        public Optional<StoredSession> findSession(UUID id) {
                            return inner.findSession(id);
                        }

                        @Override
                        public Optional<StoredReceipt> findReceipt(String userId, UUID clientEventId) {
                            calls.add("findReceipt");
                            return inner.findReceipt(userId, clientEventId);
                        }

                        @Override
                        public List<com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.ProgressState> loadProgress(
                                String userId, List<Long> vocabularyIds) {
                            return inner.loadProgress(userId, vocabularyIds);
                        }

                        @Override
                        public StoredSession lockSession(UUID id) {
                            calls.add("lockSession");
                            return inner.lockSession(id);
                        }

                        @Override
                        public com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.ProgressState lockProgress(
                                String userId, long vocabularyId) {
                            return inner.lockProgress(userId, vocabularyId);
                        }

                        @Override
                        public void save(CommitBatch batch) {
                            inner.save(batch);
                        }
                    }));
                } finally {
                    inWrite.set(false);
                }
            }

            @Override
            public <T> T read(java.util.function.Function<ReadView, T> work) {
                return delegate.read(work);
            }
        };
        SessionApplicationService service = service(tracking, entitlements, words);
        Learner learner = new Learner(true, "u", false);
        SessionView created = service.create(learner, UUID.randomUUID(), command(), List.of(word(7)));
        calls.clear();
        service.reveal(learner, created.sessionId(), UUID.randomUUID(), created.occurrenceId(), 0);
        assertLockBeforeReceipt(calls);
        calls.clear();
        service.abandon(learner, created.sessionId(), UUID.randomUUID(), 1);
        assertLockBeforeReceipt(calls);
        assertThat(lookupsDuringWrite.get()).isZero();
    }

    @Test
    void duplicateCreateRaceRereadsWinnerAfterRollbackWithoutProtectedPlaintext() throws Exception {
        MutableAccess words = new MutableAccess();
        InMemoryLearningPersistence delegate = new InMemoryLearningPersistence();
        UUID key = UUID.randomUUID();
        UUID winnerSession = UUID.randomUUID();
        SessionView winnerView = new SessionView(
                winnerSession, "ACTIVE", 0, "SRS", "FLASHCARD", "WORD_SET",
                null, null, null, null, null, null, null, null, null, null,
                List.of(), 1, 0, 0, false, SessionEngine.AGAIN_POLICY, "SRS",
                NOW.plusSeconds(3_600), null, null, NOW,
                "FLASHCARD", null, null, null);
        CreateCommand command = command();
        StoredReceipt winner = new StoredReceipt(key, SessionApplicationService.hash(
                "CREATE", command.source(), String.valueOf(command.sourceId()), command.intent(), command.mode(),
                String.valueOf(command.limit()), String.valueOf(command.seed())), mapper.writeValueAsString(winnerView));
        LearningPersistence racing = new LearningPersistence() {
            @Override
            public Optional<StoredSession> findSession(UUID id) {
                return delegate.findSession(id);
            }

            @Override
            public Optional<StoredReceipt> findReceipt(String userId, UUID clientEventId) {
                return delegate.findReceipt(userId, clientEventId);
            }

            @Override
            public List<com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.ProgressState> loadProgress(
                    String userId, List<Long> vocabularyIds) {
                return delegate.loadProgress(userId, vocabularyIds);
            }

            @Override
            public void commit(CommitBatch batch) {
                delegate.commit(batch);
            }

            @Override
            public <T> T write(Instant acceptedAt, java.util.function.Function<WriteView, T> work) {
                try {
                    return delegate.write(acceptedAt, inner -> work.apply(new WriteView() {
                        @Override
                        public Map<Long, WordAccess> lockCreateCatalog(String source, Long sourceId, List<Long> vocabularyIds) {
                            return inner.lockCreateCatalog(source, sourceId, vocabularyIds);
                        }

                        @Override
                        public Optional<StoredSession> findSession(UUID id) {
                            return inner.findSession(id);
                        }

                        @Override
                        public Optional<StoredReceipt> findReceipt(String userId, UUID clientEventId) {
                            return Optional.empty();
                        }

                        @Override
                        public List<com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.ProgressState> loadProgress(
                                String userId, List<Long> vocabularyIds) {
                            return inner.loadProgress(userId, vocabularyIds);
                        }

                        @Override
                        public StoredSession lockSession(UUID id) {
                            return inner.lockSession(id);
                        }

                        @Override
                        public com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.ProgressState lockProgress(
                                String userId, long vocabularyId) {
                            return inner.lockProgress(userId, vocabularyId);
                        }

                        @Override
                        public void save(CommitBatch batch) {
                            throw new DuplicateReceiptException();
                        }
                    }));
                } catch (DuplicateReceiptException ex) {
                    delegate.seedReceipt("u", winner);
                    throw ex;
                }
            }

            @Override
            public <T> T read(java.util.function.Function<ReadView, T> work) {
                return delegate.read(work);
            }
        };
        SessionApplicationService service = service(racing, userId -> EntitlementLookup.NOT_PREMIUM, words);
        SessionView replayed = service.create(new Learner(true, "u", false), key, command, List.of(word(7)));
        assertThat(replayed.sessionId()).isEqualTo(winnerSession);
        assertThat(replayed.prompt()).isNull();
        assertThat(delegate.findSession(winnerSession)).isEmpty();
    }

    private static void assertLockBeforeReceipt(List<String> calls) {
        assertThat(calls.indexOf("lockSession")).isGreaterThanOrEqualTo(0);
        assertThat(calls.indexOf("findReceipt")).isGreaterThan(calls.indexOf("lockSession"));
    }

    private String messageOf(ThrowingCall call) {
        try {
            call.run();
            throw new AssertionError("expected exception");
        } catch (AppException ex) {
            return ex.getMessage() == null ? "" : ex.getMessage();
        }
    }

    private SessionApplicationService service(
            LearningPersistence store, AuthEntitlementClient entitlements, EligibleWordSource words) {
        return new SessionApplicationService(
                new VocabularyWriteGate(true), store, entitlements, engine, clock, mapper, words);
    }

    private static CreateCommand command() {
        return new CreateCommand("WORD_SET", 9L, "SRS", "FLASHCARD", 20, 1);
    }

    private static EligibleWord word(long id) {
        return new EligibleWord(id, "word-" + id, "meaning-" + id, null, (int) id);
    }

    @FunctionalInterface
    private interface ThrowingCall {
        void run();
    }

    private static final class MutableAccess implements EligibleWordSource {
        private final Map<Long, WordAccess> words = new HashMap<>();
        private WordAccess fallback = WordAccess.open();

        void put(long id, WordAccess access) {
            words.put(id, access);
        }

        void clear() {
            words.clear();
            fallback = WordAccess.open();
        }

        @Override
        public List<EligibleWord> load(String source, Long sourceId, boolean excludePremium, int limit) {
            return List.of();
        }

        @Override
        public List<EligibleWord> due(String userId, Instant cutoff, boolean excludePremium, int limit) {
            return List.of();
        }

        @Override
        public WordAccess access(long vocabularyId) {
            return words.getOrDefault(vocabularyId, fallback);
        }

        @Override
        public ParentAccess parent(Long sourceId) {
            return ParentAccess.missing();
        }
    }
}
