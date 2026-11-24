package com.example.tnenglish.speakingservice.integration;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import com.example.tnenglish.speakingservice.SpeakingProperties;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;
import org.springframework.stereotype.Component;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.time.Instant;
import java.util.Map;

import com.fasterxml.jackson.core.type.TypeReference;

/** Gọi provider ngoài transaction. Không log body vì có thể chứa token hoặc transcript. */
@Component
public class ProviderClients {
    private final SpeakingProperties properties;
    private final ObjectMapper mapper;
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();

    public ProviderClients(SpeakingProperties properties, ObjectMapper mapper) {
        this.properties = properties;
        this.mapper = mapper;
    }

    public Grant grant(String instruction, Instant expireAt, String resumeHandle) {
        if (!properties.geminiConfigured()) throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        if (!properties.geminiEndpoint().startsWith("https://generativelanguage.googleapis.com")) {
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        }
        try {
            ObjectNode setup = mapper.createObjectNode();
            setup.put("model", "models/" + properties.geminiModel());
            ObjectNode generation = setup.putObject("generationConfig");
            generation.putArray("responseModalities").add("AUDIO");
            generation.putObject("speechConfig").putObject("voiceConfig").putObject("prebuiltVoiceConfig")
                    .put("voiceName", properties.voices().getFirst());
            setup.putObject("inputAudioTranscription");
            setup.putObject("outputAudioTranscription");
            ObjectNode resumption = setup.putObject("sessionResumption");
            if (resumeHandle != null && !resumeHandle.isBlank()) resumption.put("handle", resumeHandle);
            setup.putObject("systemInstruction").putArray("parts").addObject().put("text", instruction);
            ObjectNode body = mapper.createObjectNode();
            body.put("uses", 1);
            body.put("expireTime", expireAt.toString());
            body.put("newSessionExpireTime", Instant.now().plusSeconds(60).toString());
            body.set("bidiGenerateContentSetup", setup);
            HttpRequest request = HttpRequest.newBuilder()
                    .uri(URI.create(properties.geminiEndpoint() + "/v1beta/auth_tokens"))
                    .timeout(Duration.ofSeconds(8))
                    .header("x-goog-api-key", properties.geminiApiKey())
                    .header("Content-Type", "application/json")
                    .POST(HttpRequest.BodyPublishers.ofString(mapper.writeValueAsString(body)))
                    .build();
            HttpResponse<String> response = http.send(request, HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() >= 500 || response.statusCode() == 429) {
                throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
            }
            if (response.statusCode() >= 400) throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
            JsonNode json = mapper.readTree(response.body());
            String token = json.path("name").asText("");
            if (token.isBlank()) throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
            Map<String, Object> setupMap = mapper.convertValue(setup, new TypeReference<>() {});
            return new Grant(token, properties.geminiWebsocket(), properties.geminiModel(), expireAt, setupMap);
        } catch (AppException ex) {
            throw ex;
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        } catch (Exception ex) {
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        }
    }

    public String transcribe(byte[] audio, String mime) {
        if (!properties.groqConfigured()) throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        try {
            String boundary = "speaking-" + System.nanoTime();
            byte[] head = ("--" + boundary + "\r\nContent-Disposition: form-data; name=\"model\"\r\n\r\n"
                    + properties.groqModel() + "\r\n--" + boundary
                    + "\r\nContent-Disposition: form-data; name=\"file\"; filename=\"turn.webm\"\r\nContent-Type: "
                    + mime + "\r\n\r\n").getBytes();
            byte[] tail = ("\r\n--" + boundary + "--\r\n").getBytes();
            byte[] payload = new byte[head.length + audio.length + tail.length];
            System.arraycopy(head, 0, payload, 0, head.length);
            System.arraycopy(audio, 0, payload, head.length, audio.length);
            System.arraycopy(tail, 0, payload, head.length + audio.length, tail.length);
            HttpRequest request = HttpRequest.newBuilder()
                    .uri(URI.create("https://api.groq.com/openai/v1/audio/transcriptions"))
                    .timeout(Duration.ofSeconds(25))
                    .header("Authorization", "Bearer " + properties.groqApiKey())
                    .header("Content-Type", "multipart/form-data; boundary=" + boundary)
                    .POST(HttpRequest.BodyPublishers.ofByteArray(payload))
                    .build();
            return textField(send(request), "text");
        } catch (AppException ex) {
            throw ex;
        } catch (Exception ex) {
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        }
    }

    public String converse(String instruction, String transcript) {
        if (!properties.textConfigured()) throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        URI uri = chatUri();
        try {
            ObjectNode body = mapper.createObjectNode();
            body.put("model", properties.textModel());
            body.put("temperature", 0.4);
            var messages = body.putArray("messages");
            messages.addObject().put("role", "system").put("content", instruction);
            messages.addObject().put("role", "user").put("content", transcript);
            HttpRequest request = HttpRequest.newBuilder().uri(uri)
                    .timeout(Duration.ofSeconds(25))
                    .header("Authorization", "Bearer " + properties.textApiKey())
                    .header("Content-Type", "application/json")
                    .POST(HttpRequest.BodyPublishers.ofString(mapper.writeValueAsString(body)))
                    .build();
            JsonNode json = send(request);
            String text = json.path("choices").path(0).path("message").path("content").asText("").strip();
            if (text.isBlank() || text.length() > 500) throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
            return text;
        } catch (AppException ex) {
            throw ex;
        } catch (Exception ex) {
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        }
    }

    public byte[] speak(String text) {
        if (!properties.ttsConfigured() || text.length() > 500) throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        try {
            ObjectNode body = mapper.createObjectNode();
            body.put("text", text);
            body.put("model_id", "eleven_multilingual_v2");
            HttpRequest request = HttpRequest.newBuilder()
                    .uri(URI.create("https://api.elevenlabs.io/v1/text-to-speech/" + properties.elevenLabsVoice()))
                    .timeout(Duration.ofSeconds(25))
                    .header("xi-api-key", properties.elevenLabsApiKey())
                    .header("Accept", "audio/mpeg")
                    .header("Content-Type", "application/json")
                    .POST(HttpRequest.BodyPublishers.ofString(mapper.writeValueAsString(body)))
                    .build();
            HttpResponse<byte[]> response = http.send(request, HttpResponse.BodyHandlers.ofByteArray());
            if (response.statusCode() >= 400 || response.body().length == 0 || response.body().length > 2_000_000) {
                throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
            }
            return response.body();
        } catch (AppException ex) {
            throw ex;
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        } catch (Exception ex) {
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        }
    }

    private URI chatUri() {
        URI uri;
        try { uri = URI.create(properties.textBaseUrl()); }
        catch (IllegalArgumentException ex) { throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE); }
        if (!"https".equalsIgnoreCase(uri.getScheme()) || uri.getUserInfo() != null || uri.getQuery() != null) {
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        }
        String host = uri.getHost() == null ? "" : uri.getHost();
        String path = uri.getPath() == null ? "" : uri.getPath().replaceAll("/$+", "");
        boolean approved = ("openrouter.ai".equals(host) && "/api/v1".equals(path))
                || ("api.openai.com".equals(host) && "/v1".equals(path));
        if (!approved) throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        return URI.create(uri.getScheme() + "://" + host + path + "/chat/completions");
    }

    private JsonNode send(HttpRequest request) throws Exception {
        HttpResponse<String> response = http.send(request, HttpResponse.BodyHandlers.ofString());
        if (response.statusCode() >= 400) throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        return mapper.readTree(response.body());
    }

    private String textField(JsonNode json, String field) {
        String text = json.path(field).asText("").strip();
        if (text.isBlank()) throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        return text;
    }

    public record Grant(String token, String endpoint, String model, Instant expiresAt, Map<String, Object> setup) {}
}
