package com.example.tnenglish.common.ai;

import java.util.List;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;

/** Protocol contracts, not model-name guesses. Keep task assignment and runtime resolution identical. */
public final class AiCapabilities {
    private AiCapabilities() {}
    public static final List<String> TYPES = List.of("TEXT_LLM", "STT_OPENAI", "REALTIME_GEMINI",
            "AZURE_PRONUNCIATION", "TTS_GEMINI", "TTS_ELEVENLABS", "LIVEKIT");
    public static final List<String> TEXT_TASKS = List.of("reading.explanation", "writing.grading",
            "vocabulary.context-reading", "vocabulary.word-lookup", "speaking.text");
    public static final Map<String,String> TASK_TYPES = Map.ofEntries(
            Map.entry("reading.explanation", "TEXT_LLM"), Map.entry("writing.grading", "TEXT_LLM"),
            Map.entry("vocabulary.context-reading", "TEXT_LLM"), Map.entry("vocabulary.word-lookup", "TEXT_LLM"),
            Map.entry("speaking.text", "TEXT_LLM"), Map.entry("dictation.stt", "STT_OPENAI"),
            Map.entry("shadowing.stt", "STT_OPENAI"), Map.entry("speaking.stt", "STT_OPENAI"),
            Map.entry("shadowing.pronunciation", "AZURE_PRONUNCIATION"),
            Map.entry("speaking.realtime", "REALTIME_GEMINI"), Map.entry("speaking.voice-preview", "TTS_GEMINI"),
            Map.entry("speaking.tts", "TTS_ELEVENLABS"), Map.entry("speaking.livekit", "LIVEKIT"));
    public static final List<String> TASKS = List.of("reading.explanation", "writing.grading",
            "vocabulary.context-reading", "vocabulary.word-lookup", "speaking.text", "dictation.stt",
            "shadowing.stt", "speaking.stt", "shadowing.pronunciation", "speaking.realtime",
            "speaking.voice-preview", "speaking.tts", "speaking.livekit");
    public static String type(String raw) {
        String type = raw == null || raw.isBlank() ? "TEXT_LLM" : raw.strip();
        if (!TYPES.contains(type)) throw new ResponseStatusException(HttpStatus.BAD_REQUEST,"AI_REGISTRY_INVALID");
        return type;
    }
    public static boolean compatible(String task, String capability) {
        return capability != null && capability.equals(TASK_TYPES.get(task));
    }
}
