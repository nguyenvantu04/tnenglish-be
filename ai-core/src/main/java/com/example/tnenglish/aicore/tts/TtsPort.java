package com.example.tnenglish.aicore.tts;

/** Port tổng hợp giọng nói (Text-to-Speech). */
public interface TtsPort {
    byte[] synthesize(TtsRequest request);
}
