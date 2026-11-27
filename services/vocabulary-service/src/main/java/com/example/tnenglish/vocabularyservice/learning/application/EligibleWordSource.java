package com.example.tnenglish.vocabularyservice.learning.application;

import com.example.tnenglish.vocabularyservice.catalog.domain.AccessPlan;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.EligibleWord;

import java.time.Instant;
import java.util.List;

public interface EligibleWordSource {
    List<EligibleWord> load(String source, Long sourceId, boolean excludePremium, int limit);

    List<EligibleWord> due(String userId, Instant cutoff, boolean excludePremium, int limit);

    /**
     * Chọn từ đã xếp đúng nguồn/intent trước khi cắt limit. Test double có thể giữ load/due.
     */
    default List<EligibleWord> select(Selection selection) {
        if ("DAILY_DUE".equals(selection.source())) {
            return due(selection.userId(), selection.cutoff(), selection.excludePremium(), selection.limit());
        }
        return load(selection.source(), selection.sourceId(), selection.excludePremium(), selection.limit());
    }

    /** Read-only availability; production adapters must count the same pool as select(). */
    default long count(Selection selection) {
        return select(selection).stream().map(EligibleWord::id).distinct().count();
    }

    record Selection(
            String userId,
            String source,
            Long sourceId,
            String intent,
            boolean excludePremium,
            Instant cutoff,
            int limit,
            long seed,
            String mode) {
        /** Existing non-objective callers retain their original selection semantics. */
        public Selection(String userId, String source, Long sourceId, String intent, boolean excludePremium,
                         Instant cutoff, int limit, long seed) {
            this(userId, source, sourceId, intent, excludePremium, cutoff, limit, seed, "FLASHCARD");
        }
    }

    WordAccess access(long vocabularyId);

    record WordAccess(boolean exists, boolean published, boolean premium) {
        public static WordAccess missing() {
            return new WordAccess(false, false, false);
        }

        public static WordAccess open() {
            return new WordAccess(true, true, false);
        }
    }

    ParentAccess parent(Long sourceId);

    record ParentAccess(boolean exists, boolean published, AccessPlan plan) {
        public static ParentAccess missing() {
            return new ParentAccess(false, false, AccessPlan.FREE);
        }
    }
}
