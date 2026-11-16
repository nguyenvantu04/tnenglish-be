package com.example.tnenglish.vocabularyservice.learning.infrastructure.jpa;

import com.example.tnenglish.vocabularyservice.learning.application.EligibleWordSource.Selection;
import com.example.tnenglish.vocabularyservice.learning.application.LearningPersistence.CommitBatch;
import com.example.tnenglish.vocabularyservice.learning.application.LearningPersistence.StoredSession;
import com.example.tnenglish.vocabularyservice.learning.application.LearningPersistence.DuplicateReceiptException;
import com.example.tnenglish.vocabularyservice.learning.application.LearningPersistence.StoredReceipt;
import com.example.tnenglish.vocabularyservice.learning.application.LearningPersistence.UniqueProgressException;
import com.example.tnenglish.vocabularyservice.learning.domain.EligibilityOrder;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.ProgressState;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.SessionItem;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.SessionState;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.persistence.EntityManager;
import jakarta.persistence.EntityManagerFactory;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.springframework.context.annotation.AnnotationConfigApplicationContext;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.datasource.embedded.EmbeddedDatabaseBuilder;
import org.springframework.jdbc.datasource.embedded.EmbeddedDatabaseType;
import org.springframework.orm.jpa.JpaTransactionManager;
import org.springframework.orm.jpa.LocalContainerEntityManagerFactoryBean;
import org.springframework.orm.jpa.support.PersistenceAnnotationBeanPostProcessor;
import org.springframework.orm.jpa.vendor.HibernateJpaVendorAdapter;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.EnableTransactionManagement;

import javax.sql.DataSource;
import java.time.Clock;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/**
 * Hợp đồng adapter production trên H2. Không chứng minh dialect hay khoá đồng thời của SQL Server.
 */
class JpaLearningPersistenceContractTest {
    private static final Instant NOW = Instant.parse("2026-11-01T03:00:00Z");
    private static AnnotationConfigApplicationContext context;
    private static JpaLearningPersistence persistence;
    private static JpaEligibleWordSource words;
    private static EntityManagerFactory emf;

    @BeforeAll
    static void start() {
        context = new AnnotationConfigApplicationContext(SmokeJpa.class);
        persistence = context.getBean(JpaLearningPersistence.class);
        words = context.getBean(JpaEligibleWordSource.class);
        emf = context.getBean(EntityManagerFactory.class);
    }

    @AfterAll
    static void stop() {
        if (context != null) {
            context.close();
        }
    }

    @Test
    void heldLockUpdateDoesNotLoseRevisionToAutoFlush() {
        UUID sessionId = UUID.randomUUID();
        SessionItem stable = item(sessionId, 71L, 0);
        persistence.commit(batch(sessionId, UUID.randomUUID(), 0, "ACTIVE", List.of(stable), progress(71L, 0)));
        persistence.commit(batch(sessionId, UUID.randomUUID(), 1, "ACTIVE", List.of(stable), progress(71L, 1)));
        assertThat(revision(71L)).isEqualTo(1);
    }

    @Test
    void staleRevisionConflictsWithoutRewritingRow() {
        UUID sessionId = UUID.randomUUID();
        SessionItem stable = item(sessionId, 72L, 0);
        persistence.commit(batch(sessionId, UUID.randomUUID(), 0, "ACTIVE", List.of(stable), progress(72L, 1)));
        assertThatThrownBy(() -> persistence.commit(batch(
                sessionId, UUID.randomUUID(), 1, "ACTIVE", List.of(stable), progress(72L, 1))))
                .isInstanceOf(UniqueProgressException.class);
        assertThat(revision(72L)).isEqualTo(1);
    }

    @Test
    void duplicateReceiptRollsBackAndOtherConstraintIsNotReceiptDuplicate() {
        UUID sessionId = UUID.randomUUID();
        UUID eventId = UUID.randomUUID();
        SessionItem stable = item(sessionId, 73L, 0);
        persistence.commit(batch(sessionId, eventId, 0, "ACTIVE", List.of(stable), null));
        assertThatThrownBy(() -> persistence.commit(batch(
                sessionId, eventId, 4, "ABANDONED", List.of(stable), null)))
                .isInstanceOf(DuplicateReceiptException.class);
        assertThat(status(sessionId)).isEqualTo("ACTIVE");

        UUID other = UUID.randomUUID();
        assertThatThrownBy(() -> persistence.commit(batch(
                other, UUID.randomUUID(), 0, "ACTIVE",
                List.of(item(other, 74L, 0), item(other, 74L, 0)), null)))
                .isNotInstanceOf(DuplicateReceiptException.class)
                .satisfies(ex -> assertThat(String.valueOf(ex).toLowerCase(java.util.Locale.ROOT))
                        .contains("uk_vsi_session_position"));
    }

    @Test
    void mediaSummaryAndPinRoundTripThroughProductionAdapter() {
        UUID sessionId = UUID.randomUUID();
        UUID occurrence = UUID.randomUUID();
        SessionItem item = new SessionItem(
                occurrence, sessionId, 80L, 0, "REVEALED", 1, 4,
                "word", "meaning", "ipa", "example-text", "http://img", "http://aud", true, true,
                2.5, 20, 2, "REVIEWING", NOW, NOW, "TYPING", "example ______", "CORRECT", "word");
        SessionState session = new SessionState(
                sessionId, "roundtrip", "WORD_SET", 9L, "SRS", "FLASHCARD", "ACTIVE", 1, 1L,
                NOW.plusSeconds(3_600), "0/1;reinforcement=2", 2);
        persistence.commit(new CommitBatch(session, List.of(item), null, null, false,
                new StoredReceipt(UUID.randomUUID(), "hash", "{}"), NOW));
        StoredSession stored = persistence.read(view -> view.findSession(sessionId).orElseThrow());
        SessionItem loaded = stored.items().get(0);
        assertThat(loaded.example()).isEqualTo("example-text");
        assertThat(loaded.imageUrl()).isEqualTo("http://img");
        assertThat(loaded.audioUrl()).isEqualTo("http://aud");
        assertThat(loaded.premium()).isTrue();
        assertThat(loaded.published()).isTrue();
        assertThat(loaded.pinnedInterval()).isEqualTo(20);
        assertThat(loaded.pinnedRepetitions()).isEqualTo(2);
        assertThat(loaded.previewAsOf()).isEqualTo(NOW);
        assertThat(loaded.itemMode()).isEqualTo("TYPING");
        assertThat(loaded.clozePrompt()).isEqualTo("example ______");
        assertThat(loaded.checkOutcome()).isEqualTo("CORRECT");
        assertThat(loaded.userAnswer()).isEqualTo("word");
        assertThat(stored.session().summary()).isEqualTo("0/1;reinforcement=2");
        assertThat(stored.session().summary()).doesNotContain("word");
        assertThat(stored.session().reinforcementCount()).isEqualTo(2);
    }

    @Test
    void eligibilityOrdersBeforeLimitOnH2NotSqlServer() {
        String user = "e" + UUID.randomUUID().toString().substring(0, 8);
        long freeSet = insertSet("FREE", true);
        long premiumSet = insertSet("PREMIUM", true);
        long laterNew = 0;
        for (int i = 0; i < 20; i++) {
            long id = insertWord(freeSet, "due-hide-" + i);
            insertProgress(user, id, "REVIEWING", NOW.plusSeconds(86_400));
        }
        laterNew = insertWord(freeSet, "later-new");
        long overdueHigh = insertWord(freeSet, "overdue-high");
        long lessOverdue = insertWord(freeSet, "less-overdue");
        insertProgress(user, overdueHigh, "MASTERED", NOW.minusSeconds(5_000));
        insertProgress(user, lessOverdue, "REVIEWING", NOW.minusSeconds(50));
        long tieLow = insertWord(freeSet, "tie-low");
        long tieHigh = insertWord(freeSet, "tie-high");
        insertProgress(user, tieHigh, "REVIEWING", NOW.minusSeconds(100));
        insertProgress(user, tieLow, "REVIEWING", NOW.minusSeconds(100));
        long premiumWord = insertWord(premiumSet, "premium-word");
        insertProgress(user, premiumWord, "REVIEWING", NOW.minusSeconds(9_000));

        List<Long> selected = words.select(new Selection(user, "WORD_SET", freeSet, "SRS", true, NOW, 20, 1))
                .stream().map(word -> word.id()).toList();
        assertThat(selected).contains(laterNew);
        assertThat(selected).doesNotContain(premiumWord);
        assertThat(selected.get(0)).isEqualTo(overdueHigh);
        assertThat(selected.indexOf(tieLow)).isLessThan(selected.indexOf(tieHigh));
        var planned = new SessionEngine().plan(new SessionEngine.PlanInput(
                UUID.randomUUID(), user, "WORD_SET", freeSet, "SRS", "FLASHCARD", 20, 1,
                words.select(new Selection(user, "WORD_SET", freeSet, "SRS", true, NOW, 20, 1)),
                java.util.Map.of()), Clock.fixed(NOW, java.time.ZoneOffset.UTC));
        assertThat(planned.items()).extracting(item -> item.vocabularyId()).contains(laterNew);

        List<Long> daily = words.select(new Selection(user, "DAILY_DUE", null, "SRS", true, NOW, 20, 1))
                .stream().map(word -> word.id()).toList();
        assertThat(daily).startsWith(overdueHigh);
        assertThat(daily).doesNotContain(premiumWord);
        assertThat(daily).doesNotContain(laterNew);

        List<Long> cramIds = new java.util.ArrayList<>();
        long cramSet = insertSet("FREE", true);
        for (int i = 0; i < 60; i++) {
            cramIds.add(insertWord(cramSet, "cram-" + i));
        }
        long seed = 1;
        List<Long> firstTwenty = cramIds.stream().sorted().limit(20).toList();
        List<Long> chosen = EligibilityOrder.cram(cramIds, seed, 20);
        for (long candidate = 1; candidate < 40 && chosen.equals(firstTwenty); candidate++) {
            seed = candidate;
            chosen = EligibilityOrder.cram(cramIds, seed, 20);
        }
        assertThat(chosen).isNotEqualTo(firstTwenty);
        assertThat(words.select(new Selection(user, "WORD_SET", cramSet, "CRAM", false, NOW, 20, seed))
                .stream().map(word -> word.id()).toList()).containsExactlyInAnyOrderElementsOf(chosen);
    }

    @Test
    void listeningEligibilityMustPrecedeJpaLimitNotOnlyEngineLimit() {
        long set = insertSet("FREE", true);
        insertWord(set, "silent");
        long audible = insertWord(set, "audible");
        write(em -> {
            em.createNativeQuery("update vocabularies set audio_url='https://example.test/audio.mp3' where id=?1")
                    .setParameter(1, audible).executeUpdate();
            return 0L;
        });
        var selected = words.select(new Selection("listen-user", "WORD_SET", set, "SRS", true, NOW, 1, 1, "LISTENING"));
        var planned = new SessionEngine().plan(new SessionEngine.PlanInput(
                UUID.randomUUID(), "listen-user", "WORD_SET", set, "SRS", "LISTENING", 1, 1,
                selected, Map.of()), Clock.fixed(NOW, java.time.ZoneOffset.UTC));
        assertThat(planned.items()).extracting(SessionItem::vocabularyId).containsExactly(audible);
    }

    @Test
    void clozeEligibilityMustPrecedeJpaLimitNotOnlyEngineLimit() {
        long set = insertSet("FREE", true);
        long invalid = insertWord(set, "art");
        long valid = insertWord(set, "take off");
        write(em -> {
            em.createNativeQuery("update vocabularies set example_sentence='We started early.' where id=?1")
                    .setParameter(1, invalid).executeUpdate();
            em.createNativeQuery("update vocabularies set example_sentence='We TAKE OFF at noon.' where id=?1")
                    .setParameter(1, valid).executeUpdate();
            return 0L;
        });
        var selected = words.select(new Selection("cloze-user", "WORD_SET", set, "SRS", true, NOW, 1, 1, "CLOZE"));
        var planned = new SessionEngine().plan(new SessionEngine.PlanInput(
                UUID.randomUUID(), "cloze-user", "WORD_SET", set, "SRS", "CLOZE", 1, 1,
                selected, Map.of()), Clock.fixed(NOW, java.time.ZoneOffset.UTC));
        assertThat(planned.items()).extracting(SessionItem::vocabularyId).containsExactly(valid);
        assertThat(planned.items().get(0).clozePrompt()).isEqualTo("We ______ at noon.");
    }

    @Test
    void objectiveEligibilityScansPastCandidatePageAndPreservesDueAndAccessFilters() {
        String user = "objective-" + UUID.randomUUID().toString().substring(0, 8);
        long set = insertSet("FREE", true);
        long invalid = 0;
        for (int i = 0; i < 101; i++) invalid = insertWord(set, "silent-" + i);
        long valid = insertWord(set, "take off");
        long premiumSet = insertSet("PREMIUM", true);
        long premium = insertWord(premiumSet, "take off");
        long hiddenSet = insertSet("FREE", false);
        long hidden = insertWord(hiddenSet, "take off");
        write(em -> {
            for (long id : List.of(valid, premium, hidden)) {
                em.createNativeQuery("update vocabularies set audio_url='https://example.test/a.mp3', "
                                + "example_sentence='We TAKE OFF at noon.' where id=?1")
                        .setParameter(1, id).executeUpdate();
            }
            return 0L;
        });
        for (String mode : List.of("LISTENING", "CLOZE")) {
            for (String intent : List.of("SRS", "CRAM")) {
                assertThat(words.select(new Selection(user, "WORD_SET", set, intent, true, NOW, 1, 7, mode)))
                        .extracting(SessionEngine.EligibleWord::id).containsExactly(valid);
            }
        }
        insertProgress(user, invalid, "REVIEWING", NOW.minusSeconds(300));
        insertProgress(user, valid, "MASTERED", NOW.minusSeconds(200));
        insertProgress(user, premium, "REVIEWING", NOW.minusSeconds(500));
        insertProgress(user, hidden, "REVIEWING", NOW.minusSeconds(600));
        for (String mode : List.of("LISTENING", "CLOZE")) {
            assertThat(words.select(new Selection(user, "DAILY_DUE", null, "SRS", true, NOW, 1, 7, mode)))
                    .extracting(SessionEngine.EligibleWord::id).containsExactly(valid);
            assertThat(words.select(new Selection(user, "WORD_SET", set, "SRS", true, NOW, 1, 7, mode)))
                    .extracting(SessionEngine.EligibleWord::id).containsExactly(valid);
        }
    }

    @Test
    void createCatalogLockReturnsLiveFlagsForDailyDueAcrossParentsAndRejectsWrongSet() {
        long firstSet = insertSet("FREE", true);
        long secondSet = insertSet("PREMIUM", false);
        long first = insertWord(firstSet, "first");
        long second = insertWord(secondSet, "second");
        var flags = persistence.write(NOW, tx -> tx.lockCreateCatalog("DAILY_DUE", null, List.of(second, first)));
        assertThat(flags).hasSize(2);
        assertThat(flags.get(first)).isEqualTo(new com.example.tnenglish.vocabularyservice.learning.application.EligibleWordSource.WordAccess(true, true, false));
        assertThat(flags.get(second)).isEqualTo(new com.example.tnenglish.vocabularyservice.learning.application.EligibleWordSource.WordAccess(true, false, true));
        assertThatThrownBy(() -> persistence.write(NOW,
                tx -> tx.lockCreateCatalog("WORD_SET", firstSet, List.of(first, second))))
                .isInstanceOf(com.example.tnenglish.common.exception.AppException.class);
        assertThatThrownBy(() -> persistence.write(NOW,
                tx -> tx.lockCreateCatalog("WORD_SET", firstSet, List.of(Long.MAX_VALUE))))
                .isInstanceOf(com.example.tnenglish.common.exception.AppException.class);
    }

    @Test
    void createCatalogLockDoesNotTrustManagedParentFlagsLoadedBeforeLock() {
        long set = insertSet("FREE", true);
        long word = insertWord(set, "freshness");
        persistence.write(NOW, tx -> {
            assertThat(words.access(word).published()).isTrue();
            write(em -> {
                em.createNativeQuery("update vocabulary_sets set is_published=false, access_level='PREMIUM' "
                                + "where id=(select vocabulary_set_id from word_sets where id=?1)")
                        .setParameter(1, set).executeUpdate();
                return 0L;
            });
            var live = tx.lockCreateCatalog("WORD_SET", set, List.of(word)).get(word);
            assertThat(live.published()).isFalse();
            assertThat(live.premium()).isTrue();
            return null;
        });
    }

    @Test
    void createCatalogParentLockIsHeldUntilWriteTransactionEndsOnH2() throws Exception {
        long set = insertSet("FREE", true);
        long word = insertWord(set, "locked");
        var executor = java.util.concurrent.Executors.newSingleThreadExecutor();
        try {
            persistence.write(NOW, tx -> {
                tx.lockCreateCatalog("WORD_SET", set, List.of(word));
                var blocked = executor.submit(() -> write(em -> {
                    em.createNativeQuery("SET LOCK_TIMEOUT 200").executeUpdate();
                    em.createNativeQuery("update vocabulary_sets set name='contender' "
                                    + "where id=(select vocabulary_set_id from word_sets where id=?1)")
                            .setParameter(1, set).executeUpdate();
                    return 1L;
                }));
                assertThatThrownBy(() -> blocked.get(5, java.util.concurrent.TimeUnit.SECONDS))
                        .isInstanceOf(java.util.concurrent.ExecutionException.class)
                        .satisfies(ex -> assertThat(ex.getCause())
                                .isInstanceOf(jakarta.persistence.PessimisticLockException.class));
                return null;
            });
            // The same competing update must succeed after the owner transaction commits.
            assertThat(executor.submit(() -> write(em -> {
                em.createNativeQuery("update vocabulary_sets set name='after commit' "
                                + "where id=(select vocabulary_set_id from word_sets where id=?1)")
                        .setParameter(1, set).executeUpdate();
                return 1L;
            })).get(5, java.util.concurrent.TimeUnit.SECONDS)).isEqualTo(1L);
        } finally {
            executor.shutdownNow();
            assertThat(executor.awaitTermination(5, java.util.concurrent.TimeUnit.SECONDS)).isTrue();
        }
    }

    @Test
    void createOuterRollbackRestoresSessionItemsReceiptAndAllowsDeliberateRetry() {
        long set = insertSet("FREE", true);
        long word = insertWord(set, "rollback-create");
        String user = "create-" + UUID.randomUUID().toString().substring(0, 8);
        var learner = new com.example.tnenglish.vocabularyservice.catalog.domain.Learner(true, user, false);
        var command = new com.example.tnenglish.vocabularyservice.learning.application.SessionApplicationService.CreateCommand(
                "WORD_SET", set, "SRS", "FLASHCARD", 1, 0);
        var selected = words.select(new Selection(user, "WORD_SET", set, "SRS", true, NOW, 1, 0));
        var service = new com.example.tnenglish.vocabularyservice.learning.application.SessionApplicationService(
                new com.example.tnenglish.vocabularyservice.learning.application.VocabularyWriteGate(true),
                persistence, id -> com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup.NOT_PREMIUM,
                new SessionEngine(), Clock.fixed(NOW, java.time.ZoneOffset.UTC),
                new ObjectMapper().findAndRegisterModules(), words);
        long sessions = entityCount("PracticeSessionEntity");
        long items = entityCount("SessionItemEntity");
        long receipts = entityCount("PracticeEventEntity");
        long logs = entityCount("ReviewLogEntity");
        long outbox = entityCount("VocabularyOutboxEntity");
        UUID event = UUID.randomUUID();
        UUID[] attemptedSession = new UUID[1];
        var outer = new org.springframework.transaction.support.TransactionTemplate(context.getBean(PlatformTransactionManager.class));
        assertThatThrownBy(() -> outer.executeWithoutResult(status -> {
            attemptedSession[0] = service.create(learner, event, command, selected).sessionId();
            throw new IllegalStateException("rollback CREATE after flushed save");
        })).isInstanceOf(IllegalStateException.class).hasMessage("rollback CREATE after flushed save");
        assertThat(attemptedSession[0]).isNotNull();
        assertThat(persistence.findSession(attemptedSession[0])).isEmpty();
        assertThat(persistence.findReceipt(user, event)).isEmpty();
        assertThat(entityCount("PracticeSessionEntity")).isEqualTo(sessions);
        assertThat(entityCount("SessionItemEntity")).isEqualTo(items);
        assertThat(entityCount("PracticeEventEntity")).isEqualTo(receipts);
        assertThat(entityCount("ReviewLogEntity")).isEqualTo(logs);
        assertThat(entityCount("VocabularyOutboxEntity")).isEqualTo(outbox);
        assertThat(persistence.loadProgress(user, List.of(word))).isEmpty();
        var retried = service.create(learner, event, command, selected);
        assertThat(persistence.findSession(retried.sessionId())).isPresent();
        assertThat(persistence.findReceipt(user, event)).isPresent();
        assertThat(entityCount("PracticeSessionEntity")).isEqualTo(sessions + 1);
        assertThat(entityCount("SessionItemEntity")).isEqualTo(items + 1);
        assertThat(entityCount("PracticeEventEntity")).isEqualTo(receipts + 1);
    }

    @Test
    void createReceiptReplayUsesJpaWithoutReselectionAndReauthorizesWithoutRewritingHistory() {
        long set = insertSet("FREE", true);
        long word = insertWord(set, "receipt-create");
        String user = "receipt-" + UUID.randomUUID().toString().substring(0, 8);
        var learner = new com.example.tnenglish.vocabularyservice.catalog.domain.Learner(true, user, false);
        var command = new com.example.tnenglish.vocabularyservice.learning.application.SessionApplicationService.CreateCommand(
                "WORD_SET", set, "SRS", "FLASHCARD", 1, 0);
        var service = new com.example.tnenglish.vocabularyservice.learning.application.SessionApplicationService(
                new com.example.tnenglish.vocabularyservice.learning.application.VocabularyWriteGate(true),
                persistence, id -> com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup.NOT_PREMIUM,
                new SessionEngine(), Clock.fixed(NOW, java.time.ZoneOffset.UTC),
                new ObjectMapper().findAndRegisterModules(), words);
        UUID event = UUID.randomUUID();
        var created = service.create(learner, event, command,
                lookup -> words.select(new Selection(user, "WORD_SET", set, "SRS", false, NOW, 1, 0)));
        var receipt = persistence.findReceipt(user, event).orElseThrow();
        var stored = persistence.findSession(created.sessionId()).orElseThrow();
        long sessions = entityCount("PracticeSessionEntity");
        long items = entityCount("SessionItemEntity");
        long receipts = entityCount("PracticeEventEntity");
        long logs = entityCount("ReviewLogEntity");
        long outbox = entityCount("VocabularyOutboxEntity");
        java.util.function.Function<com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup,
                List<SessionEngine.EligibleWord>> noReselection = lookup -> {
            throw new AssertionError("A stored CREATE receipt must bypass candidate selection");
        };
        assertThat(service.create(learner, event, command, noReselection)).isEqualTo(created);
        var different = new com.example.tnenglish.vocabularyservice.learning.application.SessionApplicationService.CreateCommand(
                "WORD_SET", set, "SRS", "FLASHCARD", 1, 1);
        assertThatThrownBy(() -> service.create(learner, event, different, noReselection))
                .isInstanceOf(com.example.tnenglish.common.exception.AppException.class)
                .satisfies(ex -> assertThat(((com.example.tnenglish.common.exception.AppException) ex).getErrorCode())
                        .isEqualTo(com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode.IDEMPOTENCY_KEY_REUSED));
        write(em -> {
            em.createNativeQuery("update vocabulary_sets set is_published=false "
                            + "where id=(select vocabulary_set_id from word_sets where id=?1)")
                    .setParameter(1, set).executeUpdate();
            return 1L;
        });
        assertThatThrownBy(() -> service.create(learner, event, command, noReselection))
                .isInstanceOf(com.example.tnenglish.common.exception.AppException.class)
                .satisfies(ex -> assertThat(((com.example.tnenglish.common.exception.AppException) ex).getErrorCode())
                        .isEqualTo(com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode.RESOURCE_NOT_FOUND));
        assertThat(persistence.findReceipt(user, event).orElseThrow()).isEqualTo(receipt);
        assertThat(persistence.findSession(created.sessionId()).orElseThrow()).isEqualTo(stored);
        assertThat(persistence.loadProgress(user, List.of(word))).isEmpty();
        assertThat(entityCount("PracticeSessionEntity")).isEqualTo(sessions);
        assertThat(entityCount("SessionItemEntity")).isEqualTo(items);
        assertThat(entityCount("PracticeEventEntity")).isEqualTo(receipts);
        assertThat(entityCount("ReviewLogEntity")).isEqualTo(logs);
        assertThat(entityCount("VocabularyOutboxEntity")).isEqualTo(outbox);
    }

    @Test
    void createCatalogLockRequiresValidScopeAndNonemptyBoundedPositiveIds() {
        for (String source : List.of("UNKNOWN", "")) {
            assertThatThrownBy(() -> persistence.write(NOW,
                    tx -> tx.lockCreateCatalog(source, null, List.of(1L))))
                    .isInstanceOf(com.example.tnenglish.common.exception.AppException.class);
        }
        assertThatThrownBy(() -> persistence.write(NOW,
                tx -> tx.lockCreateCatalog("WORD_SET", null, List.of(1L))))
                .isInstanceOf(com.example.tnenglish.common.exception.AppException.class);
        assertThatThrownBy(() -> persistence.write(NOW,
                tx -> tx.lockCreateCatalog("DAILY_DUE", 1L, List.of(1L))))
                .isInstanceOf(com.example.tnenglish.common.exception.AppException.class);
        for (List<Long> ids : List.of(List.<Long>of(), List.of(0L), java.util.Collections.nCopies(51, 1L))) {
            assertThatThrownBy(() -> persistence.write(NOW,
                    tx -> tx.lockCreateCatalog("DAILY_DUE", null, ids)))
                    .isInstanceOf(com.example.tnenglish.common.exception.AppException.class);
        }
    }

    @Test
    void constraintMatcherDoesNotTreatEveryPersistenceExceptionAsDuplicate() {
        assertThat(JpaLearningPersistence.matchesConstraint(new IllegalStateException("other failure"), "UK_vpe_user_event"))
                .isFalse();
        assertThat(JpaLearningPersistence.matchesConstraint(
                new IllegalStateException("violates UK_vpe_user_event"), "UK_vpe_user_event")).isTrue();
    }

    @Test
    void objectiveCheckAndRateRoundTripThroughJpaWithoutDuplicateReceiptsOrCramScheduling() {
        var clock = Clock.fixed(NOW, java.time.ZoneOffset.UTC);
        var service = new com.example.tnenglish.vocabularyservice.learning.application.SessionApplicationService(
                new com.example.tnenglish.vocabularyservice.learning.application.VocabularyWriteGate(true),
                persistence, user -> com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup.PREMIUM,
                new SessionEngine(), clock, new ObjectMapper().findAndRegisterModules(), words);
        for (String mode : List.of("TYPING", "LISTENING", "CLOZE")) {
            for (String intent : List.of("SRS", "CRAM")) {
                String user = "jpa-" + UUID.randomUUID().toString().substring(0, 8);
                long set = insertSet("FREE", true);
                long word = insertWord(set, "apple");
                write(em -> {
                    em.createNativeQuery("update vocabularies set audio_url='https://example.test/a.mp3', "
                                    + "example_sentence='An apple a day.' where id=?1")
                            .setParameter(1, word).executeUpdate();
                    return 0L;
                });
                long logs = entityCount("ReviewLogEntity");
                long outbox = entityCount("VocabularyOutboxEntity");
                var learner = new com.example.tnenglish.vocabularyservice.catalog.domain.Learner(true, user, false);
                var created = service.create(learner, UUID.randomUUID(),
                        new com.example.tnenglish.vocabularyservice.learning.application.SessionApplicationService.CreateCommand(
                                "WORD_SET", set, intent, mode, 1, 0),
                        words.select(new Selection(user, "WORD_SET", set, intent, true, NOW, 1, 0, mode)));
                assertThat(created.answer()).isNull();
                UUID check = UUID.randomUUID();
                var checked = service.check(learner, created.sessionId(), check, created.occurrenceId(), 0, "APPLE");
                var stored = persistence.findSession(created.sessionId()).orElseThrow();
                assertThat(stored.items().getFirst().itemMode()).isEqualTo(mode);
                assertThat(stored.items().getFirst().checkOutcome()).isEqualTo("CORRECT");
                assertThat(stored.items().getFirst().userAnswer()).isEqualTo("APPLE");
                assertThat(service.get(learner, created.sessionId()).checkOutcome()).isEqualTo("CORRECT");
                var receipt = persistence.findReceipt(user, check).orElseThrow();
                assertThat(service.check(learner, created.sessionId(), check, created.occurrenceId(), 0, "APPLE"))
                        .isEqualTo(checked);
                assertThat(persistence.findReceipt(user, check).orElseThrow()).isEqualTo(receipt);
                assertThat(persistence.loadProgress(user, List.of(word))).isEmpty();
                assertThat(entityCount("ReviewLogEntity")).isEqualTo(logs);
                assertThat(entityCount("VocabularyOutboxEntity")).isEqualTo(outbox);
                UUID rate = UUID.randomUUID();
                var rated = service.rate(learner, created.sessionId(), rate, created.occurrenceId(), 1, 0, "GOOD");
                assertThat(rated.revision()).isEqualTo(2);
                assertThat(service.rate(learner, created.sessionId(), rate, created.occurrenceId(), 1, 0, "GOOD"))
                        .isEqualTo(rated);
                assertThat(persistence.findSession(created.sessionId()).orElseThrow().session().revision()).isEqualTo(2);
                assertThat(persistence.loadProgress(user, List.of(word))).hasSize("SRS".equals(intent) ? 1 : 0);
                assertThat(entityCount("ReviewLogEntity")).isEqualTo(logs + ("SRS".equals(intent) ? 1 : 0));
                assertThat(entityCount("VocabularyOutboxEntity")).isEqualTo(outbox + ("SRS".equals(intent) ? 1 : 0));
            }
        }
    }

    @Test
    void rateRollbackRevertsReceiptSessionProgressReviewAndOutboxTogether() {
        String user = "rollback-" + UUID.randomUUID().toString().substring(0, 8);
        long set = insertSet("FREE", true);
        long word = insertWord(set, "apple");
        var service = new com.example.tnenglish.vocabularyservice.learning.application.SessionApplicationService(
                new com.example.tnenglish.vocabularyservice.learning.application.VocabularyWriteGate(true),
                persistence, id -> com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup.PREMIUM,
                new SessionEngine(), Clock.fixed(NOW, java.time.ZoneOffset.UTC),
                new ObjectMapper().findAndRegisterModules(), words);
        var learner = new com.example.tnenglish.vocabularyservice.catalog.domain.Learner(true, user, false);
        var created = service.create(learner, UUID.randomUUID(),
                new com.example.tnenglish.vocabularyservice.learning.application.SessionApplicationService.CreateCommand(
                        "WORD_SET", set, "SRS", "TYPING", 1, 0),
                words.select(new Selection(user, "WORD_SET", set, "SRS", true, NOW, 1, 0, "TYPING")));
        service.check(learner, created.sessionId(), UUID.randomUUID(), created.occurrenceId(), 0, "apple");
        long logs = entityCount("ReviewLogEntity");
        long outbox = entityCount("VocabularyOutboxEntity");
        long events = entityCount("PracticeEventEntity");
        UUID event = UUID.randomUUID();
        var tx = new org.springframework.transaction.support.TransactionTemplate(context.getBean(PlatformTransactionManager.class));
        assertThatThrownBy(() -> tx.executeWithoutResult(status -> {
            service.rate(learner, created.sessionId(), event, created.occurrenceId(), 1, 0, "GOOD");
            throw new IllegalStateException("forced post-save rollback");
        })).isInstanceOf(IllegalStateException.class).hasMessage("forced post-save rollback");
        assertThat(persistence.findReceipt(user, event)).isEmpty();
        assertThat(persistence.findSession(created.sessionId()).orElseThrow().session().revision()).isEqualTo(1);
        assertThat(persistence.findSession(created.sessionId()).orElseThrow().items().getFirst().state()).isEqualTo("REVEALED");
        assertThat(persistence.loadProgress(user, List.of(word))).isEmpty();
        assertThat(entityCount("ReviewLogEntity")).isEqualTo(logs);
        assertThat(entityCount("VocabularyOutboxEntity")).isEqualTo(outbox);
        assertThat(entityCount("PracticeEventEntity")).isEqualTo(events);
        var retried = service.rate(learner, created.sessionId(), event, created.occurrenceId(), 1, 0, "GOOD");
        assertThat(retried.revision()).isEqualTo(2);
        assertThat(persistence.loadProgress(user, List.of(word))).hasSize(1);
        assertThat(entityCount("ReviewLogEntity")).isEqualTo(logs + 1);
        assertThat(entityCount("VocabularyOutboxEntity")).isEqualTo(outbox + 1);
        assertThat(entityCount("PracticeEventEntity")).isEqualTo(events + 1);
    }

    private long entityCount(String entity) {
        EntityManager em = emf.createEntityManager();
        try { return em.createQuery("select count(e) from " + entity + " e", Long.class).getSingleResult(); }
        finally { em.close(); }
    }

    private static CommitBatch batch(
            UUID sessionId, UUID eventId, int revision, String status, List<SessionItem> items, ProgressState progress) {
        SessionState session = new SessionState(
                sessionId, "u", "WORD_SET", 9L, "SRS", "FLASHCARD", status, revision, 1L, NOW.plusSeconds(3_600), null, 0);
        return new CommitBatch(session, items, progress, null, false, new StoredReceipt(eventId, "hash", "{}"), NOW);
    }

    private static SessionItem item(UUID sessionId, long vocabularyId, int position) {
        return new SessionItem(
                UUID.randomUUID(), sessionId, vocabularyId, position, "QUESTION", 1, 0,
                "word", "meaning", null, null, null, null, false, true,
                2.5, 0, 0, "NEW", null, null, "FLASHCARD", null, null, null);
    }

    private static ProgressState progress(long vocabularyId, int revision) {
        return new ProgressState(vocabularyId, 2.5, 1, 1, "LEARNING", NOW.plusSeconds(86_400), revision, 1, 0, true);
    }

    private int revision(long vocabularyId) {
        EntityManager em = emf.createEntityManager();
        try {
            return em.createQuery(
                            "select p.revision from UserVocabularyProgressEntity p where p.userId = :userId and p.vocabularyId = :id",
                            Integer.class)
                    .setParameter("userId", "u")
                    .setParameter("id", vocabularyId)
                    .getSingleResult();
        } finally {
            em.close();
        }
    }

    private String status(UUID sessionId) {
        EntityManager em = emf.createEntityManager();
        try {
            return em.find(PracticeSessionEntity.class, sessionId).getStatus();
        } finally {
            em.close();
        }
    }

    @Configuration
    @EnableTransactionManagement(proxyTargetClass = true)
    static class SmokeJpa {
        @Bean
        static PersistenceAnnotationBeanPostProcessor persistenceAnnotationBeanPostProcessor() {
            return new PersistenceAnnotationBeanPostProcessor();
        }

        @Bean
        DataSource dataSource() {
            return new EmbeddedDatabaseBuilder().setType(EmbeddedDatabaseType.H2).generateUniqueName(true).build();
        }

        @Bean
        LocalContainerEntityManagerFactoryBean entityManagerFactory(DataSource dataSource) {
            HibernateJpaVendorAdapter adapter = new HibernateJpaVendorAdapter();
            adapter.setDatabasePlatform("org.hibernate.dialect.H2Dialect");
            LocalContainerEntityManagerFactoryBean factory = new LocalContainerEntityManagerFactoryBean();
            factory.setDataSource(dataSource);
            factory.setPackagesToScan(
                    "com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa",
                    "com.example.tnenglish.vocabularyservice.learning.infrastructure.jpa");
            factory.setJpaVendorAdapter(adapter);
            factory.setJpaPropertyMap(Map.of("hibernate.hbm2ddl.auto", "create-drop"));
            return factory;
        }

        @Bean
        PlatformTransactionManager transactionManager(EntityManagerFactory entityManagerFactory) {
            return new JpaTransactionManager(entityManagerFactory);
        }

        @Bean
        ObjectMapper objectMapper() {
            return new ObjectMapper().findAndRegisterModules();
        }

        @Bean
        JpaLearningPersistence jpaLearningPersistence(ObjectMapper objectMapper) {
            return new JpaLearningPersistence(objectMapper);
        }

        @Bean
        JpaEligibleWordSource jpaEligibleWordSource() {
            return new JpaEligibleWordSource();
        }
    }

    private long insertSet(String access, boolean published) {
        return write(em -> {
            Number id = (Number) em.createNativeQuery(
                            "insert into vocabulary_sets (name, access_level, is_published, content_version) "
                                    + "values ('set', ?1, ?2, 1)")
                    .setParameter(1, access)
                    .setParameter(2, published)
                    .executeUpdate();
            id = (Number) em.createNativeQuery("select max(id) from vocabulary_sets").getSingleResult();
            long collectionId = id.longValue();
            Number setId = (Number) em.createNativeQuery(
                            "insert into word_sets (name, vocabulary_set_id, display_order) values ('unit', ?1, 1)")
                    .setParameter(1, collectionId)
                    .executeUpdate();
            setId = (Number) em.createNativeQuery("select max(id) from word_sets").getSingleResult();
            return setId.longValue();
        });
    }

    private long insertWord(long setId, String word) {
        return write(em -> {
            em.createNativeQuery(
                            "insert into vocabularies (word, meaning, word_set_id, content_version) values (?1, 'm', ?2, 1)")
                    .setParameter(1, word)
                    .setParameter(2, setId)
                    .executeUpdate();
            return ((Number) em.createNativeQuery("select max(id) from vocabularies").getSingleResult()).longValue();
        });
    }

    private void insertProgress(String userId, long vocabularyId, String status, Instant nextReview) {
        write(em -> {
            em.createNativeQuery(
                            "insert into user_vocabulary_progress (user_id, vocabulary_id, status, ease_factor, interval_days, "
                                    + "repetitions, next_review_at, total_correct, total_incorrect, scheduler_version, revision, "
                                    + "successful_days) values (?1, ?2, ?3, 2.5, 1, 1, ?4, 1, 0, 'LEGACY_SM2', 1, 0)")
                    .setParameter(1, userId)
                    .setParameter(2, vocabularyId)
                    .setParameter(3, status)
                    .setParameter(4, nextReview)
                    .executeUpdate();
            return 0L;
        });
    }

    private long write(java.util.function.Function<EntityManager, Long> work) {
        EntityManager em = emf.createEntityManager();
        try {
            em.getTransaction().begin();
            long value = work.apply(em);
            em.getTransaction().commit();
            return value;
        } finally {
            if (em.getTransaction().isActive()) {
                em.getTransaction().rollback();
            }
            em.close();
        }
    }
}
