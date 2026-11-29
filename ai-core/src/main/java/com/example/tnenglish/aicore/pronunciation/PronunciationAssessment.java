package com.example.tnenglish.aicore.pronunciation;

import java.util.List;

/** Kết quả chấm phát âm chi tiết ở mức câu, từ và âm vị IPA. */
public record PronunciationAssessment(
        double accuracyScore,
        Double fluencyScore,
        Double completenessScore,
        Double prosodyScore,
        Double pronScore,
        String recognizedText,
        List<PronunciationWord> words
) {
}
