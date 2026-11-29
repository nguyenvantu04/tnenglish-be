package com.example.tnenglish.speakingservice.integration;

import com.example.tnenglish.aicore.core.AiProviderException;
import com.example.tnenglish.aicore.tts.ElevenLabsTtsAdapter;
import com.example.tnenglish.aicore.tts.GeminiNativeTtsAdapter;
import com.example.tnenglish.aicore.tts.TtsPort;
import com.example.tnenglish.aicore.tts.TtsRequest;
import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import com.example.tnenglish.speakingservice.SpeakingProperties;
import com.example.tnenglish.speakingservice.operations.RuntimeSettingsService;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;

/** Gateway tổng hợp giọng nói cho nghe thử giọng (Gemini Native TTS) và đọc lượt nói (ElevenLabs TTS). */
@Component
public class SpeakingTtsGateway {

    public static final String TURN_TTS_MODEL = ElevenLabsTtsAdapter.DEFAULT_MODEL;

    private com.example.tnenglish.common.ai.AiConnectionRegistry registry;
    @Autowired
    void useRegistry(com.example.tnenglish.common.ai.AiConnectionRegistry registry) { this.registry=registry; }
    private final SpeakingProperties properties;
    private final RuntimeSettingsService settings;
    private final TtsPort geminiTts;
    private final TtsPort elevenLabsTts;

    @Autowired
    public SpeakingTtsGateway(SpeakingProperties properties, ObjectMapper mapper, RuntimeSettingsService settings) {
        this.properties = properties;
        this.settings = settings;
        this.geminiTts = new GeminiNativeTtsAdapter(mapper);
        this.elevenLabsTts = new ElevenLabsTtsAdapter(mapper);
    }

    /** Tạo mẫu nghe thử giọng nói bằng Gemini Native TTS (WAV 24kHz). */
    public byte[] voicePreview(String voiceName) {
        var selected=registry==null?null:registry.resolve("speaking.voice-preview");
        // A verified Live connection is not a verified TTS connection. Do not borrow its credentials.
        if (selected==null && ((settings!=null && settings.sharedRealtimeSelected()) || !activeRealtimeConfigured())) {
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        }
        String safeVoice = voiceName == null ? "" : voiceName.strip();
        if (!properties.voices().contains(safeVoice)) {
            throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        }
        String sampleText = switch (safeVoice) {
            case "Charon" -> "Hello! I'm Charon. Take your time and speak clearly — we will practise at your own pace.";
            case "Fenrir" -> "Hey there! I'm Fenrir, ready to practise real-life English conversations with you today!";
            case "Kore" -> "Hello! I'm Kore, your speaking partner. Let's practise natural English expressions together.";
            case "Puck" -> "Hi! I'm Puck! Let's have a fun, relaxed English chat whenever you're ready.";
            default -> "Hi there! I'm Aoede, your English speaking partner. Let's practise speaking naturally together!";
        };
        try {
            return geminiTts.synthesize(selected==null
                    ?new TtsRequest(activeRealtimeBaseUrl(),activeRealtimeApiKey(),safeVoice,sampleText)
                    :new TtsRequest(selected.baseUrl(),selected.apiKey(),safeVoice,sampleText,selected.model()));
        } catch (AiProviderException ex) {
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        }
    }

    /** Đọc câu phản hồi của AI ở chế độ theo lượt (ElevenLabs MP3). */
    public byte[] speakTurn(String text) { return speakTurn(text,settings.ttsVoice()); }

    public byte[] speakTurn(String text,String pinnedVoice) {
        if(pinnedVoice==null || !pinnedVoice.matches("[A-Za-z0-9_-]{1,160}")) throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        var selected=registry==null?null:registry.resolve("speaking.tts");
        if ((selected==null && !properties.ttsConfigured()) || text == null || text.length() > 500) {
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        }
        try {
            return elevenLabsTts.synthesize(selected==null
                    ?new TtsRequest(null,properties.elevenLabsApiKey(),pinnedVoice,text)
                    :new TtsRequest(selected.baseUrl(),selected.apiKey(),pinnedVoice,text,selected.model()));
        } catch (AiProviderException ex) {
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        }
    }

    private String activeRealtimeBaseUrl() {
        String raw = settings != null ? settings.realtimeBaseUrl() : properties.geminiEndpoint();
        return (raw == null || raw.isBlank()) ? "https://generativelanguage.googleapis.com" : raw.strip().replaceAll("/+$", "");
    }

    private String activeRealtimeApiKey() {
        String raw = settings != null ? settings.realtimeApiKey() : properties.geminiApiKey();
        return raw == null ? "" : raw.strip();
    }

    private boolean activeRealtimeConfigured() {
        return settings != null ? settings.realtimeCredentialsConfigured() : properties.geminiCredentialsConfigured();
    }
}
