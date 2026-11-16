package com.example.tnenglish.vocabularyservice.learning.infrastructure.jpa;

import com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.ProgressJpaRepository;
import com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.UserVocabularyProgressEntity;
import jakarta.persistence.EntityManager;
import jakarta.persistence.EntityManagerFactory;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.springframework.context.annotation.AnnotationConfigApplicationContext;
import org.springframework.data.jpa.repository.support.JpaRepositoryFactory;

import java.time.Instant;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;

/** Kiểm tra JPQL production trên H2; không chứng minh dialect/khóa SQL Server. */
class ProgressDueCountContractTest {
    private static final Instant CUTOFF = Instant.parse("2026-11-14T17:00:00Z");
    private static AnnotationConfigApplicationContext context;
    private static EntityManagerFactory emf;

    @BeforeAll
    static void start() {
        context = new AnnotationConfigApplicationContext(JpaLearningPersistenceContractTest.SmokeJpa.class);
        emf = context.getBean(EntityManagerFactory.class);
    }

    @AfterAll
    static void stop() {
        if (context != null) context.close();
    }

    @Test
    void masteredWordsRemainDueWhenTheirReviewDateArrives() {
        EntityManager em = emf.createEntityManager();
        try {
            String user = UUID.randomUUID().toString();
            seed(em, user, "MASTERED", CUTOFF.minusSeconds(1));
            assertThat(repository(em).countDue(user, CUTOFF)).isEqualTo(1);
        } finally {
            em.close();
        }
    }

    @Test
    void newWordsAreNotDueEvenIfTheyHaveAReviewTimestamp() {
        EntityManager em = emf.createEntityManager();
        try {
            String user = UUID.randomUUID().toString();
            seed(em, user, "NEW", CUTOFF.minusSeconds(1));
            assertThat(repository(em).countDue(user, CUTOFF)).isZero();
        } finally {
            em.close();
        }
    }

    @Test
    void cutoffIsExclusiveAndCountsOnlyTheRequestedUserWithASchedule() {
        EntityManager em = emf.createEntityManager();
        try {
            String user = UUID.randomUUID().toString();
            seed(em, user, "LEARNING", CUTOFF.minusSeconds(1));
            seed(em, user, "REVIEWING", CUTOFF);
            seed(em, user, "REVIEWING", CUTOFF.plusSeconds(1));
            seed(em, user, "LEARNING", null);
            seed(em, UUID.randomUUID().toString(), "REVIEWING", CUTOFF.minusSeconds(1));
            assertThat(repository(em).countDue(user, CUTOFF)).isEqualTo(1);
        } finally {
            em.close();
        }
    }

    private static ProgressJpaRepository repository(EntityManager em) {
        return new JpaRepositoryFactory(em).getRepository(ProgressJpaRepository.class);
    }

    private static void seed(EntityManager em, String user, String status, Instant nextReviewAt) {
        UserVocabularyProgressEntity row = new UserVocabularyProgressEntity();
        row.setUserId(user);
        row.setVocabularyId(Math.abs(UUID.randomUUID().getMostSignificantBits()));
        row.setStatus(status);
        row.setEaseFactor(2.5);
        row.setIntervalDays(1);
        row.setRepetitions(1);
        row.setNextReviewAt(nextReviewAt);
        em.getTransaction().begin();
        em.persist(row);
        em.getTransaction().commit();
    }
}
