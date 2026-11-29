package com.example.tnenglish.aicore.pronunciation;

import java.util.List;

/** Điểm phát âm theo từng từ kèm trạng thái chuẩn hóa và danh sách âm vị. */
public record PronunciationWord(
        String word,
        String status,
        Double accuracyScore,
        List<PronunciationPhoneme> phonemes
) {
    public static final String STATUS_CORRECT = "correct";
    public static final String STATUS_MISSING = "missing";
    public static final String STATUS_EXTRA = "extra";
    public static final String STATUS_SUBSTITUTED = "substituted";
    public static final String STATUS_PARTIAL = "partial";
}
