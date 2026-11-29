package com.example.tnenglish.aicore.probe;

import com.example.tnenglish.aicore.core.AiEndpointValidator;
import com.example.tnenglish.aicore.core.AiErrorFormatter;
import com.example.tnenglish.aicore.core.AiProviderException;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.net.http.HttpTimeoutException;
import java.time.Duration;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;

/** Bộ kiểm thử kết nối & lọc danh sách model hỗ trợ Gemini Live ({@code bidiGenerateContent}). */
public class GeminiLiveProber {

    private static final String DEFAULT_BASE = "https://generativelanguage.googleapis.com";

    private final ObjectMapper mapper;
    private final HttpClient http;

    public GeminiLiveProber(ObjectMapper mapper) {
        this(mapper, HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build());
    }

    public GeminiLiveProber(ObjectMapper mapper, HttpClient http) {
        this.mapper = mapper;
        this.http = http;
    }

    public ConnectionProbeResult testConnection(String baseUrl, String apiKey, String model) {
        String cleanUrl = (baseUrl == null || baseUrl.isBlank()) ? DEFAULT_BASE : baseUrl.strip();
        String cleanKey = apiKey == null ? "" : apiKey.strip();
        String cleanModel = AiEndpointValidator.stripModelsPrefix(model);
        if (cleanKey.isBlank() || cleanModel.isBlank()) {
            return new ConnectionProbeResult(false, 0, 0, "gemini-live", "", cleanModel, "", false, "",
                    "MISSING_CONFIG", "Vui lòng nhập đầy đủ API Key và tên Model Gemini Live.");
        }
        String normalized;
        try {
            normalized = AiEndpointValidator.normalizeHttpsOrLocal(cleanUrl);
        } catch (AiProviderException ex) {
            return new ConnectionProbeResult(false, 0, 0, "gemini-live", "", cleanModel, "", false, "",
                    "INVALID_URL", "Endpoint không hợp lệ (chỉ chấp nhận https:// hoặc http://localhost).");
        }
        URI uri = URI.create(normalized + "/v1beta/models/" + cleanModel);
        String host = AiEndpointValidator.hostOf(uri);
        long startedNs = System.nanoTime();
        try {
            HttpRequest request = HttpRequest.newBuilder().uri(uri)
                    .timeout(Duration.ofSeconds(12))
                    .header("x-goog-api-key", cleanKey)
                    .header("Accept", "application/json")
                    .GET()
                    .build();
            HttpResponse<String> response = http.send(request, HttpResponse.BodyHandlers.ofString());
            long latencyMs = Math.max(1L, (System.nanoTime() - startedNs) / 1_000_000L);
            if (response.statusCode() >= 400) {
                String detail = AiErrorFormatter.extractProviderError(mapper, response.body());
                String code = mapGeminiErrorCode(response.statusCode(), detail);
                return new ConnectionProbeResult(false, response.statusCode(), latencyMs, "gemini-live", host,
                        cleanModel, "", false, "", code, detail.isBlank() ? ("HTTP " + response.statusCode()) : detail);
            }
            JsonNode json = mapper.readTree(response.body());
            String resolved = AiEndpointValidator.stripModelsPrefix(json.path("name").asText(cleanModel));
            if (!supportsBidi(json.path("supportedGenerationMethods"))) {
                return new ConnectionProbeResult(false, response.statusCode(), latencyMs, "gemini-live", host,
                        cleanModel, resolved, false, "", "NOT_REALTIME_MODEL",
                        "Model '" + resolved + "' không hỗ trợ nói Realtime (thiếu bidiGenerateContent). Hãy bấm 'Tải model' để chọn đúng model Gemini Live.");
            }
            String displayName = json.path("displayName").asText(resolved);
            return new ConnectionProbeResult(true, response.statusCode(), latencyMs, "gemini-live", host,
                    cleanModel, resolved, true, displayName + " (bidiGenerateContent)", "", "");
        } catch (HttpTimeoutException ex) {
            long latencyMs = Math.max(1L, (System.nanoTime() - startedNs) / 1_000_000L);
            return new ConnectionProbeResult(false, 0, latencyMs, "gemini-live", host, cleanModel, "", false, "",
                    "TIMEOUT", "Quá thời gian chờ phản hồi từ Gemini (12 giây).");
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            long latencyMs = Math.max(1L, (System.nanoTime() - startedNs) / 1_000_000L);
            return new ConnectionProbeResult(false, 0, latencyMs, "gemini-live", host, cleanModel, "", false, "",
                    "INTERRUPTED", "Yêu cầu kiểm tra bị gián đoạn.");
        } catch (Exception ex) {
            long latencyMs = Math.max(1L, (System.nanoTime() - startedNs) / 1_000_000L);
            String msg = ex.getMessage() == null ? "Không thể kết nối tới endpoint Gemini." : ex.getMessage();
            if (msg.length() > 200) msg = msg.substring(0, 200);
            return new ConnectionProbeResult(false, 0, latencyMs, "gemini-live", host, cleanModel, "", false, "",
                    "NETWORK_ERROR", msg);
        }
    }

    public ModelListResult fetchModels(String baseUrl, String apiKey) {
        String cleanUrl = (baseUrl == null || baseUrl.isBlank()) ? DEFAULT_BASE : baseUrl.strip();
        String cleanKey = apiKey == null ? "" : apiKey.strip();
        if (cleanKey.isBlank()) {
            return new ModelListResult(false, 0, 0, "", List.of(),
                    "MISSING_CONFIG", "Vui lòng nhập API Key Gemini (hoặc dùng key đang lưu) để tải danh sách model Realtime.");
        }
        String normalized;
        try {
            normalized = AiEndpointValidator.normalizeHttpsOrLocal(cleanUrl);
        } catch (AiProviderException ex) {
            return new ModelListResult(false, 0, 0, "", List.of(),
                    "INVALID_URL", "Endpoint không hợp lệ (chỉ chấp nhận https:// hoặc http://localhost).");
        }
        URI uri = URI.create(normalized + "/v1beta/models?pageSize=200");
        String host = AiEndpointValidator.hostOf(uri);
        long startedNs = System.nanoTime();
        try {
            HttpRequest request = HttpRequest.newBuilder().uri(uri)
                    .timeout(Duration.ofSeconds(12))
                    .header("x-goog-api-key", cleanKey)
                    .header("Accept", "application/json")
                    .GET()
                    .build();
            HttpResponse<String> response = http.send(request, HttpResponse.BodyHandlers.ofString());
            long latencyMs = Math.max(1L, (System.nanoTime() - startedNs) / 1_000_000L);
            if (response.statusCode() >= 400) {
                String detail = AiErrorFormatter.extractProviderError(mapper, response.body());
                String code = mapGeminiErrorCode(response.statusCode(), detail);
                return new ModelListResult(false, response.statusCode(), latencyMs, host, List.of(), code,
                        detail.isBlank() ? ("HTTP " + response.statusCode()) : detail);
            }
            JsonNode root = mapper.readTree(response.body());
            JsonNode models = root.path("models");
            LinkedHashSet<String> nativeAudio = new LinkedHashSet<>();
            LinkedHashSet<String> otherBidi = new LinkedHashSet<>();
            if (models.isArray()) {
                for (JsonNode item : models) {
                    if (!supportsBidi(item.path("supportedGenerationMethods"))) continue;
                    String id = AiEndpointValidator.stripModelsPrefix(item.path("name").asText(""));
                    if (id.isBlank() || id.length() > 120) continue;
                    if (id.contains("native-audio")) nativeAudio.add(id);
                    else otherBidi.add(id);
                }
            }
            ArrayList<String> combined = new ArrayList<>();
            nativeAudio.stream().sorted(String.CASE_INSENSITIVE_ORDER).forEach(combined::add);
            otherBidi.stream().sorted(String.CASE_INSENSITIVE_ORDER).forEach(combined::add);
            if (combined.isEmpty()) {
                return new ModelListResult(false, response.statusCode(), latencyMs, host, List.of(),
                        "NO_REALTIME_MODELS", "API key này hiện không có model nào hỗ trợ Gemini Live (bidiGenerateContent).");
            }
            return new ModelListResult(true, response.statusCode(), latencyMs, host, List.copyOf(combined), "", "");
        } catch (HttpTimeoutException ex) {
            long latencyMs = Math.max(1L, (System.nanoTime() - startedNs) / 1_000_000L);
            return new ModelListResult(false, 0, latencyMs, host, List.of(),
                    "TIMEOUT", "Quá thời gian chờ tải danh sách model Gemini (12 giây).");
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            long latencyMs = Math.max(1L, (System.nanoTime() - startedNs) / 1_000_000L);
            return new ModelListResult(false, 0, latencyMs, host, List.of(),
                    "INTERRUPTED", "Yêu cầu tải danh sách model bị gián đoạn.");
        } catch (Exception ex) {
            long latencyMs = Math.max(1L, (System.nanoTime() - startedNs) / 1_000_000L);
            String msg = ex.getMessage() == null ? "Không thể kết nối tới endpoint Gemini." : ex.getMessage();
            if (msg.length() > 200) msg = msg.substring(0, 200);
            return new ModelListResult(false, 0, latencyMs, host, List.of(), "NETWORK_ERROR", msg);
        }
    }

    private static boolean supportsBidi(JsonNode methods) {
        if (methods == null || !methods.isArray()) return false;
        for (JsonNode m : methods) {
            if ("bidiGenerateContent".equals(m.asText(""))) return true;
        }
        return false;
    }

    private static String mapGeminiErrorCode(int statusCode, String detail) {
        return switch (statusCode) {
            case 400 -> detail.toLowerCase(Locale.ROOT).contains("key") ? "AUTH_FAILED" : "BAD_REQUEST";
            case 401, 403 -> "AUTH_FAILED";
            case 404 -> "MODEL_NOT_FOUND";
            case 429 -> "RATE_LIMITED";
            default -> "HTTP_" + statusCode;
        };
    }
}
