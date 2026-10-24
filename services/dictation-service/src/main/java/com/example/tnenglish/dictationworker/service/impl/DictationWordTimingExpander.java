package com.example.tnenglish.dictationworker.service.impl;

import com.example.tnenglish.dictationworker.dto.response.WordTimingResponse;
import com.example.tnenglish.dictationworker.rabbitmq.message.DictationWordTiming;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;

/**
 * Mở rộng mốc thời gian theo CUE thành mốc thời gian theo TỪ, căn chỉnh đúng
 * với thứ tự từ của câu sau khi chuẩn hoá.
 *
 * <h2>Vì sao cần bước mở rộng này</h2>
 * Worker gửi mốc thời gian theo CUE. Với caption json3 của YouTube mỗi cue là
 * đúng MỘT TỪ nên gần như khớp 1-1, nhưng với nguồn khác (VTT roll-up, Groq
 * Whisper) một cue có thể chứa nhiều từ. Mặt khác, quy tắc chấm điểm
 * ({@link DictationScorer#normalizeWords}) có thể tách một cue thành nhiều từ
 * (ví dụ "U.S." → 2 từ).
 *
 * <p>Vì vậy ta mở rộng từng cue thành các token của nó (chia đều khoảng thời
 * gian của cue), rồi căn chỉnh bằng LCS với danh sách từ của câu. Những từ
 * không khớp được sẽ không có mốc thời gian — giao diện tự fallback sang nghe
 * lại cả câu.
 */
@Component
public class DictationWordTimingExpander {

    private static final ObjectMapper MAPPER = new ObjectMapper();
    private static final TypeReference<List<DictationWordTiming>> CUE_LIST_TYPE =
            new TypeReference<>() {
            };

    /**
     * Ngưỡng tỉ lệ tối thiểu giữa số cue và số từ của câu để coi là nguồn CÓ mốc
     * thời gian theo từ.
     * <p>Với nguồn thật sự theo từ (caption json3 có {@code tOffsetMs}, Groq
     * {@code words[]}, VTT dạng rolling có timestamp inline) thì số cue ≈ số từ.
     * Với nguồn theo DÒNG (VTT dạng khối) thì 1 cue có thể chứa cả câu và kéo
     * dài 8 giây — nội suy theo tỉ lệ lúc đó SAI hoàn toàn, tệ hơn cả việc
     * fallback sang nghe lại cả câu.
     */
    private static final double MIN_CUE_PER_WORD_RATIO = 0.5;

    /**
     * @param transcript câu đáp án (dùng để suy ra danh sách từ chuẩn hoá).
     * @param cues       mốc thời gian theo cue, theo thứ tự phát.
     * @return danh sách mốc thời gian đã căn chỉnh theo chỉ số từ của câu.
     */
    public List<WordTimingResponse> expand(String transcript, List<DictationWordTiming> cues) {
        List<String> targets = DictationScorer.normalizeWords(transcript);
        if (targets.isEmpty() || cues == null || cues.isEmpty()) {
            return List.of();
        }

        // Chốt chặn nguồn theo DÒNG: số cue quá ít so với số từ ⇒ mốc thời gian
        // không đủ tin cậy để tua tới từng từ. Trả về rỗng để giao diện fallback
        // sang nghe lại cả câu (đúng hơn là tua sai chỗ).
        int usableCues = 0;
        for (DictationWordTiming cue : cues) {
            if (cue != null && cue.text() != null && !cue.text().isBlank()) {
                usableCues++;
            }
        }
        if (usableCues == 0 || usableCues < targets.size() * MIN_CUE_PER_WORD_RATIO) {
            return List.of();
        }

        List<Expanded> expanded = new ArrayList<>();
        for (DictationWordTiming cue : cues) {
            if (cue == null || cue.text() == null || cue.start() == null || cue.end() == null) {
                continue;
            }
            List<String> tokens = DictationScorer.normalizeWords(cue.text());
            if (tokens.isEmpty()) {
                continue;
            }
            double start = cue.start();
            double span = Math.max(0.0, cue.end() - start);
            int count = tokens.size();
            for (int i = 0; i < count; i++) {
                double tokenStart = start + span * (i / (double) count);
                double tokenEnd = start + span * ((i + 1) / (double) count);
                expanded.add(new Expanded(tokens.get(i), tokenStart, tokenEnd));
            }
        }

        if (expanded.isEmpty()) {
            return List.of();
        }

        List<String> expandedTokens = expanded.stream().map(Expanded::token).toList();
        Map<Integer, Integer> aligned = DictationScorer.alignTokenIndexes(targets, expandedTokens);

        List<WordTimingResponse> result = new ArrayList<>();
        for (int i = 0; i < targets.size(); i++) {
            Integer matched = aligned.get(i);
            if (matched == null) {
                continue;
            }
            Expanded e = expanded.get(matched);
            result.add(new WordTimingResponse(i, targets.get(i), round(e.start()), round(e.end())));
        }
        return result;
    }

    /** Làm tròn 3 chữ số thập phân để payload JSON gọn. */
    private static double round(double value) {
        return Math.round(value * 1000.0) / 1000.0;
    }

    /**
     * Ghi danh sách mốc thời gian cue xuống cột JSON của bảng {@code dictation_sentences}.
     *
     * @return chuỗi JSON, hoặc null nếu danh sách rỗng / ghi lỗi.
     */
    public String toJson(List<DictationWordTiming> cues) {
        if (cues == null || cues.isEmpty()) {
            return null;
        }
        try {
            return MAPPER.writeValueAsString(cues);
        } catch (Exception e) {
            return null;
        }
    }

    /**
     * Đọc lại danh sách mốc thời gian cue từ cột JSON.
     * Trả về danh sách rỗng nếu dữ liệu lỗi hoặc rỗng (giao diện fallback sang
     * nghe lại cả câu).
     */
    public List<DictationWordTiming> fromJson(String json) {
        if (json == null || json.isBlank()) {
            return List.of();
        }
        try {
            return MAPPER.readValue(json, CUE_LIST_TYPE);
        } catch (Exception e) {
            return List.of();
        }
    }

    private record Expanded(String token, double start, double end) {
    }
}
