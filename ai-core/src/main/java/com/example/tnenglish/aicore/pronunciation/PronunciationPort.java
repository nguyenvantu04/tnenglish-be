package com.example.tnenglish.aicore.pronunciation;

import java.io.IOException;

/** Port chấm điểm phát âm theo câu mẫu và âm thanh WAV 16kHz mono. */
public interface PronunciationPort {
    PronunciationAssessment assess(PronunciationConfig config, byte[] wav16kMonoBytes, String referenceText)
            throws IOException, InterruptedException;
}
