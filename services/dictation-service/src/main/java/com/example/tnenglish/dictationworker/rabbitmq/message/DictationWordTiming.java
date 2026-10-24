package com.example.tnenglish.dictationworker.rabbitmq.message;

/**
 * Mốc thời gian của một cue caption (một từ hoặc một đoạn) trong audio.
 * <p>Với caption json3 của YouTube, mỗi cue là đúng MỘT TỪ nên dữ liệu này
 * dùng để giao diện tua đến chính xác từ mà người học bấm vào.
 */
public record DictationWordTiming(
        String text,
        Double start,
        Double end
) {
}
