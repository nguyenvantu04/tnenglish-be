package com.example.tnenglish.aicore.realtime;

import com.example.tnenglish.aicore.core.AiEndpointValidator;
import com.example.tnenglish.aicore.core.AiErrorCode;
import com.example.tnenglish.aicore.core.AiProviderException;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.time.Instant;
import java.util.Map;

/** Adapter gọi {@code /v1beta/auth_tokens} của Google Gemini Live để cấp ephemeral grant. */
public class GeminiLiveGrantAdapter implements RealtimeGrantPort {

    private static final String DEFAULT_GOOGLE_BASE = "https://generativelanguage.googleapis.com";
    private static final String BIDI_WS_PATH =
            "/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContentConstrained";

    private final ObjectMapper mapper;
    private final HttpClient http;

    public GeminiLiveGrantAdapter(ObjectMapper mapper) {
        this(mapper, HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build());
    }

    public GeminiLiveGrantAdapter(ObjectMapper mapper, HttpClient http) {
        this.mapper = mapper;
        this.http = http;
    }

    @Override
    public RealtimeGrant issueGrant(RealtimeGrantConfig config, String instruction, Instant expireAt,
                                    String resumeHandle, String voiceName) {
        if (config == null || !config.isConfigured()) {
            throw new AiProviderException(AiErrorCode.MISSING_CONFIG, "Gemini Live chưa được cấu hình.");
        }
        String endpoint = AiEndpointValidator.normalizeHttpsOrLocal(
                (config.baseUrl() == null || config.baseUrl().isBlank()) ? DEFAULT_GOOGLE_BASE : config.baseUrl());
        String apiKey = config.apiKey().strip();
        String modelName = AiEndpointValidator.stripModelsPrefix(config.model());
        String resolvedVoice = (voiceName == null || voiceName.isBlank()) ? "Aoede" : voiceName.strip();
        try {
            ObjectNode setup = mapper.createObjectNode();
            setup.put("model", "models/" + modelName);
            ObjectNode generation = setup.putObject("generationConfig");
            generation.putArray("responseModalities").add("AUDIO");
            generation.putObject("speechConfig").putObject("voiceConfig").putObject("prebuiltVoiceConfig")
                    .put("voiceName", resolvedVoice);
            setup.putObject("inputAudioTranscription");
            setup.putObject("outputAudioTranscription");
            ObjectNode resumption = setup.putObject("sessionResumption");
            if (resumeHandle != null && !resumeHandle.isBlank()) {
                resumption.put("handle", resumeHandle);
            }
            setup.putObject("systemInstruction").putArray("parts").addObject().put("text", instruction);

            ObjectNode body = mapper.createObjectNode();
            body.put("uses", 1);
            body.put("expireTime", expireAt.toString());
            body.put("newSessionExpireTime", Instant.now().plusSeconds(60).toString());
            body.set("bidiGenerateContentSetup", setup);

            HttpRequest request = HttpRequest.newBuilder()
                    .uri(URI.create(endpoint + "/v1beta/auth_tokens"))
                    .timeout(Duration.ofSeconds(8))
                    .header("x-goog-api-key", apiKey)
                    .header("Content-Type", "application/json")
                    .POST(HttpRequest.BodyPublishers.ofString(mapper.writeValueAsString(body)))
                    .build();
            HttpResponse<String> response = http.send(request, HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() >= 400) {
                throw new AiProviderException(AiErrorCode.PROVIDER_UNAVAILABLE, response.statusCode(),
                        "Gemini auth_tokens trả về HTTP " + response.statusCode());
            }
            JsonNode json = mapper.readTree(response.body());
            String token = json.path("name").asText("");
            if (token.isBlank()) {
                throw new AiProviderException(AiErrorCode.INVALID_RESPONSE, "Gemini auth_tokens không trả token.");
            }
            Map<String, Object> setupMap = mapper.convertValue(setup, new TypeReference<>() {});
            String wsUrl = endpoint.startsWith(DEFAULT_GOOGLE_BASE)
                    ? ((config.defaultWebsocketUrl() == null || config.defaultWebsocketUrl().isBlank())
                            ? "wss://generativelanguage.googleapis.com" + BIDI_WS_PATH
                            : config.defaultWebsocketUrl())
                    : endpoint.replaceFirst("^https://", "wss://").replaceFirst("^http://", "ws://") + BIDI_WS_PATH;
            return new RealtimeGrant(token, wsUrl, modelName, expireAt, setupMap);
        } catch (AiProviderException ex) {
            throw ex;
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw new AiProviderException(AiErrorCode.INTERRUPTED, "Yêu cầu cấp grant Gemini Live bị gián đoạn.", ex);
        } catch (Exception ex) {
            throw new AiProviderException(AiErrorCode.PROVIDER_UNAVAILABLE, "Cấp grant Gemini Live thất bại.", ex);
        }
    }
}
