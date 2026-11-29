package com.example.tnenglish.shadowingservice.service;

import com.example.tnenglish.aicore.core.AiEndpointValidator;
import com.example.tnenglish.aicore.stt.OpenAiCompatibleSttAdapter;
import com.example.tnenglish.aicore.stt.SttConfig;
import com.example.tnenglish.shadowingservice.operations.ShadowingRuntimeSettingsService;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.lang.Nullable;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;

/**
 * Client nhận dạng giọng nói Whisper cho shadowing-service — uỷ quyền multipart & HTTP retry
 * cho {@link OpenAiCompatibleSttAdapter} trong {@code tnenglish-ai-core}.
 */
@Component
public class GroqWhisperClient {

    private static final ObjectMapper MAPPER = new ObjectMapper();

    private final String apiKey;
    private final String model;
    @Nullable
    private final ShadowingRuntimeSettingsService runtimeSettings;
    private final OpenAiCompatibleSttAdapter sttAdapter;

    public GroqWhisperClient(String apiKey, String model) {
        this(apiKey, model, null);
    }

    @Autowired
    public GroqWhisperClient(
            @Value("${app.shadowing.groq-api-key:}") String apiKey,
            @Value("${app.shadowing.groq-model:whisper-large-v3-turbo}") String model,
            @Autowired(required = false) @Nullable ShadowingRuntimeSettingsService runtimeSettings) {
        this.apiKey = apiKey;
        this.model = model;
        this.runtimeSettings = runtimeSettings;
        this.sttAdapter = new OpenAiCompatibleSttAdapter(MAPPER);
    }

    private String effectiveUrl() {
        return runtimeSettings != null ? runtimeSettings.sttTranscriptionsUrl() : SttConfig.DEFAULT_GROQ_URL;
    }

    private String effectiveKey() {
        return runtimeSettings != null ? runtimeSettings.sttApiKey() : apiKey;
    }

    private String effectiveModel() {
        return runtimeSettings != null ? runtimeSettings.sttModel() : model;
    }

    public boolean isConfigured() {
        String key = effectiveKey();
        return (key != null && !key.isBlank()) || AiEndpointValidator.isLocalBaseUrl(effectiveUrl());
    }

    public String transcribe(Path audioFile, String mimeType) throws IOException, InterruptedException {
        String json = sendGroqRequest(audioFile, mimeType);
        JsonNode node = MAPPER.readTree(json);
        String text = node.path("text").asText("");
        if (text.isBlank()) {
            throw new IOException("Whisper không nhận dạng được lời nói trong bản ghi");
        }
        return text.trim();
    }

    /** Hook protected để test override mà không cần gọi mạng thật. */
    protected String sendGroqRequest(Path audioFile, String mimeType) throws IOException, InterruptedException {
        byte[] fileBytes = Files.readAllBytes(audioFile);
        String boundary = "----TnEnglishShadowingBoundary" + System.nanoTime();
        byte[] body = buildMultipartBody(boundary, audioFile.getFileName().toString(), fileBytes, mimeType);
        SttConfig config = SttConfig.of(effectiveUrl(), effectiveKey(), effectiveModel(), 120);
        return sttAdapter.postMultipartWithRetry(config, body, boundary);
    }

    byte[] buildMultipartBody(String boundary, String fileName, byte[] fileBytes, String mimeType)
            throws IOException {
        return OpenAiCompatibleSttAdapter.buildMultipartBody(
                boundary, effectiveModel(), "en", fileName, fileBytes, mimeType, false);
    }
}
