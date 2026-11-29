package com.example.tnenglish.aicore.probe;

import com.example.tnenglish.aicore.core.AiEndpointValidator;
import com.example.tnenglish.aicore.core.AiErrorFormatter;
import com.example.tnenglish.aicore.core.AiWavUtils;
import com.example.tnenglish.aicore.stt.OpenAiCompatibleSttAdapter;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.ArrayList;
import java.util.Collections;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;
import java.util.regex.Pattern;

/** Bộ kiểm thử thực tế (real probe) cho endpoint STT chuẩn OpenAI-compatible ({@code /audio/transcriptions}). */
public class OpenAiCompatibleSttProber {

    private static final ObjectMapper MAPPER = new ObjectMapper();
    private static final Pattern STT_MODEL_INCLUDE = Pattern.compile(
            "(?i)(whisper|transcribe|stt|asr|speech-to-text|faster-whisper|distil-whisper|sensevoice|parakeet|canary)");
    private static final Pattern STT_MODEL_EXCLUDE = Pattern.compile(
            "(?i)(tts|text-to-speech|embed|moderation|guard|vision|image|realtime|preview-tts)");
    private static final byte[] PROBE_WAV_BYTES = AiWavUtils.buildSilentWav(16000, 600);

    private final HttpClient httpClient;

    public OpenAiCompatibleSttProber() {
        this(HttpClient.newBuilder()
                .version(HttpClient.Version.HTTP_1_1)
                .connectTimeout(Duration.ofSeconds(10))
                .build());
    }

    public OpenAiCompatibleSttProber(HttpClient httpClient) {
        this.httpClient = httpClient;
    }

    public SttModelListResult fetchSttModels(String rawBaseUrl, String apiKey) {
        long t0 = System.currentTimeMillis();
        String baseUrl;
        try {
            baseUrl = AiEndpointValidator.normalizeSttBaseUrl(rawBaseUrl);
        } catch (IllegalArgumentException ex) {
            return new SttModelListResult(false, 0, 0, "", List.of(), 0, "INVALID_URL", ex.getMessage());
        }
        String host = AiEndpointValidator.hostOf(baseUrl);
        if (!AiEndpointValidator.isLocalBaseUrl(baseUrl) && (apiKey == null || apiKey.isBlank())) {
            return new SttModelListResult(false, 0, 0, host, List.of(), 0,
                    "MISSING_API_KEY", "Cần nhập API Key cho endpoint bên ngoài.");
        }
        try {
            HttpRequest.Builder reqBuilder = HttpRequest.newBuilder()
                    .uri(URI.create(baseUrl + "/models"))
                    .timeout(Duration.ofSeconds(15))
                    .header("Accept", "application/json")
                    .GET();
            if (apiKey != null && !apiKey.isBlank()) {
                reqBuilder.header("Authorization", "Bearer " + apiKey.trim());
            }
            HttpResponse<String> response = httpClient.send(
                    reqBuilder.build(), HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
            long latency = System.currentTimeMillis() - t0;
            int status = response.statusCode();
            if (status < 200 || status >= 300) {
                return new SttModelListResult(false, status, latency, host, List.of(), 0,
                        "HTTP_" + status, AiErrorFormatter.extractProviderErrorWithStatus(MAPPER, response.body(), status));
            }
            JsonNode root = MAPPER.readTree(response.body());
            JsonNode data = root.path("data");
            if (!data.isArray()) {
                return new SttModelListResult(false, status, latency, host, List.of(), 0,
                        "INVALID_RESPONSE", "Endpoint /models không trả về danh sách chuẩn OpenAI.");
            }
            Set<String> sttModels = new LinkedHashSet<>();
            int total = 0;
            for (JsonNode item : data) {
                String id = item.path("id").asText("").trim();
                if (id.isEmpty()) continue;
                total++;
                if (isLikelySttModel(id)) sttModels.add(id);
            }
            List<String> sorted = new ArrayList<>(sttModels);
            Collections.sort(sorted);
            if (sorted.isEmpty()) {
                return new SttModelListResult(false, status, latency, host, List.of(), total,
                        "NO_STT_MODELS", "Provider trả về " + total
                                + " model nhưng không có model nhận dạng giọng nói (Whisper/STT) nào.");
            }
            return new SttModelListResult(true, status, latency, host, sorted, total, "", "");
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return new SttModelListResult(false, 0, System.currentTimeMillis() - t0, host, List.of(), 0,
                    "INTERRUPTED", "Yêu cầu bị ngắt.");
        } catch (Exception e) {
            return new SttModelListResult(false, 0, System.currentTimeMillis() - t0, host, List.of(), 0,
                    "CONNECTION_ERROR", AiErrorFormatter.safeMessage(e, 240));
        }
    }

    public SttProbeResult testSttTranscription(String rawBaseUrl, String apiKey, String rawModel) {
        long t0 = System.currentTimeMillis();
        String baseUrl;
        String model = rawModel == null ? "" : rawModel.trim();
        try {
            baseUrl = AiEndpointValidator.normalizeSttBaseUrl(rawBaseUrl);
        } catch (IllegalArgumentException ex) {
            return new SttProbeResult(false, 0, 0, "", model, false, false, false, "",
                    "INVALID_URL", ex.getMessage());
        }
        String host = AiEndpointValidator.hostOf(baseUrl);
        if (model.isEmpty()) {
            return new SttProbeResult(false, 0, 0, host, "", false, false, false, "",
                    "MISSING_MODEL", "Tên model STT không được để trống.");
        }
        if (model.length() > 120 || model.chars().anyMatch(Character::isISOControl)) {
            return new SttProbeResult(false, 0, 0, host, model, false, false, false, "",
                    "INVALID_MODEL", "Tên model không hợp lệ.");
        }
        if (!AiEndpointValidator.isLocalBaseUrl(baseUrl) && (apiKey == null || apiKey.isBlank())) {
            return new SttProbeResult(false, 0, 0, host, model, false, false, false, "",
                    "MISSING_API_KEY", "Cần nhập API Key cho endpoint bên ngoài.");
        }
        String endpoint = baseUrl + "/audio/transcriptions";
        try {
            String boundary = "----TnEnglishSttProbe" + System.nanoTime();
            byte[] body = OpenAiCompatibleSttAdapter.buildMultipartBody(
                    boundary, model, "en", "probe.wav", PROBE_WAV_BYTES, "audio/wav", true);
            HttpRequest.Builder reqBuilder = HttpRequest.newBuilder()
                    .uri(URI.create(endpoint))
                    .timeout(Duration.ofSeconds(30))
                    .header("Content-Type", "multipart/form-data; boundary=" + boundary)
                    .POST(HttpRequest.BodyPublishers.ofByteArray(body));
            if (apiKey != null && !apiKey.isBlank()) {
                reqBuilder.header("Authorization", "Bearer " + apiKey.trim());
            }
            HttpResponse<String> response = httpClient.send(
                    reqBuilder.build(), HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
            long latency = System.currentTimeMillis() - t0;
            int status = response.statusCode();
            if (status < 200 || status >= 300) {
                return new SttProbeResult(false, status, latency, host, model, false, false, false, "",
                        "HTTP_" + status, AiErrorFormatter.extractProviderErrorWithStatus(MAPPER, response.body(), status));
            }
            JsonNode root = MAPPER.readTree(response.body());
            boolean hasText = root.has("text");
            boolean supportsSegments = root.path("segments").isArray();
            boolean supportsWords = root.path("words").isArray();
            boolean hasDuration = root.has("duration") || root.has("task");
            boolean supportsVerboseJson = hasText && (supportsSegments || hasDuration);
            if (!supportsVerboseJson) {
                return new SttProbeResult(false, status, latency, host, model, false, supportsSegments, supportsWords,
                        AiErrorFormatter.abbreviate(response.body(), 140), "UNSUPPORTED_FORMAT",
                        "Model '" + model + "' không trả về định dạng verbose_json kèm segments[] mà Dictation yêu cầu.");
            }
            if (!supportsSegments) {
                return new SttProbeResult(false, status, latency, host, model, true, false, supportsWords,
                        AiErrorFormatter.abbreviate(response.body(), 140), "MISSING_SEGMENTS",
                        "Model '" + model + "' không hỗ trợ trả mảng segments[] (cần thiết để tách câu Dictation).");
            }
            String summary = supportsWords
                    ? "Hỗ trợ đầy đủ verbose_json (segments[] + words[])."
                    : "Hỗ trợ verbose_json (segments[]; mốc từng từ sẽ do Wav2Vec2 căn chỉnh).";
            return new SttProbeResult(true, status, latency, host, model, true, true, supportsWords, summary, "", "");
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return new SttProbeResult(false, 0, System.currentTimeMillis() - t0, host, model, false, false, false, "",
                    "INTERRUPTED", "Yêu cầu kiểm tra bị ngắt.");
        } catch (Exception e) {
            return new SttProbeResult(false, 0, System.currentTimeMillis() - t0, host, model, false, false, false, "",
                    "CONNECTION_ERROR", AiErrorFormatter.safeMessage(e, 240));
        }
    }

    public static boolean isLikelySttModel(String modelId) {
        if (modelId == null || modelId.isBlank()) {
            return false;
        }
        return STT_MODEL_INCLUDE.matcher(modelId).find() && !STT_MODEL_EXCLUDE.matcher(modelId).find();
    }
}
