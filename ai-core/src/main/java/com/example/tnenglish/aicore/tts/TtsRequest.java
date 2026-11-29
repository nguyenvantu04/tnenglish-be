package com.example.tnenglish.aicore.tts;

/** Yêu cầu tổng hợp giọng nói dùng chung cho các adapter TTS. */
public record TtsRequest(String baseUrl, String apiKey, String voice, String text, String model) {
    public TtsRequest(String baseUrl,String apiKey,String voice,String text) { this(baseUrl,apiKey,voice,text,null); }
    @Override public String toString() { return "TtsRequest[REDACTED]"; }
}
