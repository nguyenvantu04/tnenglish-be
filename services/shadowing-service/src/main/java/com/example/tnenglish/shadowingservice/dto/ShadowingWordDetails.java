package com.example.tnenglish.shadowingservice.dto;

import com.fasterxml.jackson.annotation.JsonInclude;

import java.util.List;

/**
 * Chi tiết chấm điểm từng từ + phoneme — serialize vào cột word_details (JSON)
 * và trả nguyên cho FE. Cùng một cấu trúc cho cả 2 engine:
 * azure trả đủ accuracyScore từng từ + phonemes; whisper chỉ có status từ diff LCS.
 */
@JsonInclude(JsonInclude.Include.NON_NULL)
public record ShadowingWordDetails(String scorer, List<WordDetail> words,
        String requestedScorer, String fallbackReason) {

    public ShadowingWordDetails(String scorer, List<WordDetail> words) {
        this(scorer, words, null, null);
    }

    /** Trạng thái một từ — FE map sang màu chip giống dictation. */
    public static final String STATUS_CORRECT = "correct";
    public static final String STATUS_SUBSTITUTED = "substituted";
    public static final String STATUS_MISSING = "missing";
    public static final String STATUS_EXTRA = "extra";
    public static final String STATUS_PARTIAL = "partial";

    @JsonInclude(JsonInclude.Include.NON_NULL)
    public record WordDetail(
            String word,
            String status,
            /** Điểm phát âm 0-100 của từ (chỉ Azure). */
            Double accuracyScore,
            /** Chi tiết phoneme khi từ phát âm chưa chuẩn (chỉ Azure). */
            List<WordPhoneme> phonemes) {
    }

    @JsonInclude(JsonInclude.Include.NON_NULL)
    public record WordPhoneme(String phoneme, Double accuracyScore) {
    }
}
