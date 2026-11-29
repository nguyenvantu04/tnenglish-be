package com.example.tnenglish.aicore.stt;

import java.io.IOException;

/** Port nhận dạng giọng nói chuẩn OpenAI-compatible dùng chung cho Speaking, Shadowing, Dictation và media-core. */
public interface SttPort {
    /** Trả nguyên chuỗi JSON response từ endpoint {@code /audio/transcriptions} (định dạng json hoặc verbose_json). */
    String transcribeRaw(SttConfig config, byte[] audioBytes, String fileName, String mimeType,
                         boolean verboseWithTimestamps) throws IOException, InterruptedException;

    /** Trích xuất văn bản đã nhận dạng ({@code text}) từ phản hồi JSON. */
    String transcribeText(SttConfig config, byte[] audioBytes, String fileName, String mimeType)
            throws IOException, InterruptedException;
}
