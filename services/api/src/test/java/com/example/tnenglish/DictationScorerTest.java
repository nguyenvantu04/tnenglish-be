package com.example.tnenglish;

import com.example.tnenglish.dto.response.DictationSubmitResponse;
import com.example.tnenglish.service.impl.DictationScorer;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

/**
 * Kiểm tra metric chấm điểm bài chép chính tả.
 *
 * <p>Trọng tâm là bảo đảm điểm số KHÔNG còn "miễn phí" cho từ thừa: trước đây
 * metric chỉ đo recall nên gõ đúng cả câu rồi thêm 20 từ rác vẫn ra 100%,
 * tức là có thể mở khoá đáp án mà không học được gì.
 */
class DictationScorerTest {

    private final DictationScorer scorer = new DictationScorer();

    private static final String TRUTH = "The cat sat on the mat";

    @Test
    @DisplayName("Gõ đúng hoàn toàn → 100%, không lỗi")
    void exactMatchScoresPerfect() {
        DictationSubmitResponse result = scorer.score(TRUTH, TRUTH);

        assertThat(result.accuracy()).isEqualTo(100.0);
        assertThat(result.breakdown().correct()).isEqualTo(6);
        assertThat(result.breakdown().missing()).isZero();
        assertThat(result.breakdown().extra()).isZero();
        assertThat(result.breakdown().substituted()).isZero();
    }

    @Test
    @DisplayName("Gõ đúng cả câu + 20 từ rác → KHÔNG còn 100% (lỗi cũ đã được sửa)")
    void extraGarbageWordsArePenalised() {
        String padded = TRUTH
                + " aaaa bbbb cccc dddd eeee ffff gggg hhhh iiii jjjj"
                + " kkkk llll mmmm nnnn oooo pppp qqqq rrrr ssss tttt";

        DictationSubmitResponse result = scorer.score(padded, TRUTH);

        assertThat(result.accuracy())
                .as("Từ thừa phải bị trừ điểm, không được miễn phí")
                .isLessThan(100.0);
        assertThat(result.breakdown().extra()).isEqualTo(20);
        assertThat(result.breakdown().correct()).isEqualTo(6);
    }

    @Test
    @DisplayName("Thiếu 1 từ → bị trừ điểm theo cả hai chiều")
    void missingWordIsPenalised() {
        DictationSubmitResponse result = scorer.score("The cat sat on mat", TRUTH);

        assertThat(result.accuracy()).isLessThan(100.0);
        assertThat(result.breakdown().missing()).isEqualTo(1);
        assertThat(result.breakdown().correct()).isEqualTo(5);
    }

    @Test
    @DisplayName("Sai một từ → tính thành SUBSTITUTED")
    void wrongWordIsSubstituted() {
        DictationSubmitResponse result = scorer.score("The cat sat in the mat", TRUTH);

        assertThat(result.breakdown().substituted()).isEqualTo(1);
        assertThat(result.breakdown().correct()).isEqualTo(5);
        assertThat(result.accuracy()).isLessThan(100.0);
    }

    @Test
    @DisplayName("Toàn rác → 0%")
    void pureGarbageScoresZero() {
        DictationSubmitResponse result = scorer.score("xyz abc def", TRUTH);

        assertThat(result.accuracy()).isEqualTo(0.0);
    }

    @Test
    @DisplayName("Người học không gõ gì → 0%")
    void emptyAnswerScoresZero() {
        DictationSubmitResponse result = scorer.score("", TRUTH);

        assertThat(result.accuracy()).isEqualTo(0.0);
    }

    @Test
    @DisplayName("Số chip CORRECT luôn khớp đúng với LCS dùng để tính điểm")
    void diffIsConsistentWithScore() {
        // Bốn từ đúng, một từ sai, hai từ thừa, một từ thiếu.
        DictationSubmitResponse result = scorer.score("The cat sat on X the mat extra1 extra2", TRUTH);

        long correctChips = result.differences().stream()
                .filter(d -> "CORRECT".equals(d.type()))
                .count();

        assertThat(correctChips)
                .as("Danh sách diff và điểm phải dùng chung một phép căn chỉnh")
                .isEqualTo(result.breakdown().correct());
        assertThat(result.breakdown().correct() + result.breakdown().missing())
                .isEqualTo(6); // tổng số từ của đáp án
    }

    @Test
    @DisplayName("countWords dùng đúng quy tắc chấm điểm, không phụ thuộc dấu câu")
    void countWordsMatchesScoringNormalisation() {
        assertThat(DictationScorer.countWords("The cat sat on the mat")).isEqualTo(6);
        assertThat(DictationScorer.countWords("Hello, world!")).isEqualTo(2);
        assertThat(DictationScorer.countWords("don't stop")).isEqualTo(2);
        assertThat(DictationScorer.countWords("")).isZero();
        assertThat(DictationScorer.countWords(null)).isZero();
    }

    @Test
    @DisplayName("wordLengths trả độ dài từng từ theo cùng quy tắc chấm điểm")
    void wordLengthsMatchScoringNormalisation() {
        assertThat(DictationScorer.wordLengths("The cat, don't stop!"))
                .containsExactly(3, 3, 4, 4);
        assertThat(DictationScorer.wordLengths(null)).isEmpty();
    }

    @Test
    @DisplayName("normalizeWords tách câu thành danh sách từ đã chuẩn hoá")
    void normalizeWordsStripsPunctuation() {
        List<String> words = DictationScorer.normalizeWords("The cat, don't stop!");

        assertThat(words).containsExactly("the", "cat", "dont", "stop");
    }
}
