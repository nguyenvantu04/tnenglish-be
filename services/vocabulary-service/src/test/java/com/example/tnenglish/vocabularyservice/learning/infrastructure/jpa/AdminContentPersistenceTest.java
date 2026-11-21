package com.example.tnenglish.vocabularyservice.learning.infrastructure.jpa;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.application.AdminContentDraft;
import com.example.tnenglish.vocabularyservice.catalog.application.AdminContentService;
import com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.VocabularyCollectionEntity;
import com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.WordEntity;
import com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.WordSetEntity;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.persistence.EntityManager;
import jakarta.persistence.EntityManagerFactory;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.springframework.context.annotation.AnnotationConfigApplicationContext;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Import;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/** Real JPA transaction smoke; does not certify SQL Server locking/concurrency. */
class AdminContentPersistenceTest {
    private static AnnotationConfigApplicationContext context;
    private static EntityManagerFactory emf;
    private static AdminContentService service;
    private static TransactionTemplate tx;

    @Configuration
    @Import(JpaLearningPersistenceContractTest.SmokeJpa.class)
    static class Config {
        @Bean AdminContentService content(ObjectMapper mapper) { return new AdminContentService(mapper, true); }
    }

    @BeforeAll static void start() {
        context = new AnnotationConfigApplicationContext(Config.class);
        emf = context.getBean(EntityManagerFactory.class);
        service = context.getBean(AdminContentService.class);
        tx = new TransactionTemplate(context.getBean(PlatformTransactionManager.class));
    }
    @AfterAll static void stop() { if (context != null) context.close(); }

    @Test void createsDraftCollectionWithExplicitAccessGeneratedStableSlugAndAudit() {
        long before = audits();
        for (String access : java.util.List.of("FREE", "PREMIUM")) {
            var draft = new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionCreateDraft(
                    "  Đồ ăn cơ bản  ", "  Details  ", "https://example.com/image.png", access);
            var created = service.createCollection(draft, "admin-a");
            assertThat(created.id()).isPositive();
            assertThat(created.slug()).matches("do-an-co-ban-[a-f0-9]{32}");
            assertThat(created.accessLevel()).isEqualTo(access);
            assertThat(created.published()).isFalse();
            assertThat(created.draft().name()).isEqualTo("Đồ ăn cơ bản");
            assertThat(created.draft().description()).isEqualTo("Details");
            assertThat(created.draft().thumbnailUrl()).isEqualTo("https://example.com/image.png");
            assertThat(created.draft().expectedVersion()).isEqualTo(1);
            EntityManager em = emf.createEntityManager();
            try {
                VocabularyCollectionEntity row = em.find(VocabularyCollectionEntity.class, created.id());
                assertThat(row.getDisplayOrder()).isZero();
                assertThat(row.getGroupingMode()).isNull(); assertThat(row.getLevel()).isNull();
                assertThat(row.getCategories()).isEmpty();
                assertThat(row.getCreatedAt()).isNotNull(); assertThat(row.getUpdatedAt()).isEqualTo(row.getCreatedAt());
                assertThat(em.createQuery("select count(s) from WordSetEntity s where s.collection.id=:id", Long.class)
                        .setParameter("id", created.id()).getSingleResult()).isZero();
            } finally { em.close(); }
            assertThatThrownBy(() -> service.publish(created.id(), 1, true, "admin-a")).isInstanceOf(AppException.class);
            service.updateCollection(created.id(), new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionDraft(
                    1, "Renamed", null, null), "admin-a");
            em = emf.createEntityManager();
            try {
                var row = em.find(VocabularyCollectionEntity.class, created.id());
                assertThat(row.getSlug()).isEqualTo(created.slug()); assertThat(row.getAccessLevel()).isEqualTo(access);
                assertThat(row.isPublished()).isFalse();
            } finally { em.close(); }
            var duplicateName = service.createCollection(draft, "admin-a");
            assertThat(duplicateName.slug()).isNotEqualTo(created.slug());
        }
        // Two creates plus one metadata edit for each access choice; failed publication has no audit.
        assertThat(audits()).isEqualTo(before + 6);
    }

    @Test void collectionCreationRejectsInvalidDraftAccessGateAndActorWithoutMutation() {
        long before = audits();
        EntityManager em = emf.createEntityManager();
        long count;
        try { count = em.createQuery("select count(c) from VocabularyCollectionEntity c", Long.class).getSingleResult(); }
        finally { em.close(); }
        for (var draft : java.util.List.of(
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionCreateDraft(null, null, null, "FREE"),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionCreateDraft("\u2003", null, null, "FREE"),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionCreateDraft("x".repeat(201), null, null, "FREE"),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionCreateDraft("Valid", "x".repeat(1001), null, "FREE"),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionCreateDraft("Valid", null, "javascript:alert(1)", "FREE"),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionCreateDraft("Valid", null, "https://user@example.com/a", "FREE"),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionCreateDraft("Valid", null, null, null),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionCreateDraft("Valid", null, null, ""),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionCreateDraft("Valid", null, null, "free"),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionCreateDraft("Valid", null, null, "OTHER"))) {
            assertThatThrownBy(() -> service.createCollection(draft, "admin")).isInstanceOf(AppException.class);
        }
        var valid = new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionCreateDraft("Valid", null, null, "FREE");
        assertThatThrownBy(() -> service.createCollection(null, "admin")).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.createCollection(valid, " ")).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> new AdminContentService(new ObjectMapper(), false).createCollection(valid, "admin"))
                .isInstanceOf(AppException.class);
        assertThat(audits()).isEqualTo(before);
        em = emf.createEntityManager();
        try { assertThat(em.createQuery("select count(c) from VocabularyCollectionEntity c", Long.class).getSingleResult()).isEqualTo(count); }
        finally { em.close(); }
    }

    @Test void collectionCreationOuterRollbackRemovesCollectionAndAuditBeforeDeliberateRetry() {
        long before = audits(); long[] id = new long[1];
        var draft = new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionCreateDraft("中文", " ", " ", "PREMIUM");
        assertThatThrownBy(() -> tx.executeWithoutResult(status -> {
            var created = service.createCollection(draft, "admin"); id[0] = created.id();
            assertThat(created.slug()).matches("collection-[a-f0-9]{32}");
            throw new IllegalStateException("forced collection rollback");
        })).isInstanceOf(IllegalStateException.class).hasMessage("forced collection rollback");
        EntityManager em = emf.createEntityManager();
        try { assertThat(em.find(VocabularyCollectionEntity.class, id[0])).isNull(); } finally { em.close(); }
        assertThat(audits()).isEqualTo(before);
        var retried = service.createCollection(draft, "admin");
        assertThat(retried.published()).isFalse();
        assertThat(retried.draft().description()).isNull(); assertThat(retried.draft().thumbnailUrl()).isNull();
        assertThat(audits()).isEqualTo(before + 1);
    }

    @Test void createsWordSetAtNextOrderWithParentVersionAndAudit() {
        long[] ids = seed(true);
        long before = audits();
        var draft = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(1, "  New unit  ", "  detail  ");
        var created = service.createWordSet(ids[0], draft, "admin-a");
        assertThat(created.id()).isPositive();
        assertThat(created.collectionId()).isEqualTo(ids[0]);
        assertThat(created.draft().name()).isEqualTo("New unit");
        assertThat(created.draft().description()).isEqualTo("detail");
        assertThat(created.draft().expectedCollectionVersion()).isEqualTo(2);
        EntityManager em = emf.createEntityManager();
        try {
            WordSetEntity row = em.find(WordSetEntity.class, created.id());
            assertThat(row.getDisplayOrder()).isEqualTo(1);
            assertThat(row.getGroupKey()).isNull();
            assertThat(row.getGroupLabel()).isNull();
            assertThat(row.getGroupSortOrder()).isNull();
            assertThat(row.getCefrLevel()).isNull();
            assertThat(row.getCreatedAt()).isNotNull();
            assertThat(row.getUpdatedAt()).isEqualTo(row.getCreatedAt());
        } finally { em.close(); }
        assertThat(audits()).isEqualTo(before + 1);
        assertThatThrownBy(() -> service.createWordSet(ids[0], draft, "admin-a")).isInstanceOf(AppException.class);
        assertThat(audits()).isEqualTo(before + 1);
        assertThat(service.words(ids[0], null, 0, 20).totalElements()).isEqualTo(1);
        var second = service.createWordSet(ids[0], new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(
                2, "Second unit", " "), "admin-a");
        assertThat(second.draft().expectedCollectionVersion()).isEqualTo(3);
        assertThat(second.draft().description()).isNull();
        em = emf.createEntityManager();
        try { assertThat(em.find(WordSetEntity.class, second.id()).getDisplayOrder()).isEqualTo(2); }
        finally { em.close(); }
    }

    @Test void createWordSetRejectsInvalidInputGateActorAndOrderOverflowWithoutMutation() {
        long[] ids = seed(false);
        long before = audits();
        for (var draft : java.util.List.of(
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(0, "Unit", null),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(1, "\u2003", null),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(1, "\t\n", null),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(1, "x".repeat(201), null),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(1, "Unit", "x".repeat(501)))) {
            assertThatThrownBy(() -> service.createWordSet(ids[0], draft, "admin")).isInstanceOf(AppException.class);
        }
        var valid = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(1, "Unit", null);
        assertThatThrownBy(() -> service.createWordSet(ids[0], null, "admin")).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.createWordSet(ids[0], valid, " ")).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> new AdminContentService(new ObjectMapper(), false).createWordSet(ids[0], valid, "admin"))
                .isInstanceOf(AppException.class);
        tx.executeWithoutResult(status -> {
            EntityManager em = org.springframework.orm.jpa.EntityManagerFactoryUtils.getTransactionalEntityManager(emf);
            em.createQuery("update WordSetEntity s set s.displayOrder=:order where s.collection.id=:id")
                    .setParameter("order", Integer.MAX_VALUE).setParameter("id", ids[0]).executeUpdate();
        });
        assertThatThrownBy(() -> service.createWordSet(ids[0], valid, "admin")).isInstanceOf(AppException.class);
        assertThat(service.collection(ids[0]).contentVersion()).isEqualTo(1);
        assertThat(audits()).isEqualTo(before);
    }

    @Test void firstWordSetCreationRollsBackOrderParentAndAuditThenAllowsRetry() {
        long[] ids = seed(false);
        tx.executeWithoutResult(status -> {
            EntityManager em = org.springframework.orm.jpa.EntityManagerFactoryUtils.getTransactionalEntityManager(emf);
            em.createQuery("delete from WordSetEntity s where s.collection.id=:id").setParameter("id", ids[0]).executeUpdate();
        });
        long before = audits();
        var draft = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(1, "First unit", null);
        long[] rolledBack = new long[1];
        assertThatThrownBy(() -> tx.executeWithoutResult(status -> {
            rolledBack[0] = service.createWordSet(ids[0], draft, "admin").id();
            throw new IllegalStateException("forced set rollback");
        })).isInstanceOf(IllegalStateException.class).hasMessage("forced set rollback");
        EntityManager em = emf.createEntityManager();
        try { assertThat(em.find(WordSetEntity.class, rolledBack[0])).isNull(); } finally { em.close(); }
        assertThat(service.collection(ids[0]).contentVersion()).isEqualTo(1);
        assertThat(audits()).isEqualTo(before);
        var created = service.createWordSet(ids[0], draft, "admin");
        em = emf.createEntityManager();
        try { assertThat(em.find(WordSetEntity.class, created.id()).getDisplayOrder()).isEqualTo(1); }
        finally { em.close(); }
        assertThat(created.draft().expectedCollectionVersion()).isEqualTo(2);
        assertThat(audits()).isEqualTo(before + 1);
    }

    @Test void createsCoreWordWithParentVersionAuditAndRejectsStaleRetry() {
        long[] ids = seed(true);
        long setId = service.words(ids[0], null, 0, 20).items().get(0).wordSetId();
        long before = audits();
        var draft = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordCreateDraft(1, "  pear  ", "  quả lê  ");
        var created = service.createWord(setId, draft, "admin-a");
        assertThat(created.id()).isPositive().isNotEqualTo(ids[1]);
        assertThat(created.collectionId()).isEqualTo(ids[0]);
        assertThat(created.draft().expectedVersion()).isEqualTo(1);
        assertThat(created.draft().word()).isEqualTo("pear");
        assertThat(created.draft().meaning()).isEqualTo("quả lê");
        assertThat(service.collection(ids[0]).contentVersion()).isEqualTo(2);
        assertThat(service.words(ids[0], null, 0, 20).totalElements()).isEqualTo(2);
        assertThat(audits()).isEqualTo(before + 1);
        EntityManager em = emf.createEntityManager();
        try {
            WordEntity row = em.find(WordEntity.class, created.id());
            assertThat(row.getWordSet().getId()).isEqualTo(setId);
            assertThat(row.getAcceptedAnswers()).isNull();
            assertThat(row.getClozeSpans()).isNull();
            assertThat(row.getCreatedAt()).isNotNull();
            assertThat(row.getUpdatedAt()).isEqualTo(row.getCreatedAt());
        } finally { em.close(); }
        assertThatThrownBy(() -> service.createWord(setId, draft, "admin-a"))
                .isInstanceOf(AppException.class);
        assertThat(service.words(ids[0], null, 0, 20).totalElements()).isEqualTo(2);
        assertThat(audits()).isEqualTo(before + 1);
    }

    @Test void coreWordCreationRejectsInvalidDraftsActorAndDisabledGateWithoutMutation() {
        long[] ids = seed(true);
        long setId = service.words(ids[0], null, 0, 20).items().get(0).wordSetId();
        long before = audits();
        for (var draft : java.util.List.of(
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordCreateDraft(0, "pear", "fruit"),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordCreateDraft(1, "\u2003", "fruit"),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordCreateDraft(1, "pear", "\t\n"),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordCreateDraft(1, "x".repeat(101), "fruit"),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordCreateDraft(1, "pear", "x".repeat(256)))) {
            assertThatThrownBy(() -> service.createWord(setId, draft, "admin")).isInstanceOf(AppException.class);
        }
        var valid = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordCreateDraft(1, "pear", "fruit");
        assertThatThrownBy(() -> service.createWord(setId, valid, " ")).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.createWord(setId, null, "admin")).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> new AdminContentService(new ObjectMapper(), false).createWord(setId, valid, "admin"))
                .isInstanceOf(AppException.class);
        assertThat(service.words(ids[0], null, 0, 20).totalElements()).isEqualTo(1);
        assertThat(service.collection(ids[0]).contentVersion()).isEqualTo(1);
        assertThat(audits()).isEqualTo(before);
    }

    @Test void outerRollbackRemovesCreatedWordParentVersionAndAuditThenAllowsRetry() {
        long[] ids = seed(true);
        long setId = service.words(ids[0], null, 0, 20).items().get(0).wordSetId();
        long before = audits();
        var draft = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordCreateDraft(1, "pear", "fruit");
        assertThatThrownBy(() -> tx.executeWithoutResult(status -> {
            var created = service.createWord(setId, draft, "admin");
            assertThat(created.id()).isPositive();
            throw new IllegalStateException("forced create rollback");
        })).isInstanceOf(IllegalStateException.class).hasMessage("forced create rollback");
        assertThat(service.words(ids[0], null, 0, 20).totalElements()).isEqualTo(1);
        assertThat(service.collection(ids[0]).contentVersion()).isEqualTo(1);
        assertThat(audits()).isEqualTo(before);
        service.createWord(setId, draft, "admin");
        assertThat(service.words(ids[0], null, 0, 20).totalElements()).isEqualTo(2);
        assertThat(service.collection(ids[0]).contentVersion()).isEqualTo(2);
        assertThat(audits()).isEqualTo(before + 1);
    }

    @Test void editsWordAndVersionsAtomicallyWithAuditAndRejectsStaleReplay() {
        long[] ids = seed(true);
        long before = audits();
        var saved = service.updateWord(ids[1], draft(1, "apple", "quả táo", "https://example.com/a.mp3"), "admin-a");
        assertThat(saved.draft().expectedVersion()).isEqualTo(2);
        assertThat(saved.draft().meaning()).isEqualTo("quả táo");
        assertThat(service.collection(ids[0]).contentVersion()).isEqualTo(2);
        assertThat(audits()).isEqualTo(before + 1);
        assertThatThrownBy(() -> service.updateWord(ids[1], draft(1, "apple", "stale", null), "admin-b"))
                .isInstanceOf(AppException.class);
        assertThat(service.word(ids[1]).draft().meaning()).isEqualTo("quả táo");
        assertThat(audits()).isEqualTo(before + 1);
    }

    @Test void discoversOnlySelectedUnitWordsWithSearchAndPagingBeforeTotalsWithoutMutation() {
        long[] parent = seed(false);
        long firstSet = service.wordSets(parent[0], null, 0, 20).items().get(0).id();
        var secondSet = service.createWordSet(parent[0],
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(1, "Second unit", null), "admin");
        assertThat(service.wordSetWords(secondSet.id(), null, 0, 20).items()).isEmpty();
        service.createWord(firstSet, new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordCreateDraft(2, "apple", "fruit"), "admin");
        service.createWord(secondSet.id(), new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordCreateDraft(3, "pear", "fruit"), "admin");
        service.createWord(secondSet.id(), new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordCreateDraft(4, "peach", "fruit"), "admin");
        long before = audits();
        var page = service.wordSetWords(secondSet.id(), " PE ", 0, 1);
        assertThat(page.items()).hasSize(1);
        assertThat(page.items().get(0).wordSetId()).isEqualTo(secondSet.id());
        assertThat(page.totalElements()).isEqualTo(2); assertThat(page.hasNext()).isTrue();
        assertThat(service.wordSetWords(secondSet.id(), "pe", 1, 1).items()).hasSize(1);
        assertThat(service.wordSetWords(secondSet.id(), "apple", 0, 20).items()).isEmpty();
        assertThat(service.wordSetWords(firstSet, null, 0, 20).items()).extracting(AdminContentService.WordRow::word).containsExactly("apple");
        assertThat(service.words(parent[0], null, 0, 20).totalElements()).isEqualTo(3);
        assertThatThrownBy(() -> service.wordSetWords(secondSet.id(), null, -1, 20)).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.wordSetWords(secondSet.id(), null, 0, 51)).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.wordSetWords(Long.MAX_VALUE, null, 0, 20)).isInstanceOf(AppException.class);
        assertThat(service.collection(parent[0]).contentVersion()).isEqualTo(5);
        assertThat(audits()).isEqualTo(before);
    }

    @Test void discoversEmptyUnpublishedWordSetsWithinParentWithLiteralSearchAndSafePaging() {
        long[] first = seed(false);
        long[] other = seed(false);
        var created = service.createWordSet(first[0], new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(
                1, "Empty % unit", "Search detail"), "admin");
        var page = service.wordSets(first[0], null, 0, 1);
        assertThat(page.totalElements()).isEqualTo(2);
        assertThat(page.items()).hasSize(1);
        assertThat(page.items().get(0).name()).isEqualTo("Unit");
        assertThat(page.hasNext()).isTrue();
        var next = service.wordSets(first[0], null, 1, 1);
        assertThat(next.items().get(0).id()).isEqualTo(created.id());
        assertThat(next.items().get(0).displayOrder()).isEqualTo(1);
        assertThat(next.items().get(0).description()).isEqualTo("Search detail");
        assertThat(service.wordSets(first[0], "%", 0, 20).items()).extracting(AdminContentService.WordSetRow::id)
                .containsExactly(created.id());
        assertThat(service.wordSets(first[0], " SEARCH ", 0, 20).items()).hasSize(1);
        assertThat(service.wordSets(other[0], "Search", 0, 20).items()).isEmpty();
        assertThat(service.wordSets(first[0], null, 2, 1).items()).isEmpty();
        assertThatThrownBy(() -> service.wordSets(first[0], null, -1, 20)).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.wordSets(first[0], null, 0, 51)).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.wordSets(first[0], null, Integer.MAX_VALUE, 50)).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.wordSets(first[0], "x".repeat(256), 0, 20)).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.wordSets(Long.MAX_VALUE, null, 0, 20)).isInstanceOf(AppException.class);
    }

    @Test void discoversUnpublishedWordsWithinCollectionWithBoundedPagingAndLiteralSearch() {
        long[] first = seed(true);
        long[] second = seed(true);
        var page = service.words(first[0], "APP", 0, 1);
        assertThat(page.items()).hasSize(1);
        assertThat(page.items().get(0).id()).isEqualTo(first[1]);
        assertThat(page.totalElements()).isEqualTo(1);
        assertThat(page.hasNext()).isFalse();
        assertThat(service.words(second[0], "fruit", 0, 20).items().get(0).id()).isEqualTo(second[1]);
        assertThat(service.words(first[0], "%", 0, 20).items()).isEmpty();
        assertThat(service.words(first[0], null, 1, 1).items()).isEmpty();
        assertThatThrownBy(() -> service.words(first[0], null, -1, 20)).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.words(first[0], null, Integer.MAX_VALUE, 50)).isInstanceOf(AppException.class);
    }

    @Test void publicationRequiresWordsAndExpectedVersion() {
        long[] empty = seed(false);
        long before = audits();
        assertThatThrownBy(() -> service.publish(empty[0], 1, true, "admin")) .isInstanceOf(AppException.class);
        assertThat(service.collection(empty[0]).published()).isFalse();
        assertThat(audits()).isEqualTo(before);
        long[] populated = seed(true);
        var published = service.publish(populated[0], 1, true, "admin");
        assertThat(published.published()).isTrue();
        assertThat(published.contentVersion()).isEqualTo(2);
        assertThatThrownBy(() -> service.publish(populated[0], 1, false, "admin")) .isInstanceOf(AppException.class);
        assertThat(service.collection(populated[0]).published()).isTrue();
    }

    @Test void publicationRejectsBlankWordOrMeaningWithoutChangingVersionOrAudit() {
        for (String field : new String[]{"word", "meaning"}) {
            for (String blank : new String[]{"", " ", "\t\n", "\u2003"}) {
                long[] ids = seed(true);
                tx.executeWithoutResult(status -> {
                    EntityManager em = org.springframework.orm.jpa.EntityManagerFactoryUtils.getTransactionalEntityManager(emf);
                    // Field names come only from the fixed test whitelist above.
                    em.createQuery("update WordEntity w set w." + field + "=:blank where w.id=:id")
                            .setParameter("blank", blank).setParameter("id", ids[1]).executeUpdate();
                });
                long before = audits();
                assertThatThrownBy(() -> service.publish(ids[0], 1, true, "admin"))
                        .as("publication rejects blank %s containing %s", field, blank.replace("\n", "\\n").replace("\t", "\\t"))
                        .isInstanceOf(AppException.class);
                assertThat(service.collection(ids[0]).published()).isFalse();
                assertThat(service.collection(ids[0]).contentVersion()).isEqualTo(1);
                assertThat(audits()).isEqualTo(before);
            }
        }
    }

    @Test void publicationValidatesBeyondFirstPageAndAllowsWordsWithoutOptionalMedia() {
        long[] ids = seed(true);
        long lastId = tx.execute(status -> {
            EntityManager em = org.springframework.orm.jpa.EntityManagerFactoryUtils.getTransactionalEntityManager(emf);
            WordSetEntity set = em.find(WordEntity.class, ids[1]).getWordSet();
            WordEntity last = null;
            for (int i = 0; i < 100; i++) {
                last = new WordEntity();
                ReflectionTestUtils.setField(last, "word", "word" + i);
                ReflectionTestUtils.setField(last, "meaning", i == 99 ? "\t\n" : "meaning" + i);
                ReflectionTestUtils.setField(last, "wordSet", set);
                ReflectionTestUtils.setField(last, "contentVersion", 1);
                em.persist(last);
            }
            em.flush();
            return last.getId();
        });
        long before = audits();
        assertThatThrownBy(() -> service.publish(ids[0], 1, true, "admin"))
                .isInstanceOf(AppException.class);
        assertThat(service.collection(ids[0]).published()).isFalse();
        assertThat(service.collection(ids[0]).contentVersion()).isEqualTo(1);
        assertThat(audits()).isEqualTo(before);
        tx.executeWithoutResult(status -> {
            EntityManager em = org.springframework.orm.jpa.EntityManagerFactoryUtils.getTransactionalEntityManager(emf);
            em.createQuery("update WordEntity w set w.meaning='valid' where w.id=:id")
                    .setParameter("id", lastId).executeUpdate();
        });
        var published = service.publish(ids[0], 1, true, "admin");
        assertThat(published.published()).isTrue();
        assertThat(published.contentVersion()).isEqualTo(2);
        assertThat(audits()).isEqualTo(before + 1);
    }

    @Test void publicationRollbackRestoresFlagVersionAndAuditBeforeSuccessfulRetry() {
        long[] ids = seed(true);
        long before = audits();
        assertThatThrownBy(() -> tx.executeWithoutResult(status -> {
            var published = service.publish(ids[0], 1, true, "admin");
            assertThat(published.published()).isTrue();
            assertThat(published.contentVersion()).isEqualTo(2);
            throw new IllegalStateException("forced publication rollback");
        })).isInstanceOf(IllegalStateException.class).hasMessage("forced publication rollback");
        assertThat(service.collection(ids[0]).published()).isFalse();
        assertThat(service.collection(ids[0]).contentVersion()).isEqualTo(1);
        assertThat(audits()).isEqualTo(before);
        var published = service.publish(ids[0], 1, true, "admin");
        assertThat(published.published()).isTrue();
        assertThat(published.contentVersion()).isEqualTo(2);
        assertThat(audits()).isEqualTo(before + 1);
    }

    @Test void invalidMediaOrMissingActorCannotWriteOrAudit() {
        long[] ids = seed(true);
        long before = audits();
        for (String url : new String[]{"javascript:alert(1)", "//host/audio", "https://user:pass@host/a", "not a url"}) {
            assertThatThrownBy(() -> service.updateWord(ids[1], draft(1, "apple", "fruit", url), "admin"))
                    .isInstanceOf(AppException.class);
        }
        assertThatThrownBy(() -> service.updateWord(ids[1], draft(1, " ", "fruit", null), "admin"))
                .isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.updateWord(ids[1], draft(1, "apple", "fruit", null), " "))
                .isInstanceOf(AppException.class);
        assertThat(service.word(ids[1]).draft().expectedVersion()).isEqualTo(1);
        assertThat(audits()).isEqualTo(before);
    }

    @Test void firstEditorCannotInvalidateServerOwnedAnswerOrClozeMetadata() {
        long[] ids = seed(true);
        tx.executeWithoutResult(status -> {
            EntityManager em = org.springframework.orm.jpa.EntityManagerFactoryUtils.getTransactionalEntityManager(emf);
            em.createQuery("update WordEntity w set w.acceptedAnswers=:answers, w.clozeSpans=:spans, w.exampleSentence=:example where w.id=:id")
                    .setParameter("answers", "[\"apple\"]").setParameter("spans", "[{\"start\":3,\"end\":8}]")
                    .setParameter("example", "An apple a day.").setParameter("id", ids[1]).executeUpdate();
        });
        long before = audits();
        assertThatThrownBy(() -> service.updateWord(ids[1],
                draftWithExample(1, "pear", "fruit", "An apple a day."), "admin"))
                .isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.updateWord(ids[1],
                draftWithExample(1, "apple", "fruit", "New example."), "admin"))
                .isInstanceOf(AppException.class);
        assertThat(service.word(ids[1]).draft().expectedVersion()).isEqualTo(1);
        assertThat(audits()).isEqualTo(before);
        // Unrelated corrections remain editable without silently deleting the protected metadata.
        var saved = service.updateWord(ids[1], draftWithExample(1, "apple", "quả táo", "An apple a day."), "admin");
        assertThat(saved.draft().expectedVersion()).isEqualTo(2);
        EntityManager em = emf.createEntityManager();
        try {
            WordEntity row = em.find(WordEntity.class, ids[1]);
            assertThat(row.getAcceptedAnswers()).isEqualTo("[\"apple\"]");
            assertThat(row.getClozeSpans()).isEqualTo("[{\"start\":3,\"end\":8}]");
        } finally { em.close(); }
    }

    @Test void defaultGateRejectsBeforePersistenceAccess() {
        AdminContentService disabled = new AdminContentService(new ObjectMapper(), false);
        assertThatThrownBy(() -> disabled.updateWord(1, draft(1, "apple", "fruit", null), "admin"))
                .isInstanceOf(AppException.class).hasMessageContaining("Ghi vocabulary");
    }

    @Test void outerRollbackRollsBackBothContentAndAudit() {
        long[] ids = seed(true);
        long before = audits();
        assertThatThrownBy(() -> tx.executeWithoutResult(status -> {
            service.updateWord(ids[1], draft(1, "apple", "rollback", null), "admin");
            throw new IllegalStateException("force rollback");
        })).isInstanceOf(IllegalStateException.class);
        assertThat(service.word(ids[1]).draft().expectedVersion()).isEqualTo(1);
        assertThat(service.collection(ids[0]).contentVersion()).isEqualTo(1);
        assertThat(audits()).isEqualTo(before);
    }

    @Test void collectionMetadataEditUsesVersionAndAuditWithoutChangingAccessOrPublication() {
        long[] ids = seed(true);
        var draft = new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionDraft(
                1, "  Updated collection  ", "  Description  ", "https://example.test/cover.png");
        long before = audits();
        var saved = service.updateCollection(ids[0], draft, "admin");
        assertThat(saved.draft().name()).isEqualTo("Updated collection");
        assertThat(saved.draft().description()).isEqualTo("Description");
        assertThat(saved.draft().expectedVersion()).isEqualTo(2);
        assertThat(service.collection(ids[0]).published()).isFalse();
        EntityManager em = emf.createEntityManager();
        try { assertThat(em.find(VocabularyCollectionEntity.class, ids[0]).getAccessLevel()).isEqualTo("FREE"); }
        finally { em.close(); }
        assertThat(audits()).isEqualTo(before + 1);
        assertThatThrownBy(() -> service.updateCollection(ids[0], draft, "admin")) .isInstanceOf(AppException.class);
        assertThat(audits()).isEqualTo(before + 1);
        assertThatThrownBy(() -> tx.executeWithoutResult(status -> {
            service.updateCollection(ids[0], new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionDraft(
                    2, "Rollback", null, null), "admin");
            throw new IllegalStateException("rollback");
        })).isInstanceOf(IllegalStateException.class);
        assertThat(service.collectionContent(ids[0])).isEqualTo(saved);
        assertThat(audits()).isEqualTo(before + 1);
    }

    @Test void collectionMetadataValidationAndWriteGateRejectBeforeMutation() {
        long[] ids = seed(true);
        long before = audits();
        for (String image : new String[]{"javascript:alert(1)", "https://u:p@host/image", "//host/image"}) {
            assertThatThrownBy(() -> service.updateCollection(ids[0],
                    new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionDraft(1, "Title", null, image), "admin"))
                    .isInstanceOf(AppException.class);
        }
        assertThatThrownBy(() -> service.updateCollection(ids[0],
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionDraft(1, " ", null, null), "admin"))
                .isInstanceOf(AppException.class);
        assertThatThrownBy(() -> new AdminContentService(new ObjectMapper(), false).updateCollection(ids[0],
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionDraft(1, "Title", null, null), "admin"))
                .isInstanceOf(AppException.class);
        assertThat(service.collectionContent(ids[0]).draft().expectedVersion()).isEqualTo(1);
        assertThat(audits()).isEqualTo(before);
    }

    @Test void wordSetMetadataUsesParentVersionAndRollsBackContentVersionAndAuditTogether() {
        long[] ids = seed(true);
        var word = service.word(ids[1]);
        long setId = service.words(ids[0], null, 0, 20).items().get(0).wordSetId();
        long before = audits();
        var saved = service.updateWordSet(setId,
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(1, "  Unit renamed  ", "  Detail  "), "admin");
        assertThat(saved.collectionId()).isEqualTo(ids[0]);
        assertThat(saved.draft().name()).isEqualTo("Unit renamed");
        assertThat(saved.draft().description()).isEqualTo("Detail");
        assertThat(saved.draft().expectedCollectionVersion()).isEqualTo(2);
        assertThat(service.collection(ids[0]).published()).isFalse();
        assertThat(service.word(ids[1])).isEqualTo(word);
        assertThat(audits()).isEqualTo(before + 1);
        assertThatThrownBy(() -> service.updateWordSet(setId,
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(1, "Stale", null), "admin"))
                .isInstanceOf(AppException.class);
        assertThatThrownBy(() -> tx.executeWithoutResult(status -> {
            service.updateWordSet(setId,
                    new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(2, "Rollback", null), "admin");
            throw new IllegalStateException("rollback");
        })).isInstanceOf(IllegalStateException.class);
        assertThat(service.wordSetContent(setId)).isEqualTo(saved);
        assertThat(service.collection(ids[0]).contentVersion()).isEqualTo(2);
        assertThat(audits()).isEqualTo(before + 1);
        EntityManager em = emf.createEntityManager();
        try {
            WordSetEntity set = em.find(WordSetEntity.class, setId);
            assertThat(set.getDisplayOrder()).isZero();
            assertThat(set.getGroupKey()).isNull();
            assertThat(set.getCefrLevel()).isNull();
            assertThat(set.getCollection().getAccessLevel()).isEqualTo("FREE");
        } finally { em.close(); }
    }

    @Test void wordSetMetadataRejectsParentChangesAndInvalidDraftsWithoutMutation() {
        long[] ids = seed(true);
        long setId = service.words(ids[0], null, 0, 20).items().get(0).wordSetId();
        service.updateCollection(ids[0], new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionDraft(
                1, "Parent changed", null, null), "another-admin");
        long before = audits();
        for (var draft : java.util.List.of(
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(1, "Stale parent", null),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(2, " ", null),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(2, "x".repeat(201), null),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(2, "Valid", "x".repeat(501)))) {
            assertThatThrownBy(() -> service.updateWordSet(setId, draft, "admin")).isInstanceOf(AppException.class);
        }
        assertThat(service.wordSetContent(setId).draft().name()).isEqualTo("Unit");
        assertThat(service.collection(ids[0]).contentVersion()).isEqualTo(2);
        assertThat(audits()).isEqualTo(before);
        assertThatThrownBy(() -> new AdminContentService(new ObjectMapper(), false).updateWordSet(setId,
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(2, "Valid", null), "admin"))
                .isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.updateWordSet(setId,
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(2, "Valid", null), " "))
                .isInstanceOf(AppException.class);
    }

    @Test void deletesOnlyEmptyDraftSetWithParentVersionAndAtomicAudit() {
        long[] ids = seed(false);
        long setId = service.wordSets(ids[0], null, 0, 20).items().getFirst().id();
        long before = audits();
        var deleted = service.deleteEmptyWordSet(setId, 1, "admin-a");
        assertThat(deleted.id()).isEqualTo(setId);
        assertThat(deleted.collectionId()).isEqualTo(ids[0]);
        assertThat(deleted.collectionVersion()).isEqualTo(2);
        assertThat(service.wordSets(ids[0], null, 0, 20).items()).isEmpty();
        assertThat(service.collection(ids[0]).contentVersion()).isEqualTo(2);
        assertThat(audits()).isEqualTo(before + 1);
        EntityManager em = emf.createEntityManager();
        try {
            String payload = em.createQuery("select e.payload from VocabularyOutboxEntity e where e.eventType='VocabularyWordSetDeleted' and e.aggregateId=:id",
                    String.class).setParameter("id", Long.toString(setId)).getSingleResult();
            assertThat(payload).contains("admin-a", "\"beforeVersion\":1", "\"afterVersion\":2");
        } finally { em.close(); }
        assertThatThrownBy(() -> service.deleteEmptyWordSet(setId, 1, "admin-a")).isInstanceOf(AppException.class);
        assertThat(audits()).isEqualTo(before + 1);
    }

    @Test void emptySetDeletionRejectsWordsPublishedParentHistoryStaleInputAndGateWithoutMutation() {
        for (String reason : java.util.List.of("words", "published", "history", "stale", "invalid")) {
            long[] ids = seed("words".equals(reason));
            long setId = service.wordSets(ids[0], null, 0, 20).items().getFirst().id();
            EntityManager em = emf.createEntityManager();
            try {
                em.getTransaction().begin();
                if ("published".equals(reason)) {
                    em.createQuery("update VocabularyCollectionEntity c set c.published=true where c.id=:id")
                            .setParameter("id", ids[0]).executeUpdate();
                }
                if ("history".equals(reason)) {
                    PracticeSessionEntity session = new PracticeSessionEntity();
                    session.setId(java.util.UUID.randomUUID()); session.setUserId("learner");
                    session.setSource("WORD_SET"); session.setSourceId(setId); session.setIntent("SRS");
                    session.setMode("FLASHCARD"); session.setStatus("COMPLETED"); session.setRevision(1);
                    session.setSeed(1); session.setSchedulerVersion("LEGACY_SM2");
                    session.setExpiresAt(java.time.Instant.now()); session.setCreatedAt(java.time.Instant.now());
                    session.setUpdatedAt(java.time.Instant.now()); em.persist(session);
                }
                em.getTransaction().commit();
            } finally { em.close(); }
            long before = audits();
            int version = "stale".equals(reason) ? 2 : "invalid".equals(reason) ? 0 : 1;
            assertThatThrownBy(() -> service.deleteEmptyWordSet(setId, version, "admin-a")).isInstanceOf(AppException.class);
            assertThat(service.wordSetContent(setId).id()).isEqualTo(setId);
            assertThat(service.collection(ids[0]).contentVersion()).isEqualTo(1);
            assertThat(audits()).isEqualTo(before);
        }
        assertThatThrownBy(() -> new AdminContentService(new ObjectMapper(), false).deleteEmptyWordSet(-1, 1, "admin"))
                .isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.deleteEmptyWordSet(-1, 1, " ")).isInstanceOf(AppException.class);
    }

    @Test void emptySetDeletionOuterRollbackRestoresSetParentAndAuditBeforeDeliberateRetry() {
        long[] ids = seed(false);
        long setId = service.wordSets(ids[0], null, 0, 20).items().getFirst().id();
        long before = audits();
        assertThatThrownBy(() -> tx.executeWithoutResult(status -> {
            service.deleteEmptyWordSet(setId, 1, "admin-a");
            throw new IllegalStateException("rollback deletion");
        })).isInstanceOf(IllegalStateException.class);
        assertThat(service.wordSetContent(setId).id()).isEqualTo(setId);
        assertThat(service.collection(ids[0]).contentVersion()).isEqualTo(1);
        assertThat(audits()).isEqualTo(before);
        assertThat(service.deleteEmptyWordSet(setId, 1, "admin-a").collectionVersion()).isEqualTo(2);
        assertThat(audits()).isEqualTo(before + 1);
    }

    @Test void deletesEmptyDraftCollectionAndOnlyItsCategoryLinksWithAtomicAudit() {
        var created = service.createCollection(new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionCreateDraft(
                "Empty draft", null, null, "FREE"), "admin-a");
        EntityManager em = emf.createEntityManager();
        long categoryId;
        try {
            em.getTransaction().begin();
            var category = new com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.VocabularyCategoryEntity();
            ReflectionTestUtils.setField(category, "name", "Shared category"); em.persist(category);
            em.find(VocabularyCollectionEntity.class, created.id()).getCategories().add(category);
            categoryId = category.getId(); em.getTransaction().commit();
        } finally { em.close(); }
        long before = audits();
        var deleted = service.deleteEmptyCollection(created.id(), 1, "admin-b");
        assertThat(deleted.id()).isEqualTo(created.id());
        assertThat(deleted.deletedVersion()).isEqualTo(1);
        assertThatThrownBy(() -> service.collection(created.id())).isInstanceOf(AppException.class);
        em = emf.createEntityManager();
        try {
            assertThat(em.find(com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.VocabularyCategoryEntity.class, categoryId)).isNotNull();
            assertThat(((Number) em.createNativeQuery("select count(*) from vocabulary_set_categories where vocabulary_set_id=:id")
                    .setParameter("id", created.id()).getSingleResult()).longValue()).isZero();
            String payload = em.createQuery("select e.payload from VocabularyOutboxEntity e where e.eventType='VocabularyCollectionDeleted' and e.aggregateId=:id", String.class)
                    .setParameter("id", Long.toString(created.id())).getSingleResult();
            assertThat(payload).contains("admin-b", "\"beforeVersion\":1", "\"afterVersion\":0");
        } finally { em.close(); }
        assertThat(audits()).isEqualTo(before + 1);
        assertThatThrownBy(() -> service.deleteEmptyCollection(created.id(), 1, "admin-b")).isInstanceOf(AppException.class);
        assertThat(audits()).isEqualTo(before + 1);
    }

    @Test void emptyCollectionDeletionRejectsAnyChildSetPublishedStaleInvalidGateAndActor() {
        long[] withEmptySet = seed(false);
        var created = service.createCollection(new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionCreateDraft(
                "Empty draft", null, null, "PREMIUM"), "admin-a");
        long before = audits();
        assertThatThrownBy(() -> service.deleteEmptyCollection(withEmptySet[0], 1, "admin-a")).isInstanceOf(AppException.class);
        for (int version : new int[]{0, -1, 2}) {
            assertThatThrownBy(() -> service.deleteEmptyCollection(created.id(), version, "admin-a")).isInstanceOf(AppException.class);
        }
        assertThatThrownBy(() -> service.deleteEmptyCollection(created.id(), 1, " ")).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> new AdminContentService(new ObjectMapper(), false).deleteEmptyCollection(created.id(), 1, "admin-a"))
                .isInstanceOf(AppException.class);
        EntityManager em = emf.createEntityManager();
        try {
            em.getTransaction().begin();
            em.createQuery("update VocabularyCollectionEntity c set c.published=true where c.id=:id")
                    .setParameter("id", created.id()).executeUpdate(); em.getTransaction().commit();
        } finally { em.close(); }
        assertThatThrownBy(() -> service.deleteEmptyCollection(created.id(), 1, "admin-a")).isInstanceOf(AppException.class);
        assertThat(service.collection(created.id()).contentVersion()).isEqualTo(1);
        assertThat(service.wordSets(withEmptySet[0], null, 0, 20).totalElements()).isEqualTo(1);
        assertThat(audits()).isEqualTo(before);
    }

    @Test void emptyCollectionDeletionRollbackRestoresCollectionCategoryLinksAndAudit() {
        var created = service.createCollection(new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionCreateDraft(
                "Rollback draft", null, null, "FREE"), "admin-a");
        EntityManager em = emf.createEntityManager();
        try {
            em.getTransaction().begin();
            var category = new com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.VocabularyCategoryEntity();
            ReflectionTestUtils.setField(category, "name", "Retained category"); em.persist(category);
            em.find(VocabularyCollectionEntity.class, created.id()).getCategories().add(category);
            em.getTransaction().commit();
        } finally { em.close(); }
        long before = audits();
        assertThatThrownBy(() -> tx.executeWithoutResult(status -> {
            service.deleteEmptyCollection(created.id(), 1, "admin-a"); throw new IllegalStateException("rollback deletion");
        })).isInstanceOf(IllegalStateException.class);
        assertThat(service.collection(created.id()).contentVersion()).isEqualTo(1);
        em = emf.createEntityManager();
        try { assertThat(em.find(VocabularyCollectionEntity.class, created.id()).getCategories()).hasSize(1); }
        finally { em.close(); }
        assertThat(audits()).isEqualTo(before);
        service.deleteEmptyCollection(created.id(), 1, "admin-a");
        assertThat(audits()).isEqualTo(before + 1);
    }

    @Test void movesAdjacentWordSetsWithoutChangingMembershipGroupingOrWordHistory() {
        long[] ids = seed(true);
        var second = service.createWordSet(ids[0], new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(
                1, "Second", "Details"), "admin-a");
        EntityManager em = emf.createEntityManager();
        long firstId;
        try {
            em.getTransaction().begin();
            firstId = em.find(WordEntity.class, ids[1]).getWordSet().getId();
            em.createQuery("update WordSetEntity s set s.groupKey='topic', s.groupLabel='Topic', s.groupSortOrder=4, s.cefrLevel='A2' where s.id=:id")
                    .setParameter("id", firstId).executeUpdate();
            em.getTransaction().commit();
        } finally { em.close(); }
        long before = audits();
        var moved = service.moveWordSet(firstId, 2, "DOWN", "admin-b");
        assertThat(moved.id()).isEqualTo(firstId); assertThat(moved.collectionId()).isEqualTo(ids[0]);
        assertThat(moved.collectionVersion()).isEqualTo(3); assertThat(moved.displayOrder()).isEqualTo(1);
        assertThat(service.wordSets(ids[0], null, 0, 20).items()).extracting(AdminContentService.WordSetRow::id)
                .containsExactly(second.id(), firstId);
        em = emf.createEntityManager();
        try {
            var first = em.find(WordSetEntity.class, firstId);
            assertThat(first.getGroupKey()).isEqualTo("topic"); assertThat(first.getGroupLabel()).isEqualTo("Topic");
            assertThat(first.getGroupSortOrder()).isEqualTo(4); assertThat(first.getCefrLevel()).isEqualTo("A2");
            var word = em.find(WordEntity.class, ids[1]);
            assertThat(word.getWordSet().getId()).isEqualTo(firstId); assertThat(word.getContentVersion()).isEqualTo(1);
            String payload = em.createQuery("select e.payload from VocabularyOutboxEntity e where e.eventType='VocabularyWordSetReordered' and e.aggregateId=:id", String.class)
                    .setParameter("id", Long.toString(firstId)).getSingleResult();
            assertThat(payload).contains("admin-b", "\"beforeVersion\":2", "\"afterVersion\":3");
        } finally { em.close(); }
        assertThat(audits()).isEqualTo(before + 1);
        var restored = service.moveWordSet(firstId, 3, "UP", "admin-b");
        assertThat(restored.displayOrder()).isZero(); assertThat(restored.collectionVersion()).isEqualTo(4);
        assertThat(service.wordSets(ids[0], null, 0, 20).items()).extracting(AdminContentService.WordSetRow::id)
                .containsExactly(firstId, second.id());
    }

    @Test void adjacentOrderingRejectsStaleBoundaryInvalidGateAndActorWithoutMutation() {
        long[] ids = seed(false);
        long firstId = service.wordSets(ids[0], null, 0, 20).items().getFirst().id();
        long before = audits();
        for (String direction : new String[]{"UP", "DOWN", "up", "", "SIDE"}) {
            assertThatThrownBy(() -> service.moveWordSet(firstId, 1, direction, "admin-a")).isInstanceOf(AppException.class);
        }
        assertThatThrownBy(() -> service.moveWordSet(firstId, 1, null, "admin-a")).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.moveWordSet(firstId, 0, "UP", "admin-a")).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.moveWordSet(firstId, 2, "UP", "admin-a")).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.moveWordSet(firstId, 1, "UP", " ")).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> new AdminContentService(new ObjectMapper(), false).moveWordSet(firstId, 1, "UP", "admin-a"))
                .isInstanceOf(AppException.class);
        assertThat(service.collection(ids[0]).contentVersion()).isEqualTo(1); assertThat(audits()).isEqualTo(before);
        assertThat(service.wordSets(ids[0], null, 0, 20).items().getFirst().displayOrder()).isZero();
    }

    @Test void adjacentOrderingUsesFreeTemporarySlotWithExtremeOrdersAndRollsBackAuditAndPositions() {
        long[] ids = seed(false);
        var second = service.createWordSet(ids[0], new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(
                1, "Extreme", null), "admin-a");
        long firstId = service.wordSets(ids[0], null, 0, 20).items().getFirst().id();
        EntityManager em = emf.createEntityManager();
        try {
            em.getTransaction().begin();
            em.createQuery("update WordSetEntity s set s.displayOrder=:position where s.id=:id")
                    .setParameter("position", Integer.MIN_VALUE).setParameter("id", firstId).executeUpdate();
            em.createQuery("update WordSetEntity s set s.displayOrder=:position where s.id=:id")
                    .setParameter("position", Integer.MAX_VALUE).setParameter("id", second.id()).executeUpdate();
            em.getTransaction().commit();
        } finally { em.close(); }
        long before = audits();
        assertThatThrownBy(() -> tx.executeWithoutResult(status -> {
            service.moveWordSet(firstId, 2, "DOWN", "admin-a"); throw new IllegalStateException("rollback ordering");
        })).isInstanceOf(IllegalStateException.class);
        var rows = service.wordSets(ids[0], null, 0, 20).items();
        assertThat(rows).extracting(AdminContentService.WordSetRow::id).containsExactly(firstId, second.id());
        assertThat(rows).extracting(AdminContentService.WordSetRow::displayOrder).containsExactly(Integer.MIN_VALUE, Integer.MAX_VALUE);
        assertThat(service.collection(ids[0]).contentVersion()).isEqualTo(2); assertThat(audits()).isEqualTo(before);
        service.moveWordSet(firstId, 2, "DOWN", "admin-a");
        rows = service.wordSets(ids[0], null, 0, 20).items();
        assertThat(rows).extracting(AdminContentService.WordSetRow::id).containsExactly(second.id(), firstId);
        assertThat(rows).extracting(AdminContentService.WordSetRow::displayOrder).containsExactly(Integer.MIN_VALUE, Integer.MAX_VALUE);
        assertThat(audits()).isEqualTo(before + 1);
    }

    @Test void wordSetLevelReplacementPreservesGroupingPositionMembershipAndWordVersion() {
        long[] ids = seed(true);
        long setId = service.words(ids[0], null, 0, 20).items().getFirst().wordSetId();
        var word = service.word(ids[1]);
        tx.executeWithoutResult(status -> {
            EntityManager em = org.springframework.orm.jpa.EntityManagerFactoryUtils.getTransactionalEntityManager(emf);
            em.createQuery("update WordSetEntity s set s.groupKey='topic', s.groupLabel='Topic', s.groupSortOrder=7 where s.id=:id")
                    .setParameter("id", setId).executeUpdate();
        });
        long before = audits();
        var saved = service.updateWordSetLevel(setId,
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetLevelDraft(1, " B2 "), "admin-a");
        assertThat(saved.id()).isEqualTo(setId); assertThat(saved.collectionId()).isEqualTo(ids[0]);
        assertThat(saved.draft().expectedCollectionVersion()).isEqualTo(2);
        assertThat(saved.draft().cefrLevel()).isEqualTo("B2");
        assertThat(service.wordSetLevel(setId)).isEqualTo(saved);
        assertThat(service.word(ids[1])).isEqualTo(word);
        EntityManager em = emf.createEntityManager();
        try {
            var row = em.find(WordSetEntity.class, setId);
            assertThat(row.getName()).isEqualTo("Unit"); assertThat(row.getDisplayOrder()).isZero();
            assertThat(row.getGroupKey()).isEqualTo("topic"); assertThat(row.getGroupLabel()).isEqualTo("Topic");
            assertThat(row.getGroupSortOrder()).isEqualTo(7); assertThat(row.getUpdatedAt()).isNotNull();
            String payload = em.createQuery("select e.payload from VocabularyOutboxEntity e where e.eventType='VocabularyWordSetLevelEdited' and e.aggregateId=:id", String.class)
                    .setParameter("id", Long.toString(setId)).getSingleResult();
            assertThat(payload).contains("admin-a", "\"beforeVersion\":1", "\"afterVersion\":2");
        } finally { em.close(); }
        var cleared = service.updateWordSetLevel(setId,
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetLevelDraft(2, " "), "admin-a");
        assertThat(cleared.draft().cefrLevel()).isNull();
        assertThat(cleared.draft().expectedCollectionVersion()).isEqualTo(3);
        assertThat(audits()).isEqualTo(before + 2);
    }

    @Test void wordSetLevelRejectsInvalidStaleMissingGateAndActorWithoutMutation() {
        long[] ids = seed(false);
        long setId = service.wordSets(ids[0], null, 0, 20).items().getFirst().id();
        var original = service.wordSetLevel(setId); long before = audits();
        for (var draft : java.util.List.of(
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetLevelDraft(null, "A1"),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetLevelDraft(0, "A1"),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetLevelDraft(Integer.MAX_VALUE, "A1"),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetLevelDraft(1, "b2"),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetLevelDraft(1, "C3"),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetLevelDraft(2, "A1"))) {
            assertThatThrownBy(() -> service.updateWordSetLevel(setId, draft, "admin")).isInstanceOf(AppException.class);
        }
        var valid = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetLevelDraft(1, "A1");
        assertThatThrownBy(() -> service.updateWordSetLevel(setId, null, "admin")).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.updateWordSetLevel(setId, valid, " ")).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.updateWordSetLevel(Long.MAX_VALUE, valid, "admin")).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> new AdminContentService(new ObjectMapper(), false).updateWordSetLevel(setId, valid, "admin"))
                .isInstanceOf(AppException.class);
        assertThat(service.wordSetLevel(setId)).isEqualTo(original); assertThat(audits()).isEqualTo(before);
    }

    @Test void wordSetLevelOuterRollbackRestoresLevelParentVersionAndAuditBeforeRetry() {
        long[] ids = seed(false);
        long setId = service.wordSets(ids[0], null, 0, 20).items().getFirst().id();
        var original = service.wordSetLevel(setId); long before = audits();
        var draft = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetLevelDraft(1, "C1");
        assertThatThrownBy(() -> tx.executeWithoutResult(status -> {
            service.updateWordSetLevel(setId, draft, "admin"); throw new IllegalStateException("rollback level");
        })).isInstanceOf(IllegalStateException.class).hasMessage("rollback level");
        assertThat(service.wordSetLevel(setId)).isEqualTo(original); assertThat(audits()).isEqualTo(before);
        assertThat(service.updateWordSetLevel(setId, draft, "admin").draft().cefrLevel()).isEqualTo("C1");
        assertThat(service.collection(ids[0]).contentVersion()).isEqualTo(2); assertThat(audits()).isEqualTo(before + 1);
    }

    @Test void explicitGroupingAndAutomaticResetPreserveLevelOrderWordsAndAudit() {
        long[] ids = seed(true);
        long setId = service.words(ids[0], null, 0, 20).items().getFirst().wordSetId();
        service.updateWordSetLevel(setId,
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetLevelDraft(1, "B1"), "admin");
        var word = service.word(ids[1]); long before = audits();
        var saved = service.updateWordSetGroup(setId,
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(2, " food ", " Food ", 7), "admin-a");
        assertThat(saved.id()).isEqualTo(setId); assertThat(saved.collectionId()).isEqualTo(ids[0]);
        assertThat(saved.draft().expectedCollectionVersion()).isEqualTo(3);
        assertThat(saved.draft().groupKey()).isEqualTo("food"); assertThat(saved.draft().groupLabel()).isEqualTo("Food");
        assertThat(saved.draft().groupSortOrder()).isEqualTo(7); assertThat(service.wordSetGroup(setId)).isEqualTo(saved);
        EntityManager em = emf.createEntityManager();
        try {
            var row = em.find(WordSetEntity.class, setId);
            assertThat(row.getCefrLevel()).isEqualTo("B1"); assertThat(row.getDisplayOrder()).isZero();
            assertThat(row.getName()).isEqualTo("Unit"); assertThat(row.getUpdatedAt()).isNotNull();
            String payload = em.createQuery("select e.payload from VocabularyOutboxEntity e where e.eventType='VocabularyWordSetGroupEdited' and e.aggregateId=:id", String.class)
                    .setParameter("id", Long.toString(setId)).getSingleResult();
            assertThat(payload).contains("admin-a", "\"beforeVersion\":2", "\"afterVersion\":3");
        } finally { em.close(); }
        var automatic = service.updateWordSetGroup(setId,
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(3, null, null, null), "admin");
        assertThat(automatic.draft().groupKey()).isNull(); assertThat(automatic.draft().groupLabel()).isNull();
        assertThat(automatic.draft().groupSortOrder()).isNull(); assertThat(automatic.draft().expectedCollectionVersion()).isEqualTo(4);
        assertThat(service.wordSetLevel(setId).draft().cefrLevel()).isEqualTo("B1");
        assertThat(service.word(ids[1])).isEqualTo(word); assertThat(audits()).isEqualTo(before + 2);
    }

    @Test void groupingRejectsInvalidStaleMissingGateAndActorWithoutMutation() {
        long[] ids = seed(false);
        long setId = service.wordSets(ids[0], null, 0, 20).items().getFirst().id();
        var original = service.wordSetGroup(setId); long before = audits();
        for (var draft : java.util.List.of(
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(null, null, null, null),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(0, null, null, null),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(Integer.MAX_VALUE, null, null, null),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(2, "food", "Food", 1),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(1, null, "Orphan", null),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(1, null, null, 1),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(1, "food", null, null),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(1, "x".repeat(81), "Food", null),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(1, "food", "x".repeat(121), null),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(1, "\u2003", "Food", null),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(1, "food", "\u2003", null),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(1, "missing", "Reserved", null),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(1, "cefr:B1", "Reserved", null),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(1, "topic:food", "Reserved", null))) {
            assertThatThrownBy(() -> service.updateWordSetGroup(setId, draft, "admin")).isInstanceOf(AppException.class);
        }
        var valid = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(1, "food", "Food", null);
        assertThatThrownBy(() -> service.updateWordSetGroup(setId, null, "admin")).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.updateWordSetGroup(setId, valid, " ")).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.updateWordSetGroup(Long.MAX_VALUE, valid, "admin")).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> new AdminContentService(new ObjectMapper(), false).updateWordSetGroup(setId, valid, "admin"))
                .isInstanceOf(AppException.class);
        assertThat(service.wordSetGroup(setId)).isEqualTo(original); assertThat(audits()).isEqualTo(before);
    }

    @Test void groupingRequiresSiblingConsistencyAndRollsBackAssignmentVersionAndAudit() {
        long[] ids = seed(false);
        long first = service.wordSets(ids[0], null, 0, 20).items().getFirst().id();
        var second = service.createWordSet(ids[0], new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(
                1, "Second", null), "admin");
        service.updateWordSetGroup(first,
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(2, "food", "Food", -5), "admin");
        long before = audits(); var original = service.wordSetGroup(second.id());
        for (var draft : java.util.List.of(
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(3, "food", "Other label", -5),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(3, "food", "Food", null),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(3, "food", "Food", 10))) {
            assertThatThrownBy(() -> service.updateWordSetGroup(second.id(), draft, "admin")).isInstanceOf(AppException.class);
        }
        var valid = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(3, "food", "Food", -5);
        assertThatThrownBy(() -> tx.executeWithoutResult(status -> {
            service.updateWordSetGroup(second.id(), valid, "admin"); throw new IllegalStateException("rollback group");
        })).isInstanceOf(IllegalStateException.class).hasMessage("rollback group");
        assertThat(service.wordSetGroup(second.id())).isEqualTo(original); assertThat(audits()).isEqualTo(before);
        assertThat(service.updateWordSetGroup(second.id(), valid, "admin").draft().expectedCollectionVersion()).isEqualTo(4);
        assertThat(audits()).isEqualTo(before + 1);
        assertThat(service.wordSetGroup(first).draft().groupKey()).isEqualTo("food");
    }

    @Test void importPreviewWarnsAndAtomicAppendPreservesExistingWordAndParentStructure() {
        long[] ids = seed(true);
        long set = service.wordSets(ids[0], null, 0, 20).items().getFirst().id();
        var original = service.word(ids[1]); var structure = service.wordSetGroup(set); long before = audits();
        var rows = java.util.List.of(
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft.Row("  ＡＰＰＬＥ  ", "other meaning"),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft.Row("Banana", " chuối "),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft.Row("banana", "yellow fruit"));
        var input = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft(1, rows, false);
        var preview = service.previewWordImport(set, input, "admin");
        assertThat(preview.collectionVersion()).isEqualTo(1); assertThat(preview.rows()).hasSize(3);
        assertThat(preview.rows().get(0).existingSpelling()).isTrue();
        assertThat(preview.rows().get(1).repeatedSpelling()).isTrue();
        assertThat(preview.rows().get(2).repeatedSpelling()).isTrue();
        assertThat(preview.rows().get(1).row().meaning()).isEqualTo("chuối");
        assertThat(audits()).isEqualTo(before);
        assertThatThrownBy(() -> service.importWords(set, input, "admin")).isInstanceOf(AppException.class);
        assertThat(service.words(ids[0], null, 0, 20).totalElements()).isEqualTo(1);
        var saved = service.importWords(set,
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft(1, rows, true), "admin");
        assertThat(saved.wordIds()).hasSize(3).doesNotHaveDuplicates();
        assertThat(saved.collectionVersion()).isEqualTo(2); assertThat(saved.wordSetId()).isEqualTo(set);
        assertThat(service.word(ids[1])).isEqualTo(original);
        assertThat(service.wordSetGroup(set).draft().groupKey()).isEqualTo(structure.draft().groupKey());
        assertThat(service.words(ids[0], null, 0, 20).totalElements()).isEqualTo(4);
        for (long id : saved.wordIds()) {
            var word = service.word(id); assertThat(word.draft().expectedVersion()).isEqualTo(1);
            assertThat(word.draft().audioUrl()).isNull(); assertThat(word.collectionId()).isEqualTo(ids[0]);
        }
        assertThat(audits()).isEqualTo(before + 4);
        assertThatThrownBy(() -> service.importWords(set, input, "admin")).isInstanceOf(AppException.class);
        assertThat(audits()).isEqualTo(before + 4);
    }

    @Test void importRejectsWholeInvalidBatchStaleVersionGateAndActorWithoutMutation() {
        long[] ids = seed(false); long set = service.wordSets(ids[0], null, 0, 20).items().getFirst().id();
        long before = audits();
        var row = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft.Row("apple", "fruit");
        for (var bad : java.util.List.of(
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft(null, java.util.List.of(row), true),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft(0, java.util.List.of(row), true),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft(Integer.MAX_VALUE, java.util.List.of(row), true),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft(2, java.util.List.of(row), true),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft(1, null, true),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft(1, java.util.List.of(), true),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft(1, java.util.Collections.nCopies(101, row), true),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft(1, java.util.Arrays.asList(row, null), true),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft(1, java.util.List.of(row,
                        new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft.Row("\u2003", "fruit")), true),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft(1, java.util.List.of(row,
                        new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft.Row("pear", "x".repeat(256))), true))) {
            assertThatThrownBy(() -> service.previewWordImport(set, bad, "admin")).isInstanceOf(AppException.class);
            assertThatThrownBy(() -> service.importWords(set, bad, "admin")).isInstanceOf(AppException.class);
        }
        var valid = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft(1, java.util.List.of(row), false);
        assertThatThrownBy(() -> service.importWords(set, null, "admin")).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.importWords(set, valid, " ")).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.previewWordImport(set, valid, " ")).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.importWords(Long.MAX_VALUE, valid, "admin")).isInstanceOf(AppException.class);
        var disabled = new AdminContentService(new ObjectMapper(), false);
        assertThatThrownBy(() -> disabled.importWords(set, valid, "admin")).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> disabled.previewWordImport(set, valid, "admin")).isInstanceOf(AppException.class);
        assertThat(service.collection(ids[0]).contentVersion()).isEqualTo(1);
        assertThat(service.words(ids[0], null, 0, 20).totalElements()).isZero(); assertThat(audits()).isEqualTo(before);
    }

    @Test void importOuterRollbackRestoresAllRowsVersionAndAuditBeforeDeliberateRetry() {
        long[] ids = seed(false); long set = service.wordSets(ids[0], null, 0, 20).items().getFirst().id();
        long before = audits();
        var input = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft(1, java.util.List.of(
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft.Row("apple", "fruit"),
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft.Row("pear", "fruit")), false);
        assertThatThrownBy(() -> tx.executeWithoutResult(status -> {
            assertThat(service.importWords(set, input, "admin").wordIds()).hasSize(2);
            throw new IllegalStateException("rollback import");
        })).isInstanceOf(IllegalStateException.class).hasMessage("rollback import");
        assertThat(service.words(ids[0], null, 0, 20).totalElements()).isZero();
        assertThat(service.collection(ids[0]).contentVersion()).isEqualTo(1); assertThat(audits()).isEqualTo(before);
        assertThat(service.importWords(set, input, "admin").collectionVersion()).isEqualTo(2);
        assertThat(service.words(ids[0], null, 0, 20).totalElements()).isEqualTo(2); assertThat(audits()).isEqualTo(before + 3);
    }

    private static long audits() {
        EntityManager em = emf.createEntityManager();
        try { return em.createQuery("select count(e) from VocabularyOutboxEntity e", Long.class).getSingleResult(); }
        finally { em.close(); }
    }

    private static long[] seed(boolean withWord) {
        EntityManager em = emf.createEntityManager();
        try {
            em.getTransaction().begin();
            VocabularyCollectionEntity collection = new VocabularyCollectionEntity();
            ReflectionTestUtils.setField(collection, "name", "Draft collection");
            ReflectionTestUtils.setField(collection, "accessLevel", "FREE");
            ReflectionTestUtils.setField(collection, "contentVersion", 1);
            em.persist(collection);
            WordSetEntity set = new WordSetEntity();
            ReflectionTestUtils.setField(set, "name", "Unit");
            ReflectionTestUtils.setField(set, "collection", collection);
            em.persist(set);
            WordEntity word = new WordEntity();
            if (withWord) {
                ReflectionTestUtils.setField(word, "word", "apple");
                ReflectionTestUtils.setField(word, "meaning", "fruit");
                ReflectionTestUtils.setField(word, "wordSet", set);
                ReflectionTestUtils.setField(word, "contentVersion", 1);
                em.persist(word);
            }
            em.getTransaction().commit();
            return new long[]{collection.getId(), withWord ? word.getId() : 0};
        } finally { em.close(); }
    }

    private static AdminContentDraft draftWithExample(int version, String word, String meaning, String example) {
        return new AdminContentDraft(version, word, meaning, null, example, null, null, null, null,
                null, null, null, null, null, null, null);
    }

    private static AdminContentDraft draft(int version, String word, String meaning, String audio) {
        return new AdminContentDraft(version, word, meaning, null, null, audio, null, null, null,
                null, null, null, null, null, null, null);
    }
}
