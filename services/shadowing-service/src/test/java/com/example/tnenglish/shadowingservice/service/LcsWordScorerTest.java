package com.example.tnenglish.shadowingservice.service;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

/**
 * Bộ case NGUYÊN VẸN của DictationScorerTest (api) chạy lại trên LcsWordScorer
 * — hai service dùng chung thuật toán nên điểm phải nhất quán trên cùng một câu.
 */
class LcsWordScorerTest {

    private final LcsWordScorer scorer = new LcsWordScorer();

    private static final String TRUTH = "The cat sat on the mat";

    private long countType(LcsWordScorer.ScoreResult result, String type) {
        return result.diffs().stream().filter(d -> type.equals(d.type())).count();
    }

    @Test
    @DisplayName("Đọc đúng hoàn toàn → 100%, không lỗi")
    void exactMatchScoresPerfect() {
        LcsWordScorer.ScoreResult result = scorer.score(TRUTH, TRUTH);

        assertThat(result.accuracy()).isEqualTo(100.0);
        assertThat(countType(result, LcsWordScorer.TYPE_CORRECT)).isEqualTo(6);
        assertThat(countType(result, LcsWordScorer.TYPE_MISSING)).isZero();
        assertThat(countType(result, LcsWordScorer.TYPE_EXTRA)).isZero();
        assertThat(countType(result, LcsWordScorer.TYPE_SUBSTITUTED)).isZero();
    }

    @Test
    @DisplayName("Đọc đúng cả câu + 20 từ rác → KHÔNG 100% (từ thừa bị phạt)")
    void extraGarbageWordsArePenalised() {
        String padded = TRUTH
                + " aaaa bbbb cccc dddd eeee ffff gggg hhhh iiii jjjj"
                + " kkkk llll mmmm nnnn oooo pppp qqqq rrrr ssss tttt";

        LcsWordScorer.ScoreResult result = scorer.score(padded, TRUTH);

        assertThat(result.accuracy()).isLessThan(100.0);
        assertThat(countType(result, LcsWordScorer.TYPE_EXTRA)).isEqualTo(20);
        assertThat(countType(result, LcsWordScorer.TYPE_CORRECT)).isEqualTo(6);
    }

    @Test
    @DisplayName("Thiếu 1 từ → bị trừ điểm")
    void missingWordIsPenalised() {
        LcsWordScorer.ScoreResult result = scorer.score("The cat sat on mat", TRUTH);

        assertThat(result.accuracy()).isLessThan(100.0);
        assertThat(countType(result, LcsWordScorer.TYPE_MISSING)).isEqualTo(1);
        assertThat(countType(result, LcsWordScorer.TYPE_CORRECT)).isEqualTo(5);
    }

    @Test
    @DisplayName("Sai một từ → SUBSTITUTED")
    void wrongWordIsSubstituted() {
        LcsWordScorer.ScoreResult result = scorer.score("The cat sat in the mat", TRUTH);

        assertThat(countType(result, LcsWordScorer.TYPE_SUBSTITUTED)).isEqualTo(1);
        assertThat(countType(result, LcsWordScorer.TYPE_CORRECT)).isEqualTo(5);
    }

    @Test
    @DisplayName("Toàn rác → 0%")
    void pureGarbageScoresZero() {
        assertThat(scorer.score("xyz abc def", TRUTH).accuracy()).isEqualTo(0.0);
    }

    @Test
    @DisplayName("Bản ghi không lời nói → 0%")
    void emptySpokenTextScoresZero() {
        assertThat(scorer.score("", TRUTH).accuracy()).isEqualTo(0.0);
    }

    @Test
    @DisplayName("Diff và điểm dùng chung một phép căn chỉnh LCS")
    void diffIsConsistentWithScore() {
        LcsWordScorer.ScoreResult result = scorer.score("The cat sat on X the mat extra1 extra2", TRUTH);

        long correctChips = countType(result, LcsWordScorer.TYPE_CORRECT);
        long missingChips = countType(result, LcsWordScorer.TYPE_MISSING);

        assertThat(correctChips + missingChips).isEqualTo(6);
    }

    @Test
    @DisplayName("normalizeWords khớp quy tắc của api (bỏ dấu câu, dấu nháy)")
    void normalizeWordsStripsPunctuation() {
        List<String> words = LcsWordScorer.normalizeWords("The cat, don't stop!");
        assertThat(words).containsExactly("the", "cat", "dont", "stop");
    }

    @Test
    @DisplayName("toWordDetails map LOWER-case status cho FE")
    void toWordDetailsMapsLowercaseStatus() {
        List<LcsWordScorer.WordDiff> diffs = scorer.score(TRUTH, TRUTH).diffs();

        List<String> statuses = scorer.toWordDetails(diffs).stream()
                .map(w -> w.status())
                .distinct()
                .toList();

        assertThat(statuses).containsExactly("correct");
    }
}
