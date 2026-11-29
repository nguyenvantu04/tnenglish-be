package com.example.tnenglish.aicore.tts;

import com.example.tnenglish.aicore.core.AiEndpointValidator;
import com.example.tnenglish.aicore.core.AiErrorCode;
import com.example.tnenglish.aicore.core.AiProviderException;
import com.example.tnenglish.aicore.core.AiWavUtils;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.Base64;
import java.util.List;
import java.util.Locale;

/** Adapter tổng hợp giọng nói WAV 24kHz qua Gemini Native TTS (có failover qua danh sách model). */
public class GeminiNativeTtsAdapter implements TtsPort {

    private static final List<String> DEFAULT_TTS_CANDIDATES = List.of(
            "gemini-3.8-flash-lite-tts",
            "gemini-3.1-flash-tts-preview",
            "gemini-2.5-flash-preview-tts"
    );

    private final ObjectMapper mapper;
    private final HttpClient http;

    public GeminiNativeTtsAdapter(ObjectMapper mapper) {
        this(mapper, HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build());
    }

    public GeminiNativeTtsAdapter(ObjectMapper mapper, HttpClient http) {
        this.mapper = mapper;
        this.http = http;
    }

    @Override
    public byte[] synthesize(TtsRequest request) {
        return synthesizeWav(request.baseUrl(), request.apiKey(), request.voice(), request.text(),request.model());
    }

    public byte[] synthesizeWav(String baseUrl, String apiKey, String voiceName, String sampleText) {
        return synthesizeWav(baseUrl,apiKey,voiceName,sampleText,null);
    }
    private byte[] synthesizeWav(String baseUrl, String apiKey, String voiceName, String sampleText,String selectedModel) {
        if (selectedModel!=null&&!selectedModel.matches("[A-Za-z0-9._-]{1,160}"))
            throw new AiProviderException(AiErrorCode.MISSING_CONFIG,"Model TTS không hợp lệ.");
        if (apiKey == null || apiKey.isBlank()) {
            throw new AiProviderException(AiErrorCode.MISSING_CONFIG, "Thiếu API key Gemini.");
        }
        String endpoint = AiEndpointValidator.normalizeHttpsOrLocal(
                (baseUrl == null || baseUrl.isBlank()) ? "https://generativelanguage.googleapis.com" : baseUrl);
        final String payload;
        try {
            ObjectNode body = mapper.createObjectNode();
            body.putArray("contents").addObject().putArray("parts").addObject().put("text", sampleText);
            ObjectNode config = body.putObject("generationConfig");
            config.putArray("responseModalities").add("AUDIO");
            config.putObject("speechConfig").putObject("voiceConfig").putObject("prebuiltVoiceConfig")
                    .put("voiceName", voiceName);
            payload = mapper.writeValueAsString(body);
        } catch (Exception ex) {
            throw new AiProviderException(AiErrorCode.PROVIDER_UNAVAILABLE, "Không dựng được payload Gemini TTS.", ex);
        }
        String cleanKey = apiKey.strip();
        // A centrally selected model must never fall through to another model.
        for (String model : selectedModel==null?DEFAULT_TTS_CANDIDATES:List.of(selectedModel)) {
            try {
                HttpRequest request = HttpRequest.newBuilder()
                        .uri(URI.create(endpoint + "/v1beta/models/" + model + ":generateContent"))
                        .timeout(Duration.ofSeconds(12))
                        .header("x-goog-api-key", cleanKey)
                        .header("Content-Type", "application/json")
                        .POST(HttpRequest.BodyPublishers.ofString(payload))
                        .build();
                HttpResponse<String> response = http.send(request, HttpResponse.BodyHandlers.ofString());
                if (response.statusCode() >= 400) continue;
                JsonNode json = mapper.readTree(response.body());
                JsonNode inline = json.path("candidates").path(0).path("content").path("parts").path(0).path("inlineData");
                String b64 = inline.path("data").asText("");
                String mime = inline.path("mimeType").asText("").toLowerCase(Locale.ROOT);
                if (b64.isBlank()) continue;
                byte[] raw = Base64.getDecoder().decode(b64);
                if (raw.length == 0 || raw.length > 4_000_000) continue;
                if (mime.contains("wav") || (raw.length >= 4 && raw[0] == 'R' && raw[1] == 'I' && raw[2] == 'F' && raw[3] == 'F')) {
                    return raw;
                }
                return AiWavUtils.pcm16ToWav(raw, 24000, 1);
            } catch (InterruptedException ex) {
                Thread.currentThread().interrupt();
                throw new AiProviderException(AiErrorCode.INTERRUPTED, "Yêu cầu Gemini TTS bị gián đoạn.", ex);
            } catch (Exception ignored) {
                // Thử model TTS kế tiếp.
            }
        }
        throw new AiProviderException(AiErrorCode.PROVIDER_UNAVAILABLE, "Không tổng hợp được giọng nói từ Gemini TTS.");
    }
}
