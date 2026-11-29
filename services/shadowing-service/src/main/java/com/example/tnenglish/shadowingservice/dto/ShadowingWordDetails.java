package com.example.tnenglish.shadowingservice.dto;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import com.fasterxml.jackson.annotation.JsonInclude;

import java.util.List;

/**
 * Chi tiết chấm điểm từng từ + phoneme — serialize vào cột word_details (JSON)
 * và trả nguyên cho FE. Cùng một cấu trúc cho cả 2 engine:
 * azure trả đủ accuracyScore từng từ + phonemes (+ IPA/âm đọc gần nhất + pronScore);
 * whisper chỉ có status từ diff LCS.
 */
@JsonInclude(JsonInclude.Include.NON_NULL)
@JsonIgnoreProperties(ignoreUnknown = true)
public record ShadowingWordDetails(
        String scorer,
        List<WordDetail> words,
        String requestedScorer,
        String fallbackReason,
        /** Điểm tổng hợp PronScore từ Azure (kết hợp Accuracy + Fluency + Completeness + Prosody). */
        Double pronScore,
        /** Bảng ký hiệu âm vị ("IPA" hoặc "SAPI") để FE hiển thị đúng nhãn. */
        String phonemeAlphabet) {

    public ShadowingWordDetails(String scorer, List<WordDetail> words) {
        this(scorer, words, null, null, null, null);
    }

    public ShadowingWordDetails(String scorer, List<WordDetail> words,
            String requestedScorer, String fallbackReason) {
        this(scorer, words, requestedScorer, fallbackReason, null, null);
    }

    /** Trạng thái một từ — FE map sang màu chip giống dictation. */
    public static final String STATUS_CORRECT = "correct";
    public static final String STATUS_SUBSTITUTED = "substituted";
    public static final String STATUS_MISSING = "missing";
    public static final String STATUS_EXTRA = "extra";
    public static final String STATUS_PARTIAL = "partial";

    @JsonInclude(JsonInclude.Include.NON_NULL)
    @JsonIgnoreProperties(ignoreUnknown = true)
    public record WordDetail(
            String word,
            String status,
            /** Điểm phát âm 0-100 của từ (chỉ Azure). */
            Double accuracyScore,
            /** Chi tiết phoneme (IPA) của từ (chỉ Azure). */
            List<WordPhoneme> phonemes) {
    }

    @JsonInclude(JsonInclude.Include.NON_NULL)
    @JsonIgnoreProperties(ignoreUnknown = true)
    public record WordPhoneme(
            String phoneme,
            Double accuracyScore,
            /** Âm vị gần nhất mà Azure nghe thấy khi người học phát âm lệch (từ NBestPhonemes). */
            String heardAs) {

        public WordPhoneme(String phoneme, Double accuracyScore) {
            this(phoneme, accuracyScore, null);
        }
    }
}
