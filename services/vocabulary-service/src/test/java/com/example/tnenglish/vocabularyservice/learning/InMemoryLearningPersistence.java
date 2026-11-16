package com.example.tnenglish.vocabularyservice.learning;

import com.example.tnenglish.vocabularyservice.learning.application.LearningPersistence;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.ProgressState;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

public class InMemoryLearningPersistence implements LearningPersistence {
    private final Map<UUID, StoredSession> sessions = new ConcurrentHashMap<>();
    private final Map<String, StoredReceipt> receipts = new ConcurrentHashMap<>();
    private final Map<String, ProgressState> progress = new ConcurrentHashMap<>();
    private final List<String> outbox = new ArrayList<>();
    private final List<String> reviewLogs = new ArrayList<>();
    private boolean failCommit;

    public void setFailCommit(boolean failCommit) {
        this.failCommit = failCommit;
    }

    public List<String> outbox() {
        return List.copyOf(outbox);
    }

    public List<String> reviewLogs() {
        return List.copyOf(reviewLogs);
    }

    public Optional<ProgressState> progress(String userId, long vocabularyId) {
        return Optional.ofNullable(progress.get(key(userId, vocabularyId)));
    }

    public void seedReceipt(String userId, StoredReceipt receipt) {
        receipts.put(userId + ":" + receipt.clientEventId(), receipt);
    }

    public void seedProgress(String userId, ProgressState state) {
        progress.put(key(userId, state.vocabularyId()), state);
    }

    @Override
    public Optional<StoredSession> findSession(UUID id) {
        return Optional.ofNullable(sessions.get(id));
    }

    @Override
    public Optional<StoredReceipt> findReceipt(String userId, UUID clientEventId) {
        return Optional.ofNullable(receipts.get(userId + ":" + clientEventId));
    }

    @Override
    public List<ProgressState> loadProgress(String userId, List<Long> vocabularyIds) {
        return vocabularyIds.stream()
                .map(id -> progress.get(key(userId, id)))
                .filter(row -> row != null)
                .toList();
    }

    @Override
    public <T> T write(java.time.Instant acceptedAt, java.util.function.Function<WriteView, T> work) {
        Map<UUID, StoredSession> sessionSnapshot = new HashMap<>(sessions);
        Map<String, StoredReceipt> receiptSnapshot = new HashMap<>(receipts);
        Map<String, ProgressState> progressSnapshot = new HashMap<>(progress);
        List<String> outboxSnapshot = new ArrayList<>(outbox);
        List<String> logSnapshot = new ArrayList<>(reviewLogs);
        try {
            return work.apply(new WriteView() {
                @Override
                public Map<Long, com.example.tnenglish.vocabularyservice.learning.application.EligibleWordSource.WordAccess> lockCreateCatalog(
                        String source, Long sourceId, List<Long> vocabularyIds) {
                    // This test-only store has no catalog or DB locks. Live-access doubles remain authoritative.
                    Map<Long, com.example.tnenglish.vocabularyservice.learning.application.EligibleWordSource.WordAccess> result = new HashMap<>();
                    for (long id : vocabularyIds) {
                        result.put(id, com.example.tnenglish.vocabularyservice.learning.application.EligibleWordSource.WordAccess.open());
                    }
                    return Map.copyOf(result);
                }

                @Override
                public Optional<StoredSession> findSession(UUID id) {
                    return InMemoryLearningPersistence.this.findSession(id);
                }

                @Override
                public Optional<StoredReceipt> findReceipt(String userId, UUID clientEventId) {
                    return InMemoryLearningPersistence.this.findReceipt(userId, clientEventId);
                }

                @Override
                public List<ProgressState> loadProgress(String userId, List<Long> vocabularyIds) {
                    return InMemoryLearningPersistence.this.loadProgress(userId, vocabularyIds);
                }

                @Override
                public StoredSession lockSession(UUID id) {
                    return findSession(id).orElseThrow(com.example.tnenglish.vocabularyservice.learning.application.LearningPersistence.UniqueProgressException::new);
                }

                @Override
                public ProgressState lockProgress(String userId, long vocabularyId) {
                    return progress(userId, vocabularyId).orElse(ProgressState.fresh().withVocabularyId(vocabularyId));
                }

                @Override
                public void save(CommitBatch batch) {
                    commit(batch);
                }
            });
        } catch (RuntimeException ex) {
            sessions.clear();
            sessions.putAll(sessionSnapshot);
            receipts.clear();
            receipts.putAll(receiptSnapshot);
            progress.clear();
            progress.putAll(progressSnapshot);
            outbox.clear();
            outbox.addAll(outboxSnapshot);
            reviewLogs.clear();
            reviewLogs.addAll(logSnapshot);
            throw ex;
        }
    }

    @Override
    public <T> T read(java.util.function.Function<ReadView, T> work) {
        return work.apply(new ReadView() {
            @Override
            public Optional<StoredSession> findSession(UUID id) {
                return InMemoryLearningPersistence.this.findSession(id);
            }

            @Override
            public Optional<StoredReceipt> findReceipt(String userId, UUID clientEventId) {
                return InMemoryLearningPersistence.this.findReceipt(userId, clientEventId);
            }

            @Override
            public List<ProgressState> loadProgress(String userId, List<Long> vocabularyIds) {
                return InMemoryLearningPersistence.this.loadProgress(userId, vocabularyIds);
            }
        });
    }

    @Override
    public void commit(CommitBatch batch) {
        Map<UUID, StoredSession> sessionSnapshot = new HashMap<>(sessions);
        Map<String, StoredReceipt> receiptSnapshot = new HashMap<>(receipts);
        Map<String, ProgressState> progressSnapshot = new HashMap<>(progress);
        List<String> outboxSnapshot = new ArrayList<>(outbox);
        List<String> logSnapshot = new ArrayList<>(reviewLogs);
        try {
            StoredSession current = sessions.get(batch.session().id());
            StoredSession next = new StoredSession(batch.session(), List.copyOf(batch.items()));
            if (current == null) {
                sessions.put(batch.session().id(), next);
            } else if (batch.session().revision() == current.session().revision()) {
                if (!sessions.replace(batch.session().id(), current, next)) {
                    throw new UniqueProgressException();
                }
            } else if (batch.session().revision() == current.session().revision() + 1) {
                if (!sessions.replace(batch.session().id(), current, next)) {
                    throw new UniqueProgressException();
                }
            } else {
                throw new UniqueProgressException();
            }
            if (batch.progressWrite() != null) {
                progress.put(key(batch.session().userId(), batch.progressWrite().vocabularyId()), batch.progressWrite());
            }
            if (batch.review() != null) {
                reviewLogs.add(batch.review().vocabularyId() + ":" + batch.review().quality());
            }
            if (batch.emitReviewEvent()) {
                outbox.add(batch.receipt().clientEventId().toString());
            }
            if (failCommit) {
                throw new IllegalStateException("forced rollback");
            }
            receipts.put(batch.session().userId() + ":" + batch.receipt().clientEventId(), batch.receipt());
        } catch (RuntimeException ex) {
            sessions.clear();
            sessions.putAll(sessionSnapshot);
            receipts.clear();
            receipts.putAll(receiptSnapshot);
            progress.clear();
            progress.putAll(progressSnapshot);
            outbox.clear();
            outbox.addAll(outboxSnapshot);
            reviewLogs.clear();
            reviewLogs.addAll(logSnapshot);
            throw ex;
        }
    }

    private static String key(String userId, long vocabularyId) {
        return userId + ":" + vocabularyId;
    }
}
