package com.example.tnenglish;

import com.example.tnenglish.dto.response.WordTimingResponse;
import com.example.tnenglish.rabbitmq.message.DictationWordTiming;
import com.example.tnenglish.service.impl.DictationWordTimingExpander;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

/**
 * Kiểm tra việc mở rộng mốc thời gian theo CUE thành mốc thời gian theo TỪ.
 *
 * <p>Điểm mấu chốt: danh sách mốc thời gian phải CĂN CHỈNH theo đúng thứ tự
 * từ đã chuẩn hoá của câu, vì giao diện đánh chỉ số từ theo cùng quy tắc.
 */
class DictationWordTimingExpanderTest {

    private final DictationWordTimingExpander expander = new DictationWordTimingExpander();

    private static DictationWordTiming cue(String text, double start, double end) {
        return new DictationWordTiming(text, start, end);
    }

    @Test
    @DisplayName("Mỗi cue một từ → mốc thời gian khớp 1-1 theo thứ tự từ")
    void singleWordCuesExpandOneToOne() {
        List<WordTimingResponse> result = expander.expand(
                "the cat sat",
                List.of(cue("the", 1.0, 1.2), cue("cat", 1.2, 1.5), cue("sat", 1.5, 1.8)));

        assertThat(result).hasSize(3);
        assertThat(result).extracting(WordTimingResponse::index).containsExactly(0, 1, 2);
        assertThat(result).extracting(WordTimingResponse::word)
                .containsExactly("the", "cat", "sat");
        assertThat(result.get(0).start()).isEqualTo(1.0);
        assertThat(result.get(2).end()).isEqualTo(1.8);
    }

    @Test
    @DisplayName("Một cue chứa 2 từ → chia đều khoảng thời gian của cue cho các từ")
    void twoWordCueSplitsProportionally() {
        // 3 cue × 2 từ = 6 token → vẫn vượt ngưỡng (một cue tối đa ~2 từ là chấp nhận được).
        List<WordTimingResponse> result = expander.expand(
                "the cat sat on the mat",
                List.of(
                        cue("the cat", 1.0, 2.0),
                        cue("sat on", 2.0, 3.0),
                        cue("the mat", 3.0, 4.0)));

        assertThat(result).hasSize(6);
        assertThat(result).extracting(WordTimingResponse::index).containsExactly(0, 1, 2, 3, 4, 5);
        assertThat(result.get(0).start()).isEqualTo(1.0);
        assertThat(result.get(0).end()).isEqualTo(1.5);
        assertThat(result.get(1).start()).isEqualTo(1.5);
        assertThat(result.get(1).end()).isEqualTo(2.0);
        assertThat(result.get(5).start()).isEqualTo(3.5);
        assertThat(result.get(5).end()).isEqualTo(4.0);
    }

    @Test
    @DisplayName("Dấu câu trong cue không làm lệch số từ (khớp quy tắc chấm điểm)")
    void punctuationDoesNotBreakAlignment() {
        // "U.S." là 2 từ theo quy tắc chấm điểm → cue này phải sinh ra 2 mốc.
        List<WordTimingResponse> result = expander.expand(
                "the U.S. economy",
                List.of(cue("the", 1.0, 1.2), cue("U.S.", 1.2, 1.6), cue("economy", 1.6, 2.0)));

        assertThat(result).extracting(WordTimingResponse::word)
                .containsExactly("the", "u", "s", "economy");
        assertThat(result).extracting(WordTimingResponse::index).containsExactly(0, 1, 2, 3);
    }

    @Test
    @DisplayName("Cue không khớp với câu → vẫn trả về phần căn chỉnh được, bỏ qua phần lệch")
    void mismatchedCuesArePartiallyAligned() {
        // Cue thứ 2 chứa từ không có trong câu → phần đó bị bỏ qua.
        List<WordTimingResponse> result = expander.expand(
                "the cat",
                List.of(cue("the", 1.0, 1.2), cue("dog bird", 1.2, 1.8), cue("cat", 1.8, 2.0)));

        assertThat(result).extracting(WordTimingResponse::word).containsExactly("the", "cat");
        assertThat(result).extracting(WordTimingResponse::index).containsExactly(0, 1);
    }

    @Test
    @DisplayName("Nguồn theo DÒNG (VTT dạng khối) → KHÔNG trả timing để tránh nội suy sai")
    void lineLevelSourceIsRejected() {
        // 1 cue chứa cả câu 8 từ trong 8 giây → nội suy theo tỉ lệ sẽ sai hoàn toàn.
        // Phải trả rỗng để giao diện fallback sang nghe lại cả câu.
        List<WordTimingResponse> result = expander.expand(
                "unit one a picnic by the river today",
                List.of(cue("unit one a picnic by the river today", 7.44, 15.44)));

        assertThat(result).isEmpty();
    }

    @Test
    @DisplayName("Nguồn theo từ → trả timing đầy đủ")
    void wordLevelSourceIsAccepted() {
        List<WordTimingResponse> result = expander.expand(
                "unit one a picnic",
                List.of(
                        cue("unit", 7.44, 7.90),
                        cue("one", 7.90, 8.20),
                        cue("a", 8.20, 8.30),
                        cue("picnic", 8.30, 9.10)));

        assertThat(result).hasSize(4);
        assertThat(result).extracting(WordTimingResponse::index).containsExactly(0, 1, 2, 3);
    }

    @Test
    @DisplayName("Không có cue nào → trả về rỗng (giao diện fallback sang nghe lại cả câu)")
    void noCuesReturnsEmpty() {
        assertThat(expander.expand("the cat", List.of())).isEmpty();
        assertThat(expander.expand("the cat", null)).isEmpty();
        assertThat(expander.expand("", List.of(cue("a", 0.0, 1.0)))).isEmpty();
    }

    @Test
    @DisplayName("Serialize/Deserialize JSON giữ nguyên dữ liệu")
    void jsonRoundTripPreservesData() {
        List<DictationWordTiming> cues = List.of(cue("the", 1.25, 1.5), cue("cat", 1.5, 1.75));

        String json = expander.toJson(cues);
        assertThat(json).isNotNull();
        assertThat(expander.fromJson(json)).isEqualTo(cues);
    }

    @Test
    @DisplayName("JSON hỏng hoặc rỗng → trả về danh sách rỗng thay vì ném lỗi")
    void invalidJsonIsTolerated() {
        assertThat(expander.fromJson(null)).isEmpty();
        assertThat(expander.fromJson("")).isEmpty();
        assertThat(expander.fromJson("{không phải json")).isEmpty();
        assertThat(expander.toJson(List.of())).isNull();
    }
}
