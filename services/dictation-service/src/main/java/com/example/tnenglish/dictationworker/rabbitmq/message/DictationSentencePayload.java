package com.example.tnenglish.dictationworker.rabbitmq.message;

import java.util.List;

public record DictationSentencePayload(
        Integer orderIndex,
        Double startTime,
        Double endTime,
        String audioUrl,
        String transcript,
        /**
         * Mốc thời gian từng cue (một từ) tạo nên câu này.
         * <p>Rỗng nếu nguồn caption không cung cấp mốc theo từ (ví dụ VTT roll-up
         * hoặc Groq Whisper) — phía API sẽ bỏ qua và giao diện tự fallback sang
         * nghe lại cả câu.
         */
        List<DictationWordTiming> wordTimings
) {
}
