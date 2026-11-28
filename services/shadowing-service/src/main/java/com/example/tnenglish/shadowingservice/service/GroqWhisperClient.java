package com.example.tnenglish.shadowingservice.service;

import com.example.tnenglish.mediacore.OpenAiSttProber;
import com.example.tnenglish.shadowingservice.operations.ShadowingRuntimeSettingsService;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.lang.Nullable;
import org.springframework.stereotype.Component;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;

/**
 * Fallback engine: transcribe bản ghi bằng Groq Whisper (whisper-large-v3-turbo)
 * rồi so khớp từ với transcript gốc bằng {@link LcsWordScorer}.
 * Mô hình theo MediaProcessingService của dictation-service (multipart tự build,
 * HTTP/1.1, retry 3 lần) nhưng chỉ lấy trường text — shadowing không cần mốc thời gian.
 */
@Component
@Slf4j
public class GroqWhisperClient {

    private static final ObjectMapper MAPPER = new ObjectMapper();
    private static final String GROQ_TRANSCRIPTION_URL =
            "https://api.groq.com/openai/v1/audio/transcriptions";
    private static final int MAX_ATTEMPTS = 3;
    private static final long RETRY_BACKOFF_MILLIS = 1500;

    private final String apiKey;
    private final String model;
    @Nullable
    private final ShadowingRuntimeSettingsService runtimeSettings;
    private final HttpClient httpClient;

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
        this.httpClient = HttpClient.newBuilder()
                .version(HttpClient.Version.HTTP_1_1)
                .connectTimeout(Duration.ofSeconds(15))
                .build();
    }

    private String effectiveUrl() {
        return runtimeSettings != null ? runtimeSettings.sttTranscriptionsUrl() : GROQ_TRANSCRIPTION_URL;
    }

    private String effectiveKey() {
        return runtimeSettings != null ? runtimeSettings.sttApiKey() : apiKey;
    }

    private String effectiveModel() {
        return runtimeSettings != null ? runtimeSettings.sttModel() : model;
    }

    public boolean isConfigured() {
        String key = effectiveKey();
        return (key != null && !key.isBlank()) || OpenAiSttProber.isLocalBaseUrl(effectiveUrl());
    }

    /**
     * @param audioFile file bản ghi (mp3 sau transcode, hoặc bản gốc webm/mp4 —
     *                  Groq chấp nhận cả webm, đã kiểm chứng docs Groq speech-to-text).
     * @param mimeType  content-type gắn vào file part.
     * @return văn bản Whisper nghe được.
     */
    public String transcribe(Path audioFile, String mimeType) throws IOException, InterruptedException {
        String json = sendGroqRequest(audioFile, mimeType);
        JsonNode node = MAPPER.readTree(json);
        String text = node.path("text").asText("");
        if (text.isBlank()) {
            throw new IOException("Whisper không nhận dạng được lời nói trong bản ghi");
        }
        return text.trim();
    }

    /** Tách riêng để test override mà không cần mạng. Retry giống dictation worker. */
    protected String sendGroqRequest(Path audioFile, String mimeType) throws IOException, InterruptedException {
        byte[] fileBytes = Files.readAllBytes(audioFile);
        String boundary = "----TnEnglishShadowingBoundary" + System.nanoTime();
        byte[] body = buildMultipartBody(boundary, audioFile.getFileName().toString(), fileBytes, mimeType);

        IOException lastFailure = null;
        for (int attempt = 1; attempt <= MAX_ATTEMPTS; attempt++) {
            try {
                String activeKey = effectiveKey();
                HttpRequest.Builder reqBuilder = HttpRequest.newBuilder()
                        .uri(URI.create(effectiveUrl()))
                        .timeout(Duration.ofSeconds(120))
                        .header("Content-Type", "multipart/form-data; boundary=" + boundary)
                        .POST(HttpRequest.BodyPublishers.ofByteArray(body));
                if (activeKey != null && !activeKey.isBlank()) {
                    reqBuilder.header("Authorization", "Bearer " + activeKey.trim());
                }
                HttpRequest request = reqBuilder.build();
                HttpResponse<String> response = httpClient.send(
                        request, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
                if (response.statusCode() < 200 || response.statusCode() >= 300) {
                    throw new IOException("Groq API HTTP " + response.statusCode()
                            + ": " + abbreviate(response.body()));
                }
                return response.body();
            } catch (IOException e) {
                lastFailure = e;
                boolean retryable = e.getMessage() == null
                        || !e.getMessage().toLowerCase().contains("http 4");
                if (attempt == MAX_ATTEMPTS || !retryable) {
                    throw e;
                }
                Thread.sleep(RETRY_BACKOFF_MILLIS * attempt);
            }
        }
        throw lastFailure;
    }

    /** Multipart body — method instance để dùng đúng model đã inject qua constructor. */
    byte[] buildMultipartBody(String boundary, String fileName, byte[] fileBytes, String mimeType)
            throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        writeField(out, boundary, "model", effectiveModel());
        writeField(out, boundary, "response_format", "json");
        writeField(out, boundary, "language", "en");

        out.write(("--" + boundary + "\r\n").getBytes(StandardCharsets.UTF_8));
        out.write(("Content-Disposition: form-data; name=\"file\"; filename=\"" + fileName + "\"\r\n")
                .getBytes(StandardCharsets.UTF_8));
        out.write(("Content-Type: " + (mimeType == null ? "application/octet-stream" : mimeType) + "\r\n\r\n")
                .getBytes(StandardCharsets.UTF_8));
        out.write(fileBytes);
        out.write(("\r\n--" + boundary + "--\r\n").getBytes(StandardCharsets.UTF_8));
        return out.toByteArray();
    }

    private static void writeField(ByteArrayOutputStream out, String boundary, String name, String value)
            throws IOException {
        out.write(("--" + boundary + "\r\n").getBytes(StandardCharsets.UTF_8));
        out.write(("Content-Disposition: form-data; name=\"" + name + "\"\r\n\r\n" + value + "\r\n")
                .getBytes(StandardCharsets.UTF_8));
    }

    private static String abbreviate(String s) {
        if (s == null) {
            return "";
        }
        return s.length() > 300 ? s.substring(0, 300) : s;
    }
}
