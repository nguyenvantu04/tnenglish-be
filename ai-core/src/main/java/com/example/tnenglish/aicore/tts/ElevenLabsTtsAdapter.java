package com.example.tnenglish.aicore.tts;

import com.example.tnenglish.aicore.core.AiErrorCode;
import com.example.tnenglish.aicore.core.AiProviderException;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;

/** Adapter tổng hợp giọng nói MP3 qua ElevenLabs TTS. */
public class ElevenLabsTtsAdapter implements TtsPort {

    public static final String DEFAULT_MODEL = "eleven_multilingual_v2";

    private final ObjectMapper mapper;
    private final HttpClient http;

    public ElevenLabsTtsAdapter(ObjectMapper mapper) {
        this(mapper, HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build());
    }

    public ElevenLabsTtsAdapter(ObjectMapper mapper, HttpClient http) {
        this.mapper = mapper;
        this.http = http;
    }

    @Override
    public byte[] synthesize(TtsRequest request) {
        return synthesizeMp3(request.baseUrl(),request.apiKey(),request.voice(),request.text(),request.model());
    }

    public byte[] synthesizeMp3(String apiKey, String voiceId, String text) {
        return synthesizeMp3(null,apiKey,voiceId,text,null);
    }
    private byte[] synthesizeMp3(String baseUrl,String apiKey,String voiceId,String text,String model) {
        String endpoint=com.example.tnenglish.aicore.core.AiEndpointValidator.normalizeHttpsOrLocal(
                baseUrl==null?"https://api.elevenlabs.io/v1":baseUrl);
        if(voiceId==null||!voiceId.matches("[A-Za-z0-9_-]{1,160}"))
            throw new AiProviderException(AiErrorCode.MISSING_CONFIG,"Voice không hợp lệ.");
        if (apiKey == null || apiKey.isBlank() || voiceId == null || voiceId.isBlank()
                || text == null || text.length() > 500) {
            throw new AiProviderException(AiErrorCode.PROVIDER_UNAVAILABLE, "ElevenLabs chưa cấu hình hoặc văn bản quá dài.");
        }
        try {
            ObjectNode body = mapper.createObjectNode();
            body.put("text", text);
            body.put("model_id", model==null?DEFAULT_MODEL:model);
            HttpRequest request = HttpRequest.newBuilder()
                    .uri(URI.create(endpoint+"/text-to-speech/"+voiceId.strip()))
                    .timeout(Duration.ofSeconds(25))
                    .header("xi-api-key", apiKey.strip())
                    .header("Accept", "audio/mpeg")
                    .header("Content-Type", "application/json")
                    .POST(HttpRequest.BodyPublishers.ofString(mapper.writeValueAsString(body)))
                    .build();
            HttpResponse<byte[]> response = http.send(request, HttpResponse.BodyHandlers.ofByteArray());
            if (response.statusCode() >= 400 || response.body().length == 0 || response.body().length > 2_000_000) {
                throw new AiProviderException(AiErrorCode.PROVIDER_UNAVAILABLE, response.statusCode(),
                        "ElevenLabs TTS trả về lỗi hoặc âm thanh không hợp lệ.");
            }
            return response.body();
        } catch (AiProviderException ex) {
            throw ex;
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw new AiProviderException(AiErrorCode.INTERRUPTED, "Yêu cầu ElevenLabs TTS bị gián đoạn.", ex);
        } catch (Exception ex) {
            throw new AiProviderException(AiErrorCode.PROVIDER_UNAVAILABLE, "Gọi ElevenLabs TTS thất bại.", ex);
        }
    }
}
