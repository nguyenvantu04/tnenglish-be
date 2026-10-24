package com.example.tnenglish.dictationworker;

import com.example.tnenglish.dictationworker.dto.response.WordTimingResponse;
import com.example.tnenglish.dictationworker.rabbitmq.message.DictationWordTiming;
import com.example.tnenglish.dictationworker.service.impl.DictationWordTimingExpander;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

/** Kiểm tra mở rộng mốc thời gian cue → mốc theo từ (port từ api). */
class DictationWordTimingExpanderTest {

    private final DictationWordTimingExpander expander = new DictationWordTimingExpander();

    @Test
    @DisplayName("Nguồn cue theo từ (1 cue = 1 từ) → expand đủ từng từ đúng thứ tự")
    void expandsWordLevelCues() {
        List<DictationWordTiming> cues = List.of(
                new DictationWordTiming("The", 0.0, 0.2),
                new DictationWordTiming("cat", 0.2, 0.5),
                new DictationWordTiming("sat", 0.5, 0.9));

        List<WordTimingResponse> result = expander.expand("The cat sat", cues);

        assertThat(result).hasSize(3);
        assertThat(result.get(0).word()).isEqualTo("the");
        assertThat(result.get(0).start()).isEqualTo(0.0);
        assertThat(result.get(2).word()).isEqualTo("sat");
    }

    @Test
    @DisplayName("Cue theo DÒNG (1 cue cả câu) → trả rỗng, FE fallback nghe cả câu")
    void rejectsLineLevelCues() {
        List<DictationWordTiming> cues = List.of(
                new DictationWordTiming("The cat sat on the mat", 0.0, 8.0));

        assertThat(expander.expand("The cat sat on the mat", cues)).isEmpty();
    }

    @Test
    @DisplayName("toJson/fromJson vòng tròn giữ nguyên dữ liệu; null/rỗng an toàn")
    void jsonRoundTrip() {
        assertThat(expander.fromJson(null)).isEmpty();
        assertThat(expander.fromJson("not-json")).isEmpty();
        assertThat(expander.toJson(null)).isNull();

        List<DictationWordTiming> cues = List.of(new DictationWordTiming("hi", 1.0, 1.5));
        String json = expander.toJson(cues);
        assertThat(expander.fromJson(json)).isEqualTo(cues);
    }
}
