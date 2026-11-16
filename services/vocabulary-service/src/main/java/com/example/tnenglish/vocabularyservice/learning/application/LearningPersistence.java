package com.example.tnenglish.vocabularyservice.learning.application;

import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.ProgressState;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.ReviewFact;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.SessionItem;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.SessionState;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface LearningPersistence {
    Optional<StoredSession> findSession(UUID id);

    Optional<StoredReceipt> findReceipt(String userId, UUID clientEventId);

    List<ProgressState> loadProgress(String userId, List<Long> vocabularyIds);

    void commit(CommitBatch batch);

    /**
     * Một transaction local: khóa/đọc lại receipt, session, progress rồi ghi.
     * acceptedAt là đồng hồ đã chốt ở ngoài, không gọi Instant.now() bên trong.
     */
    <T> T write(Instant acceptedAt, java.util.function.Function<WriteView, T> work);

    <T> T read(java.util.function.Function<ReadView, T> work);

    interface ReadView {
        Optional<StoredSession> findSession(UUID id);

        Optional<StoredReceipt> findReceipt(String userId, UUID clientEventId);

        List<ProgressState> loadProgress(String userId, List<Long> vocabularyIds);
    }

    interface WriteView extends ReadView {
        /**
         * Khóa các collection chứa từ đã chọn theo ID tăng dần, kiểm tra lại nguồn/membership
         * và trả quyền truy cập mới đọc sau khóa. Giữ khóa đến hết transaction lưu CREATE.
         * Adapter chưa hỗ trợ phải fail closed, tuyệt đối không dùng no-op trong production.
         */
        default java.util.Map<Long, EligibleWordSource.WordAccess> lockCreateCatalog(
                String source, Long sourceId, List<Long> vocabularyIds) {
            throw new UnsupportedOperationException("CREATE catalog locking is not supported by this adapter");
        }

        StoredSession lockSession(UUID id);

        ProgressState lockProgress(String userId, long vocabularyId);

        void save(CommitBatch batch);
    }

    class DuplicateReceiptException extends RuntimeException {
        public DuplicateReceiptException() {
            super("duplicate receipt");
        }
    }

    record StoredSession(SessionState session, List<SessionItem> items) {
    }

    record StoredReceipt(UUID clientEventId, String payloadHash, String receiptJson) {
    }

    record CommitBatch(
            SessionState session,
            List<SessionItem> items,
            ProgressState progressWrite,
            ReviewFact review,
            boolean emitReviewEvent,
            StoredReceipt receipt,
            Instant acceptedAt) {
    }

    class UniqueProgressException extends RuntimeException {
        public UniqueProgressException() {
            super("unique user vocabulary");
        }
    }
}
