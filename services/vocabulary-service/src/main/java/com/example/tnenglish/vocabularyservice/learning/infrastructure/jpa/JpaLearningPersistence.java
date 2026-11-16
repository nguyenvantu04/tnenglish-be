package com.example.tnenglish.vocabularyservice.learning.infrastructure.jpa;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.VocabularyCollectionEntity;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import com.example.tnenglish.vocabularyservice.learning.application.EligibleWordSource.WordAccess;
import com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.UserVocabularyProgressEntity;
import com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.VocabularyOutboxEntity;
import com.example.tnenglish.vocabularyservice.integration.events.ReviewAcceptedEventV1;
import com.example.tnenglish.vocabularyservice.learning.application.LearningPersistence;
import com.example.tnenglish.vocabularyservice.learning.domain.LegacySm2Scheduler;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.ProgressState;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.SessionItem;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.SessionState;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.persistence.EntityManager;
import jakarta.persistence.LockModeType;
import jakarta.persistence.PersistenceContext;
import jakarta.persistence.PersistenceException;
import org.hibernate.exception.ConstraintViolationException;
import org.springframework.context.annotation.Profile;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.HashMap;
import java.util.ArrayList;
import java.util.Optional;
import java.util.UUID;

/**
 * Một transaction local cho session, progress, review log và outbox.
 * Không publish Rabbit ở checkpoint này. Không đụng database api.
 */
@Component
@Profile("!test")
public class JpaLearningPersistence implements LearningPersistence {
    @PersistenceContext
    private EntityManager em;
    private final ObjectMapper objectMapper;

    public JpaLearningPersistence(ObjectMapper objectMapper) {
        this.objectMapper = objectMapper;
    }

    @Override
    public Optional<StoredSession> findSession(UUID id) {
        PracticeSessionEntity entity = em.find(PracticeSessionEntity.class, id);
        if (entity == null) {
            return Optional.empty();
        }
        List<SessionItemEntity> items = em.createQuery(
                        "select i from SessionItemEntity i where i.sessionId = :id order by i.queuePosition",
                        SessionItemEntity.class)
                .setParameter("id", id)
                .getResultList();
        return Optional.of(new StoredSession(toState(entity), items.stream().map(this::toItem).toList()));
    }

    @Override
    public Optional<StoredReceipt> findReceipt(String userId, UUID clientEventId) {
        List<PracticeEventEntity> rows = em.createQuery(
                        "select e from PracticeEventEntity e where e.userId = :userId and e.clientEventId = :eventId",
                        PracticeEventEntity.class)
                .setParameter("userId", userId)
                .setParameter("eventId", clientEventId)
                .setMaxResults(1)
                .getResultList();
        return rows.stream().findFirst().map(row -> new StoredReceipt(row.getClientEventId(), row.getPayloadHash(), row.getReceipt()));
    }

    @Override
    public List<ProgressState> loadProgress(String userId, List<Long> vocabularyIds) {
        if (vocabularyIds.isEmpty()) {
            return List.of();
        }
        return em.createQuery(
                        "select p from UserVocabularyProgressEntity p where p.userId = :userId and p.vocabularyId in :ids",
                        UserVocabularyProgressEntity.class)
                .setParameter("userId", userId)
                .setParameter("ids", vocabularyIds)
                .getResultList()
                .stream()
                .map(this::toProgress)
                .toList();
    }

    @Override
    @Transactional
    public <T> T write(Instant acceptedAt, java.util.function.Function<WriteView, T> work) {
        return work.apply(new WriteView() {
            private boolean catalogLocked;

            @Override
            public Map<Long, WordAccess> lockCreateCatalog(String source, Long sourceId, List<Long> vocabularyIds) {
                if (catalogLocked) throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
                catalogLocked = true;
                return lockCatalog(source, sourceId, vocabularyIds);
            }

            @Override
            public Optional<StoredSession> findSession(UUID id) {
                return JpaLearningPersistence.this.findSession(id);
            }

            @Override
            public Optional<StoredReceipt> findReceipt(String userId, UUID clientEventId) {
                return JpaLearningPersistence.this.findReceipt(userId, clientEventId);
            }

            @Override
            public List<ProgressState> loadProgress(String userId, List<Long> vocabularyIds) {
                return JpaLearningPersistence.this.loadProgress(userId, vocabularyIds);
            }

            @Override
            public StoredSession lockSession(UUID id) {
                PracticeSessionEntity entity = em.find(PracticeSessionEntity.class, id, LockModeType.PESSIMISTIC_WRITE);
                if (entity == null) {
                    throw new UniqueProgressException();
                }
                return new StoredSession(toState(entity), itemsOf(id));
            }

            @Override
            public ProgressState lockProgress(String userId, long vocabularyId) {
                List<UserVocabularyProgressEntity> rows = em.createQuery(
                                "select p from UserVocabularyProgressEntity p where p.userId = :userId and p.vocabularyId = :id",
                                UserVocabularyProgressEntity.class)
                        .setParameter("userId", userId)
                        .setParameter("id", vocabularyId)
                        .setLockMode(LockModeType.PESSIMISTIC_WRITE)
                        .setMaxResults(1)
                        .getResultList();
                return rows.stream().findFirst().map(JpaLearningPersistence.this::toProgress)
                        .orElse(ProgressState.fresh().withVocabularyId(vocabularyId));
            }

            @Override
            public void save(CommitBatch batch) {
                commit(batch);
            }
        });
    }

    /** Parent-first coordination for participating admin writers, held by the surrounding write transaction. */
    private Map<Long, WordAccess> lockCatalog(String source, Long sourceId, List<Long> ids) {
        if (ids == null || ids.isEmpty() || ids.size() > 50
                || ids.stream().anyMatch(id -> id == null || id <= 0)
                || (!"WORD_SET".equals(source) && !"DAILY_DUE".equals(source))
                || ("WORD_SET".equals(source) && (sourceId == null || sourceId <= 0))
                || ("DAILY_DUE".equals(source) && sourceId != null)) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        List<Long> distinct = ids.stream().distinct().sorted().toList();
        List<Object[]> before = catalogRows(distinct);
        if (before.size() != distinct.size()) throw new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND);
        Map<Long, List<Long>> membership = new HashMap<>();
        List<Long> parents = new ArrayList<>();
        for (Object[] row : before) {
            long word = (Long) row[0]; long set = (Long) row[1]; long parent = (Long) row[2];
            if ("WORD_SET".equals(source) && set != sourceId.longValue()) {
                throw new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND);
            }
            membership.put(word, List.of(set, parent)); parents.add(parent);
        }
        // Never acquire newly discovered parents after this ordered lock set has been taken.
        for (long parentId : parents.stream().distinct().sorted().toList()) {
            VocabularyCollectionEntity parent = em.find(VocabularyCollectionEntity.class, parentId, LockModeType.PESSIMISTIC_WRITE);
            if (parent == null) throw new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND);
            em.refresh(parent, LockModeType.PESSIMISTIC_WRITE);
        }
        List<Object[]> after = catalogRows(distinct);
        if (after.size() != distinct.size()) throw new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND);
        Map<Long, WordAccess> result = new HashMap<>();
        for (Object[] row : after) {
            long word = (Long) row[0];
            if (!List.of((Long) row[1], (Long) row[2]).equals(membership.get(word))) {
                throw new AppException(VocabularyErrorCode.REVISION_CONFLICT);
            }
            result.put(word, new WordAccess(true, (Boolean) row[3], "PREMIUM".equals(row[4])));
        }
        return Map.copyOf(result);
    }

    /** Scalar projection avoids trusting entity associations cached before a catalog lock. */
    private List<Object[]> catalogRows(List<Long> ids) {
        return em.createQuery("select w.id, s.id, c.id, c.published, c.accessLevel from WordEntity w "
                        + "join w.wordSet s join s.collection c where w.id in :ids order by w.id", Object[].class)
                .setParameter("ids", ids).getResultList();
    }

    @Override
    @Transactional(readOnly = true)
    public <T> T read(java.util.function.Function<ReadView, T> work) {
        return work.apply(new ReadView() {
            @Override
            public Optional<StoredSession> findSession(UUID id) {
                return JpaLearningPersistence.this.findSession(id);
            }

            @Override
            public Optional<StoredReceipt> findReceipt(String userId, UUID clientEventId) {
                return JpaLearningPersistence.this.findReceipt(userId, clientEventId);
            }

            @Override
            public List<ProgressState> loadProgress(String userId, List<Long> vocabularyIds) {
                return JpaLearningPersistence.this.loadProgress(userId, vocabularyIds);
            }
        });
    }

    @Override
    @Transactional
    public void commit(CommitBatch batch) {
        Instant now = batch.acceptedAt();
        em.merge(toEntity(batch.session(), now));
        for (SessionItem item : batch.items()) {
            em.merge(toEntity(item));
        }
        if (batch.progressWrite() != null) {
            saveProgress(batch.session().userId(), batch.progressWrite(), now);
        }
        if (batch.review() != null) {
            em.persist(toLog(batch.session(), batch.receipt().clientEventId(), batch.review(), now));
        }
        if (batch.emitReviewEvent() && batch.review() != null) {
            em.persist(toOutbox(batch, now));
        }
        PracticeEventEntity event = new PracticeEventEntity();
        event.setClientEventId(batch.receipt().clientEventId());
        event.setUserId(batch.session().userId());
        event.setSessionId(batch.session().id());
        event.setPayloadHash(batch.receipt().payloadHash());
        event.setKind(batch.review() == null ? "SESSION" : "RATE");
        event.setReceipt(batch.receipt().receiptJson());
        event.setAcceptedAt(now);
        try {
            em.persist(event);
            em.flush();
        } catch (DataIntegrityViolationException | PersistenceException ex) {
            if (matchesConstraint(ex, "UK_vpe_user_event")) {
                throw new DuplicateReceiptException();
            }
            throw ex;
        }
    }

    /**
     * Khóa bi quan rồi cập nhật entity managed. Không sửa revision trước JPQL CAS:
     * AUTO flush sẽ làm WHERE revision cũ không khớp với chính dòng đang giữ.
     * Chỉ dịch vi phạm unique user+từ; lỗi persistence khác phải nổi lên.
     */
    private void saveProgress(String userId, ProgressState progress, Instant now) {
        List<UserVocabularyProgressEntity> rows = em.createQuery(
                        "select p from UserVocabularyProgressEntity p where p.userId = :userId and p.vocabularyId = :id",
                        UserVocabularyProgressEntity.class)
                .setParameter("userId", userId)
                .setParameter("id", progress.vocabularyId())
                .setLockMode(LockModeType.PESSIMISTIC_WRITE)
                .setMaxResults(1)
                .getResultList();
        if (rows.isEmpty()) {
            UserVocabularyProgressEntity entity = new UserVocabularyProgressEntity();
            entity.setUserId(userId);
            entity.setVocabularyId(progress.vocabularyId());
            entity.setCreatedAt(now);
            applyProgress(entity, progress, now);
            em.persist(entity);
            flushUniqueProgress();
            return;
        }
        UserVocabularyProgressEntity entity = rows.get(0);
        if (entity.getRevision() != progress.revision() - 1) {
            throw new UniqueProgressException();
        }
        applyProgress(entity, progress, now);
        em.flush();
    }

    private static void applyProgress(UserVocabularyProgressEntity entity, ProgressState progress, Instant now) {
        entity.setEaseFactor(progress.easeFactor());
        entity.setIntervalDays(progress.intervalDays());
        entity.setRepetitions(progress.repetitions());
        entity.setStatus(progress.status());
        entity.setNextReviewAt(progress.nextReviewAt());
        entity.setLastReviewedAt(now);
        entity.setRevision(progress.revision());
        entity.setTotalCorrect(progress.totalCorrect());
        entity.setTotalIncorrect(progress.totalIncorrect());
        entity.setSchedulerVersion(LegacySm2Scheduler.VERSION);
        entity.setUpdatedAt(now);
    }

    private void flushUniqueProgress() {
        try {
            em.flush();
        } catch (DataIntegrityViolationException | PersistenceException ex) {
            if (matchesConstraint(ex, "UK_user_vocabulary")) {
                throw new UniqueProgressException();
            }
            throw ex;
        }
    }

    static boolean matchesConstraint(Throwable ex, String constraint) {
        String needle = constraint.toLowerCase(Locale.ROOT);
        Throwable current = ex;
        for (int guard = 0; current != null && guard < 12; guard++) {
            if (current instanceof ConstraintViolationException violation
                    && violation.getConstraintName() != null
                    && violation.getConstraintName().toLowerCase(Locale.ROOT).contains(needle)) {
                return true;
            }
            String message = current.getMessage();
            if (message != null && message.toLowerCase(Locale.ROOT).contains(needle)) {
                return true;
            }
            current = current.getCause();
        }
        return false;
    }

    private VocabularyOutboxEntity toOutbox(CommitBatch batch, Instant now) {
        VocabularyOutboxEntity entity = new VocabularyOutboxEntity();
        entity.setEventId(batch.receipt().clientEventId());
        entity.setEventType(ReviewAcceptedEventV1.TYPE);
        entity.setSchemaVersion(1);
        entity.setAggregateId(batch.session().id().toString());
        entity.setPayload(reviewPayload(batch, now));
        entity.setOccurredAt(now);
        entity.setAttempts(0);
        entity.setCreatedAt(now);
        return entity;
    }

    private String reviewPayload(CommitBatch batch, Instant now) {
        try {
            return objectMapper.writeValueAsString(new ReviewAcceptedEventV1(
                    batch.receipt().clientEventId(),
                    ReviewAcceptedEventV1.TYPE,
                    1,
                    now,
                    batch.session().userId(),
                    batch.session().id().toString(),
                    batch.progressWrite().revision(),
                    new ReviewAcceptedEventV1.Payload(
                            batch.session().id(),
                            batch.review().vocabularyId(),
                            batch.session().intent(),
                            qualityName(batch.review().quality()),
                            "NEW".equals(batch.review().before().status()),
                            LegacySm2Scheduler.VERSION)));
        } catch (Exception ex) {
            throw new IllegalStateException(ex);
        }
    }

    private static String qualityName(int quality) {
        return switch (quality) {
            case 0 -> "AGAIN";
            case 2 -> "HARD";
            case 4 -> "GOOD";
            case 5 -> "EASY";
            default -> "UNKNOWN";
        };
    }

    private ReviewLogEntity toLog(SessionState session, UUID eventId, com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.ReviewFact review, Instant now) {
        ReviewLogEntity entity = new ReviewLogEntity();
        entity.setEventId(eventId);
        entity.setUserId(session.userId());
        entity.setVocabularyId(review.vocabularyId());
        entity.setSessionId(session.id());
        entity.setQuality(review.quality());
        entity.setSchedulerVersion(LegacySm2Scheduler.VERSION);
        entity.setPreviousStatus(review.before().status());
        entity.setNextStatus(review.after().status());
        entity.setPreviousEase(review.before().easeFactor());
        entity.setNextEase(review.after().easeFactor());
        entity.setPreviousInterval(review.before().intervalDays());
        entity.setNextInterval(review.after().intervalDays());
        entity.setAcceptedAt(now);
        return entity;
    }

    private PracticeSessionEntity toEntity(SessionState state, Instant now) {
        PracticeSessionEntity entity = em.find(PracticeSessionEntity.class, state.id());
        if (entity == null) {
            entity = new PracticeSessionEntity();
            entity.setId(state.id());
            entity.setCreatedAt(now);
            entity.setSchedulerVersion(LegacySm2Scheduler.VERSION);
        }
        entity.setUserId(state.userId());
        entity.setSource(state.source());
        entity.setSourceId(state.sourceId());
        entity.setIntent(state.intent());
        entity.setMode(state.mode());
        entity.setStatus(state.status());
        entity.setRevision(state.revision());
        entity.setSeed(state.seed());
        entity.setExpiresAt(state.expiresAt());
        entity.setSummary(state.summary());
        entity.setReinforcementCount(state.reinforcementCount());
        entity.setUpdatedAt(now);
        return entity;
    }

    private SessionItemEntity toEntity(SessionItem item) {
        SessionItemEntity entity = em.find(SessionItemEntity.class, item.occurrenceId());
        if (entity == null) {
            entity = new SessionItemEntity();
            entity.setOccurrenceId(item.occurrenceId());
        }
        entity.setSessionId(item.sessionId());
        entity.setVocabularyId(item.vocabularyId());
        entity.setQueuePosition(item.queuePosition());
        entity.setState(item.state());
        entity.setExposureCount(item.exposureCount());
        entity.setExpectedProgressRevision(item.expectedProgressRevision());
        entity.setPromptWord(item.promptWord());
        entity.setPromptMeaning(item.promptMeaning());
        entity.setPromptIpa(item.promptIpa());
        entity.setPromptExample(item.example());
        entity.setPromptImage(item.imageUrl());
        entity.setPromptAudio(item.audioUrl());
        entity.setPremium(item.premium());
        entity.setPublished(item.published());
        entity.setPinnedEaseFactor(item.pinnedEase());
        entity.setPinnedIntervalDays(item.pinnedInterval());
        entity.setPinnedRepetitions(item.pinnedRepetitions());
        entity.setPinnedStatus(item.pinnedStatus() == null ? "NEW" : item.pinnedStatus());
        entity.setPinnedNextReviewAt(item.pinnedNextReviewAt());
        entity.setPreviewAsOf(item.previewAsOf());
        entity.setItemMode(item.itemMode());
        entity.setClozePrompt(item.clozePrompt());
        entity.setCheckOutcome(item.checkOutcome());
        entity.setUserAnswer(item.userAnswer());
        return entity;
    }

    private SessionState toState(PracticeSessionEntity entity) {
        return new SessionState(
                entity.getId(), entity.getUserId(), entity.getSource(), entity.getSourceId(), entity.getIntent(),
                entity.getMode(), entity.getStatus(), entity.getRevision(), entity.getSeed(), entity.getExpiresAt(),
                entity.getSummary(), entity.getReinforcementCount());
    }

    private List<SessionItem> itemsOf(UUID id) {
        return em.createQuery(
                        "select i from SessionItemEntity i where i.sessionId = :id order by i.queuePosition",
                        SessionItemEntity.class)
                .setParameter("id", id)
                .getResultList()
                .stream()
                .map(this::toItem)
                .toList();
    }

    private SessionItem toItem(SessionItemEntity entity) {
        return new SessionItem(
                entity.getOccurrenceId(), entity.getSessionId(), entity.getVocabularyId(), entity.getQueuePosition(),
                entity.getState(), entity.getExposureCount(), entity.getExpectedProgressRevision(),
                entity.getPromptWord(), entity.getPromptMeaning(), entity.getPromptIpa(),
                entity.getPromptExample(), entity.getPromptImage(), entity.getPromptAudio(),
                entity.isPremium(), entity.isPublished(), entity.getPinnedEaseFactor(), entity.getPinnedIntervalDays(),
                entity.getPinnedRepetitions(), entity.getPinnedStatus(), entity.getPinnedNextReviewAt(),
                entity.getPreviewAsOf(), entity.getItemMode(), entity.getClozePrompt(), entity.getCheckOutcome(),
                entity.getUserAnswer());
    }

    private ProgressState toProgress(UserVocabularyProgressEntity entity) {
        return new ProgressState(
                entity.getVocabularyId(), entity.getEaseFactor(), entity.getIntervalDays(), entity.getRepetitions(),
                entity.getStatus(), entity.getNextReviewAt(), entity.getRevision(), entity.getTotalCorrect(),
                entity.getTotalIncorrect(), true);
    }
}
