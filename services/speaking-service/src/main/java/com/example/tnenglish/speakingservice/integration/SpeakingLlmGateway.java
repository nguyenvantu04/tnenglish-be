package com.example.tnenglish.speakingservice.integration;

import com.example.tnenglish.aicore.core.AiErrorCode;
import com.example.tnenglish.aicore.core.AiProviderException;
import com.example.tnenglish.aicore.llm.LlmConfig;
import com.example.tnenglish.aicore.llm.LlmPort;
import com.example.tnenglish.aicore.llm.LlmRequest;
import com.example.tnenglish.aicore.llm.LlmResponse;
import com.example.tnenglish.aicore.llm.OpenAiCompatibleLlmAdapter;
import com.example.tnenglish.aicore.probe.ConnectionProbeResult;
import com.example.tnenglish.aicore.probe.ModelListResult;
import com.example.tnenglish.aicore.probe.OpenAiCompatibleLlmProber;
import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import com.example.tnenglish.speakingservice.SpeakingProperties;
import com.example.tnenglish.speakingservice.operations.RuntimeSettingsService;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;

/** Gateway LLM cho đánh giá lượt nói & lập báo cáo Giáo viên AI, uỷ quyền cho {@code tnenglish-ai-core}. */
@Component
public class SpeakingLlmGateway {

    private final SpeakingProperties properties;
    private final RuntimeSettingsService settings;
    private LlmPort llmPort;
    @org.springframework.beans.factory.annotation.Autowired
    void observeAi(com.example.tnenglish.common.ai.AiRuntimeMonitor monitor) {
        llmPort = new com.example.tnenglish.common.ai.MonitoredLlmPort(llmPort, monitor, "speaking.text");
    }
    private final OpenAiCompatibleLlmProber prober;

    @Autowired
    public SpeakingLlmGateway(SpeakingProperties properties, ObjectMapper mapper, RuntimeSettingsService settings) {
        this.properties = properties;
        this.settings = settings;
        this.llmPort = new OpenAiCompatibleLlmAdapter(mapper);
        this.prober = new OpenAiCompatibleLlmProber(mapper);
    }

    public LlmResponse evaluateJson(String instruction, String transcript, int maxTokens) {
        if (!activeTextConfigured()) {
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        }
        LlmConfig config = new LlmConfig(activeTextBaseUrl(), activeTextApiKey(), activeTextModel());
        try {
            return llmPort.complete(config, LlmRequest.jsonEvaluation(instruction, transcript, maxTokens));
        } catch (AiProviderException ex) {
            if (ex.code() == AiErrorCode.PAYLOAD_TOO_LARGE) {
                throw new AppException(SpeakingErrorCode.PAYLOAD_TOO_LARGE);
            }
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        }
    }

    /** Session-bound work must not silently use a newly selected credential version. */
    public LlmResponse evaluateJson(String instruction, String transcript, int maxTokens,
                                    com.fasterxml.jackson.databind.JsonNode snapshot) {
        if (settings != null) {
            settings.pinConnections(snapshot);
            com.example.tnenglish.speakingservice.session.ConversationPolicy.requireSameConnection(
                    snapshot, "speaking.text", settings);
            com.example.tnenglish.speakingservice.session.ConversationPolicy.requireSameModel(
                    snapshot, "textModel", settings.textModel());
        }
        return evaluateJson(instruction, transcript, maxTokens);
    }

    public ConnectionProbeResult testConnection(String baseUrl, String apiKey, String model) {
        return prober.testConnection(baseUrl, apiKey, model);
    }

    public ModelListResult fetchModels(String baseUrl, String apiKey) {
        return prober.fetchModels(baseUrl, apiKey);
    }

    private String activeTextBaseUrl() {
        return settings != null ? settings.textBaseUrl() : safeStrip(properties.textBaseUrl());
    }

    private String activeTextApiKey() {
        return settings != null ? settings.textApiKey() : safeStrip(properties.textApiKey());
    }

    private String activeTextModel() {
        return settings != null ? settings.textModel() : safeStrip(properties.textModel());
    }

    private boolean activeTextConfigured() {
        return settings != null ? settings.textConfigured() : properties.textConfigured();
    }

    private static String safeStrip(String value) {
        return value == null ? "" : value.strip();
    }
}
