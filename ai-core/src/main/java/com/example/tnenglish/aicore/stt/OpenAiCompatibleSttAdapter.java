package com.example.tnenglish.aicore.stt;

import com.example.tnenglish.aicore.core.AiErrorFormatter;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Locale;

/**
 * Adapter multipart HTTP/1.1 duy nhất cho các provider STT chuẩn OpenAI-compatible
 * (Groq Whisper, OpenAI Whisper, faster-whisper local...).
 * Hỗ trợ cả chế độ lấy text gọn ({@code json}) lẫn chế độ lấy timestamps ({@code verbose_json} + word + segment).
 */
public class OpenAiCompatibleSttAdapter implements SttPort {

    private final ObjectMapper mapper;
    private final HttpClient httpClient;

    public OpenAiCompatibleSttAdapter() {
        this(new ObjectMapper());
    }

    public OpenAiCompatibleSttAdapter(ObjectMapper mapper) {
        this(mapper, HttpClient.newBuilder()
                .version(HttpClient.Version.HTTP_1_1)
                .connectTimeout(Duration.ofSeconds(15))
                .build());
    }

    public OpenAiCompatibleSttAdapter(ObjectMapper mapper, HttpClient httpClient) {
        this.mapper = mapper;
        this.httpClient = httpClient;
    }

    @Override
    public String transcribeRaw(SttConfig config, byte[] audioBytes, String fileName, String mimeType,
                                boolean verboseWithTimestamps) throws IOException, InterruptedException {
        String boundary = "----TnEnglishSttBoundary" + System.nanoTime();
        byte[] body = buildMultipartBody(boundary, config.model(), config.language(),
                fileName, audioBytes, mimeType, verboseWithTimestamps);
        return postMultipartWithRetry(config, body, boundary);
    }

    @Override
    public String transcribeText(SttConfig config, byte[] audioBytes, String fileName, String mimeType)
            throws IOException, InterruptedException {
        String json = transcribeRaw(config, audioBytes, fileName, mimeType, false);
        JsonNode node = mapper.readTree(json);
        String text = node.path("text").asText("").strip();
        if (text.isBlank()) {
            throw new IOException("Whisper không nhận dạng được lời nói trong bản ghi");
        }
        return text;
    }

    /** Gửi multipart body đã tạo sẵn kèm retry cho lỗi mạng/TLS/429/5xx. */
    public String postMultipartWithRetry(SttConfig config, byte[] body, String boundary)
            throws IOException, InterruptedException {
        int maxAttempts = Math.max(1, config.maxAttempts());
        long backoff = Math.max(0L, config.retryBackoffMillis());
        IOException lastFailure = null;
        for (int attempt = 1; attempt <= maxAttempts; attempt++) {
            try {
                HttpRequest.Builder builder = HttpRequest.newBuilder()
                        .uri(URI.create(config.transcriptionsUrl()))
                        .timeout(Duration.ofSeconds(Math.max(5, config.timeoutSeconds())))
                        .header("Content-Type", "multipart/form-data; boundary=" + boundary)
                        .POST(HttpRequest.BodyPublishers.ofByteArray(body));
                if (config.apiKey() != null && !config.apiKey().isBlank()) {
                    builder.header("Authorization", "Bearer " + config.apiKey().trim());
                }
                HttpResponse<String> response = httpClient.send(
                        builder.build(), HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
                int status = response.statusCode();
                if (status < 200 || status >= 300) {
                    throw new IOException("STT API HTTP " + status + ": "
                            + AiErrorFormatter.abbreviate(response.body(), 300));
                }
                return response.body();
            } catch (IOException e) {
                lastFailure = e;
                String lower = e.getMessage() == null ? "" : e.getMessage().toLowerCase(Locale.ROOT);
                boolean retryable = !lower.contains("http 4") || lower.contains("http 429");
                if (attempt == maxAttempts || !retryable) {
                    throw e;
                }
                if (backoff > 0) {
                    Thread.sleep(backoff * attempt);
                }
            }
        }
        throw lastFailure != null ? lastFailure : new IOException("Gọi STT API thất bại");
    }

    /**
     * Xây multipart/form-data chuẩn cho {@code /audio/transcriptions}.
     * Khi {@code verboseWithTimestamps=true}, luôn yêu cầu CẢ {@code word} lẫn {@code segment}
     * để Groq trả đủ {@code segments[]} và {@code words[]}.
     */
    public static byte[] buildMultipartBody(String boundary, String model, String language,
                                            String fileName, byte[] fileBytes, String mimeType,
                                            boolean verboseWithTimestamps) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        writeFormField(out, boundary, "model", model);
        writeFormField(out, boundary, "response_format", verboseWithTimestamps ? "verbose_json" : "json");
        if (language != null && !language.isBlank()) {
            writeFormField(out, boundary, "language", language);
        }
        if (verboseWithTimestamps) {
            writeFormField(out, boundary, "timestamp_granularities[]", "word");
            writeFormField(out, boundary, "timestamp_granularities[]", "segment");
        }
        String safeFile = (fileName == null || fileName.isBlank()) ? "audio.mp3" : fileName;
        String safeMime = (mimeType == null || mimeType.isBlank()) ? "application/octet-stream" : mimeType;
        out.write(("--" + boundary + "\r\n").getBytes(StandardCharsets.UTF_8));
        out.write(("Content-Disposition: form-data; name=\"file\"; filename=\"" + safeFile + "\"\r\n")
                .getBytes(StandardCharsets.UTF_8));
        out.write(("Content-Type: " + safeMime + "\r\n\r\n").getBytes(StandardCharsets.UTF_8));
        out.write(fileBytes);
        out.write("\r\n".getBytes(StandardCharsets.UTF_8));
        out.write(("--" + boundary + "--\r\n").getBytes(StandardCharsets.UTF_8));
        return out.toByteArray();
    }

    private static void writeFormField(ByteArrayOutputStream out, String boundary, String name, String value)
            throws IOException {
        out.write(("--" + boundary + "\r\n").getBytes(StandardCharsets.UTF_8));
        out.write(("Content-Disposition: form-data; name=\"" + name + "\"\r\n\r\n")
                .getBytes(StandardCharsets.UTF_8));
        out.write(value.getBytes(StandardCharsets.UTF_8));
        out.write("\r\n".getBytes(StandardCharsets.UTF_8));
    }
}
