package com.example.tnenglish.mediacore;

import com.example.tnenglish.aicore.core.AiEndpointValidator;
import com.example.tnenglish.aicore.probe.OpenAiCompatibleSttProber;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.concurrent.TimeUnit;

/**
 * Facade kiểm tra năng lực provider STT (uỷ quyền cho {@link OpenAiCompatibleSttProber} trong {@code tnenglish-ai-core})
 * và kiểm tra môi trường {@code yt-dlp} cục bộ của {@code tnenglish-media-core}.
 */
public class OpenAiSttProber {

    private static final Logger log = LoggerFactory.getLogger(OpenAiSttProber.class);

    private final OpenAiCompatibleSttProber delegate = new OpenAiCompatibleSttProber();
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
        var r = delegate.fetchSttModels(rawBaseUrl, apiKey);
        return new SttModelListResult(r.ok(), r.statusCode(), r.latencyMs(), r.host(),
                r.models(), r.totalModelsCount(), r.errorCode(), r.errorMessage());
    }

    public SttProbeResult testSttTranscription(String rawBaseUrl, String apiKey, String rawModel) {
        var r = delegate.testSttTranscription(rawBaseUrl, apiKey, rawModel);
        return new SttProbeResult(r.ok(), r.statusCode(), r.latencyMs(), r.host(), r.requestedModel(),
                r.supportsVerboseJson(), r.supportsSegments(), r.supportsWords(),
                r.preview(), r.errorCode(), r.errorMessage());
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

    public static String normalizeAndValidateBaseUrl(String raw) {
        return AiEndpointValidator.normalizeSttBaseUrl(raw);
    }

    public static boolean isLocalBaseUrl(String baseUrl) {
        return AiEndpointValidator.isLocalBaseUrl(baseUrl);
    }

    public static String hostOf(String url) {
        return AiEndpointValidator.hostOf(url);
    }

    static boolean isLikelySttModel(String modelId) {
        return OpenAiCompatibleSttProber.isLikelySttModel(modelId);
    }

    private static String safeTrim(String value) {
        return value == null ? "" : value.trim();
    }
}
