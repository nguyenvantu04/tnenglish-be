package com.example.tnenglish.mediacore;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.io.BufferedReader;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStreamReader;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.ArrayList;
import java.util.Collections;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.concurrent.TimeUnit;
import java.util.regex.Pattern;

/**
 * Kiểm tra năng lực thực tế (real probe) của provider STT OpenAI-compatible và môi trường yt-dlp
 * trước khi cho phép Admin lưu cấu hình.
 *
 * <p>Khác với kiểm tra /models đơn thuần, {@link #testSttTranscription} gửi một mẫu WAV hợp lệ
 * (~0.6 giây, 16 kHz mono, tạo trong RAM) tới đúng endpoint {@code POST /audio/transcriptions}
 * với {@code response_format=verbose_json} và {@code timestamp_granularities[]=word,segment}.
 * Nhờ đó mọi model chat (gpt-4o, llama...), model TTS/embedding hoặc model gõ sai tên đều bị
 * chặn NGAY trước khi lưu.
 */
public class OpenAiSttProber {

    private static final Logger log = LoggerFactory.getLogger(OpenAiSttProber.class);
    private static final ObjectMapper MAPPER = new ObjectMapper();
    private static final Pattern STT_MODEL_INCLUDE = Pattern.compile(
            "(?i)(whisper|transcribe|stt|asr|speech-to-text|faster-whisper|distil-whisper|sensevoice|parakeet|canary)");
    private static final Pattern STT_MODEL_EXCLUDE = Pattern.compile(
            "(?i)(tts|text-to-speech|embed|moderation|guard|vision|image|realtime|preview-tts)");
    private static final byte[] PROBE_WAV_BYTES = buildSilentProbeWav(16000, 600);

    private final HttpClient httpClient = HttpClient.newBuilder()
            .version(HttpClient.Version.HTTP_1_1)
            .connectTimeout(Duration.ofSeconds(10))
            .build();

    public record SttModelListResult(
            boolean ok,
            int statusCode,
            long latencyMs,
            String host,
            List<String> models,
            int totalModelsCount,
            String errorCode,
            String errorMessage
    ) {
    }

    public record SttProbeResult(
            boolean ok,
            int statusCode,
            long latencyMs,
            String host,
            String requestedModel,
            boolean supportsVerboseJson,
            boolean supportsSegments,
            boolean supportsWords,
            String preview,
            String errorCode,
            String errorMessage
    ) {
    }

    public record YtDlpProbeResult(
            boolean ok,
            String ytDlpVersion,
            String denoVersion,
            boolean cookiesFileConfigured,
            boolean cookiesFileReadable,
            String cookiesFromBrowser,
            boolean potProviderConfigured,
            boolean potProviderReachable,
            String message
    ) {
    }

    public SttModelListResult fetchSttModels(String rawBaseUrl, String apiKey) {
        long t0 = System.currentTimeMillis();
        String baseUrl;
        try {
            baseUrl = normalizeAndValidateBaseUrl(rawBaseUrl);
        } catch (IllegalArgumentException ex) {
            return new SttModelListResult(false, 0, 0, "", List.of(), 0, "INVALID_URL", ex.getMessage());
        }
        String host = hostOf(baseUrl);
        if (!isLocalBaseUrl(baseUrl) && (apiKey == null || apiKey.isBlank())) {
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
                        "HTTP_" + status, extractProviderError(response.body(), status));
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
                if (id.isEmpty()) {
                    continue;
                }
                total++;
                if (isLikelySttModel(id)) {
                    sttModels.add(id);
                }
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
                    "CONNECTION_ERROR", safeMessage(e));
        }
    }

    /**
     * Gửi mẫu WAV 0.6 giây thật tới {@code POST {baseUrl}/audio/transcriptions} để xác minh
     * endpoint + API key + model thực sự hỗ trợ STT {@code verbose_json} cho Dictation.
     */
    public SttProbeResult testSttTranscription(String rawBaseUrl, String apiKey, String rawModel) {
        long t0 = System.currentTimeMillis();
        String baseUrl;
        try {
            baseUrl = normalizeAndValidateBaseUrl(rawBaseUrl);
        } catch (IllegalArgumentException ex) {
            return new SttProbeResult(false, 0, 0, "", safeTrim(rawModel), false, false, false, "",
                    "INVALID_URL", ex.getMessage());
        }
        String host = hostOf(baseUrl);
        String model = safeTrim(rawModel);
        if (model.isEmpty()) {
            return new SttProbeResult(false, 0, 0, host, "", false, false, false, "",
                    "MISSING_MODEL", "Tên model STT không được để trống.");
        }
        if (model.length() > 120 || model.chars().anyMatch(Character::isISOControl)) {
            return new SttProbeResult(false, 0, 0, host, model, false, false, false, "",
                    "INVALID_MODEL", "Tên model không hợp lệ.");
        }
        if (!isLocalBaseUrl(baseUrl) && (apiKey == null || apiKey.isBlank())) {
            return new SttProbeResult(false, 0, 0, host, model, false, false, false, "",
                    "MISSING_API_KEY", "Cần nhập API Key cho endpoint bên ngoài.");
        }

        String endpoint = baseUrl + "/audio/transcriptions";
        try {
            String boundary = "----TnEnglishDictationProbe" + System.nanoTime();
            byte[] body = buildProbeMultipartBody(boundary, model);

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
                        "HTTP_" + status, extractProviderError(response.body(), status));
            }

            JsonNode root = MAPPER.readTree(response.body());
            boolean hasText = root.has("text");
            boolean supportsSegments = root.path("segments").isArray();
            boolean supportsWords = root.path("words").isArray();
            boolean hasDuration = root.has("duration") || root.has("task");
            boolean supportsVerboseJson = hasText && (supportsSegments || hasDuration);

            if (!supportsVerboseJson) {
                return new SttProbeResult(false, status, latency, host, model, false, supportsSegments, supportsWords,
                        abbreviate(response.body(), 140), "UNSUPPORTED_FORMAT",
                        "Model '" + model + "' không trả về định dạng verbose_json kèm segments[] mà Dictation yêu cầu.");
            }
            if (!supportsSegments) {
                return new SttProbeResult(false, status, latency, host, model, true, false, supportsWords,
                        abbreviate(response.body(), 140), "MISSING_SEGMENTS",
                        "Model '" + model + "' không hỗ trợ trả mảng segments[] (cần thiết để tách câu Dictation).");
            }

            String summary = supportsWords
                    ? "Hỗ trợ đầy đủ verbose_json (segments[] + words[])."
                    : "Hỗ trợ verbose_json (segments[]; mốc từng từ sẽ do Wav2Vec2 căn chỉnh).";
            return new SttProbeResult(true, status, latency, host, model, true, true, supportsWords,
                    summary, "", "");
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return new SttProbeResult(false, 0, System.currentTimeMillis() - t0, host, model, false, false, false, "",
                    "INTERRUPTED", "Yêu cầu kiểm tra bị ngắt.");
        } catch (Exception e) {
            return new SttProbeResult(false, 0, System.currentTimeMillis() - t0, host, model, false, false, false, "",
                    "CONNECTION_ERROR", safeMessage(e));
        }
    }

    public YtDlpProbeResult testYtDlpEnvironment(
            String ytDlpPath,
            String jsRuntimes,
            String cookiesFile,
            String cookiesFromBrowser,
            String potProviderUrl
    ) {
        String ytVer = runVersionCheck(ytDlpPath == null || ytDlpPath.isBlank() ? "yt-dlp" : ytDlpPath.trim());
        String denoVer = (jsRuntimes != null && jsRuntimes.toLowerCase(Locale.ROOT).contains("deno"))
                ? runVersionCheck("deno") : "";

        boolean hasCookiesFile = cookiesFile != null && !cookiesFile.isBlank();
        boolean cookiesReadable = false;
        if (hasCookiesFile) {
            try {
                Path p = Path.of(cookiesFile.trim()).toAbsolutePath().normalize();
                cookiesReadable = Files.isRegularFile(p) && Files.isReadable(p);
            } catch (Exception ignored) {
                cookiesReadable = false;
            }
        }

        boolean hasPot = potProviderUrl != null && !potProviderUrl.isBlank();
        boolean potReachable = false;
        if (hasPot) {
            potReachable = probeHttpReachable(potProviderUrl.trim());
        }

        boolean ok = !ytVer.isEmpty()
                && (!hasCookiesFile || cookiesReadable)
                && (!hasPot || potReachable);

        List<String> notes = new ArrayList<>();
        notes.add(ytVer.isEmpty() ? "Không chạy được yt-dlp" : "yt-dlp " + ytVer);
        if (jsRuntimes != null && jsRuntimes.toLowerCase(Locale.ROOT).contains("deno")) {
            notes.add(denoVer.isEmpty() ? "Chưa tìm thấy deno trên PATH" : "deno " + denoVer);
        }
        if (hasCookiesFile) {
            notes.add(cookiesReadable ? "File cookies đọc được" : "File cookies không tồn tại hoặc không đọc được");
        }
        if (hasPot) {
            notes.add(potReachable ? "PO Token provider phản hồi" : "PO Token provider không kết nối được");
        }
        return new YtDlpProbeResult(
                ok, ytVer, denoVer, hasCookiesFile, cookiesReadable,
                safeTrim(cookiesFromBrowser), hasPot, potReachable, String.join(" · ", notes));
    }

    private String runVersionCheck(String binary) {
        if (binary == null || binary.isBlank() || binary.startsWith("-") || binary.chars().anyMatch(Character::isISOControl)) {
            return "";
        }
        try {
            ProcessBuilder pb = new ProcessBuilder(binary, "--version");
            pb.redirectErrorStream(true);
            Process process = pb.start();
            if (!process.waitFor(8, TimeUnit.SECONDS)) {
                process.destroyForcibly();
                return "";
            }
            try (BufferedReader reader = new BufferedReader(
                    new InputStreamReader(process.getInputStream(), StandardCharsets.UTF_8))) {
                String firstLine = reader.readLine();
                return (process.exitValue() == 0 && firstLine != null) ? firstLine.trim() : "";
            }
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return "";
        } catch (Exception e) {
            log.debug("Không kiểm tra được phiên bản {}: {}", binary, e.getMessage());
            return "";
        }
    }

    private boolean probeHttpReachable(String rawUrl) {
        try {
            URI uri = URI.create(rawUrl);
            String scheme = uri.getScheme() == null ? "" : uri.getScheme().toLowerCase(Locale.ROOT);
            if (!"http".equals(scheme) && !"https".equals(scheme)) {
                return false;
            }
            HttpRequest req = HttpRequest.newBuilder()
                    .uri(uri)
                    .timeout(Duration.ofSeconds(5))
                    .GET()
                    .build();
            HttpResponse<Void> res = httpClient.send(req, HttpResponse.BodyHandlers.discarding());
            return res.statusCode() > 0 && res.statusCode() < 500;
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return false;
        } catch (Exception e) {
            return false;
        }
    }

    private byte[] buildProbeMultipartBody(String boundary, String model) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        writeField(out, boundary, "model", model);
        writeField(out, boundary, "response_format", "verbose_json");
        writeField(out, boundary, "language", "en");
        writeField(out, boundary, "timestamp_granularities[]", "word");
        writeField(out, boundary, "timestamp_granularities[]", "segment");

        out.write(("--" + boundary + "\r\n").getBytes(StandardCharsets.UTF_8));
        out.write("Content-Disposition: form-data; name=\"file\"; filename=\"probe.wav\"\r\n"
                .getBytes(StandardCharsets.UTF_8));
        out.write("Content-Type: audio/wav\r\n\r\n".getBytes(StandardCharsets.UTF_8));
        out.write(PROBE_WAV_BYTES);
        out.write(("\r\n--" + boundary + "--\r\n").getBytes(StandardCharsets.UTF_8));
        return out.toByteArray();
    }

    private static void writeField(ByteArrayOutputStream out, String boundary, String name, String value)
            throws IOException {
        out.write(("--" + boundary + "\r\n").getBytes(StandardCharsets.UTF_8));
        out.write(("Content-Disposition: form-data; name=\"" + name + "\"\r\n\r\n")
                .getBytes(StandardCharsets.UTF_8));
        out.write(value.getBytes(StandardCharsets.UTF_8));
        out.write("\r\n".getBytes(StandardCharsets.UTF_8));
    }

    /** Tạo file WAV PCM 16-bit mono hợp lệ trong RAM (~19 KB) để probe endpoint STT thật. */
    private static byte[] buildSilentProbeWav(int sampleRate, int durationMs) {
        int numSamples = (sampleRate * durationMs) / 1000;
        int dataSize = numSamples * 2;
        ByteBuffer buf = ByteBuffer.allocate(44 + dataSize).order(ByteOrder.LITTLE_ENDIAN);
        buf.put("RIFF".getBytes(StandardCharsets.US_ASCII));
        buf.putInt(36 + dataSize);
        buf.put("WAVE".getBytes(StandardCharsets.US_ASCII));
        buf.put("fmt ".getBytes(StandardCharsets.US_ASCII));
        buf.putInt(16);
        buf.putShort((short) 1);
        buf.putShort((short) 1);
        buf.putInt(sampleRate);
        buf.putInt(sampleRate * 2);
        buf.putShort((short) 2);
        buf.putShort((short) 16);
        buf.put("data".getBytes(StandardCharsets.US_ASCII));
        buf.putInt(dataSize);
        for (int i = 0; i < numSamples; i++) {
            buf.putShort((short) 0);
        }
        return buf.array();
    }

    public static String normalizeAndValidateBaseUrl(String raw) {
        String trimmed = safeTrim(raw);
        if (trimmed.isEmpty()) {
            throw new IllegalArgumentException("Base URL của provider STT không được để trống.");
        }
        if (trimmed.length() > 300 || trimmed.chars().anyMatch(Character::isISOControl)) {
            throw new IllegalArgumentException("Base URL quá dài hoặc chứa ký tự không hợp lệ.");
        }
        // Admin có thể dán nguyên .../audio/transcriptions → chuẩn hoá về Base URL gốc.
        if (trimmed.endsWith("/audio/transcriptions")) {
            trimmed = trimmed.substring(0, trimmed.length() - "/audio/transcriptions".length());
        }
        while (trimmed.endsWith("/")) {
            trimmed = trimmed.substring(0, trimmed.length() - 1);
        }
        URI uri;
        try {
            uri = URI.create(trimmed);
        } catch (IllegalArgumentException ex) {
            throw new IllegalArgumentException("Base URL không đúng định dạng URI.");
        }
        String scheme = uri.getScheme() == null ? "" : uri.getScheme().toLowerCase(Locale.ROOT);
        String host = uri.getHost() == null ? "" : uri.getHost().toLowerCase(Locale.ROOT);
        boolean localHttp = "http".equals(scheme) && ("localhost".equals(host) || "127.0.0.1".equals(host));
        if ((!"https".equals(scheme) && !localHttp)
                || host.isBlank()
                || uri.getUserInfo() != null
                || uri.getQuery() != null
                || uri.getFragment() != null) {
            throw new IllegalArgumentException(
                    "Chỉ chấp nhận URL https:// (hoặc http://localhost / http://127.0.0.1 khi chạy local).");
        }
        return trimmed;
    }

    public static boolean isLocalBaseUrl(String baseUrl) {
        if (baseUrl == null || baseUrl.isBlank()) {
            return false;
        }
        try {
            URI uri = URI.create(baseUrl.trim());
            String host = uri.getHost() == null ? "" : uri.getHost().toLowerCase(Locale.ROOT);
            return "localhost".equals(host) || "127.0.0.1".equals(host);
        } catch (Exception ignored) {
            return false;
        }
    }

    public static String hostOf(String url) {
        if (url == null || url.isBlank()) {
            return "";
        }
        try {
            URI uri = URI.create(url.trim());
            String host = uri.getHost() == null ? "" : uri.getHost();
            return uri.getPort() > 0 ? host + ":" + uri.getPort() : host;
        } catch (Exception ignored) {
            return "";
        }
    }

    static boolean isLikelySttModel(String modelId) {
        if (modelId == null || modelId.isBlank()) {
            return false;
        }
        return STT_MODEL_INCLUDE.matcher(modelId).find() && !STT_MODEL_EXCLUDE.matcher(modelId).find();
    }

    private static String extractProviderError(String body, int status) {
        if (body != null && !body.isBlank()) {
            try {
                JsonNode root = MAPPER.readTree(body);
                String msg = root.path("error").path("message").asText("");
                if (msg.isBlank()) {
                    msg = root.path("message").asText("");
                }
                if (!msg.isBlank()) {
                    return abbreviate(msg, 240);
                }
            } catch (Exception ignored) {
                // fallback to plain snippet
            }
            return abbreviate(body, 220);
        }
        return "Provider trả về HTTP " + status;
    }

    private static String safeMessage(Exception e) {
        String msg = e.getMessage();
        return (msg == null || msg.isBlank()) ? e.getClass().getSimpleName() : abbreviate(msg, 240);
    }

    private static String safeTrim(String value) {
        return value == null ? "" : value.trim();
    }

    private static String abbreviate(String value, int max) {
        if (value == null) return "";
        String clean = value.replaceAll("\\s+", " ").trim();
        return clean.length() > max ? clean.substring(0, max) + "…" : clean;
    }
}
