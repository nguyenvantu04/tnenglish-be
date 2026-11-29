package com.example.tnenglish.speakingservice.integration;

import com.example.tnenglish.aicore.core.AiProviderException;
import com.example.tnenglish.aicore.probe.ConnectionProbeResult;
import com.example.tnenglish.aicore.probe.GeminiLiveProber;
import com.example.tnenglish.aicore.probe.ModelListResult;
import com.example.tnenglish.aicore.realtime.GeminiLiveGrantAdapter;
import com.example.tnenglish.aicore.realtime.RealtimeGrant;
import com.example.tnenglish.aicore.realtime.RealtimeGrantConfig;
import com.example.tnenglish.aicore.realtime.RealtimeGrantPort;
import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import com.example.tnenglish.speakingservice.SpeakingProperties;
import com.example.tnenglish.speakingservice.operations.RuntimeSettingsService;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;

import java.time.Instant;

/** Gateway cấp quyền & kiểm thử kết nối Gemini Live Realtime, uỷ quyền cho {@code tnenglish-ai-core}. */
@Component
public class SpeakingRealtimeGateway {

    private final SpeakingProperties properties;
    private final RuntimeSettingsService settings;
    private final RealtimeGrantPort grantPort;
    private final GeminiLiveProber prober;

    @Autowired
    public SpeakingRealtimeGateway(SpeakingProperties properties, ObjectMapper mapper, RuntimeSettingsService settings) {
        this.properties = properties;
        this.settings = settings;
        this.grantPort = new GeminiLiveGrantAdapter(mapper);
        this.prober = new GeminiLiveProber(mapper);
    }

    public RealtimeGrant issueGrant(String instruction, Instant expireAt, String resumeHandle, String voiceName) {
        if (!activeRealtimeConfigured()) {
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        }
        String resolvedVoice = (voiceName != null && !voiceName.isBlank())
                ? voiceName.strip()
                : (properties.voices().isEmpty() ? "Aoede" : properties.voices().getFirst());
        RealtimeGrantConfig config = new RealtimeGrantConfig(
                activeRealtimeBaseUrl(),
                activeRealtimeApiKey(),
                activeRealtimeModel(),
                settings!=null && settings.sharedRealtimeSelected()?null:properties.geminiWebsocket()
        );
        try {
            return grantPort.issueGrant(config, instruction, expireAt, resumeHandle, resolvedVoice);
        } catch (AiProviderException ex) {
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        }
    }

    public ConnectionProbeResult testConnection(String baseUrl, String apiKey, String model) {
        return prober.testConnection(baseUrl, apiKey, model);
    }

    public ModelListResult fetchModels(String baseUrl, String apiKey) {
        return prober.fetchModels(baseUrl, apiKey);
    }

    private String activeRealtimeBaseUrl() {
        String raw = settings != null ? settings.realtimeBaseUrl() : properties.geminiEndpoint();
        return (raw == null || raw.isBlank()) ? "https://generativelanguage.googleapis.com" : raw.strip().replaceAll("/+$", "");
    }

    private String activeRealtimeApiKey() {
        String raw = settings != null ? settings.realtimeApiKey() : properties.geminiApiKey();
        return raw == null ? "" : raw.strip();
    }

    private String activeRealtimeModel() {
        String raw = settings != null ? settings.realtimeModel() : properties.geminiModel();
        return raw == null ? "" : raw.strip();
    }

    private boolean activeRealtimeConfigured() {
        return settings != null ? settings.realtimeCredentialsConfigured() : properties.geminiCredentialsConfigured();
    }
}
