package com.example.tnenglish.aicore.pronunciation;

/** Điểm phát âm theo từng âm vị IPA kèm âm vị nghe gần nhất (khi phát âm yếu). */
public record PronunciationPhoneme(String phoneme, Double accuracyScore, String heardAs) {
}
