package com.example.tnenglish.aicore.probe;

import com.example.tnenglish.aicore.core.AiEndpointValidator;
import com.example.tnenglish.aicore.core.AiErrorFormatter;
import com.example.tnenglish.aicore.core.AiProviderException;
import com.example.tnenglish.aicore.llm.OpenAiCompatibleLlmAdapter;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.net.http.HttpTimeoutException;
import java.time.Duration;
import java.util.LinkedHashSet;
import java.util.List;

/** Bộ kiểm thử kết nối và tải danh sách model cho provider LLM chuẩn OpenAI-compatible. */
public class OpenAiCompatibleLlmProber {

    private final ObjectMapper mapper;
    private final HttpClient http;

    public OpenAiCompatibleLlmProber(ObjectMapper mapper) {
        this(mapper, HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build());
    }

    public OpenAiCompatibleLlmProber(ObjectMapper mapper, HttpClient http) {
        this.mapper = mapper;
        this.http = http;
    }

    public ConnectionProbeResult testConnection(String baseUrl, String apiKey, String model) {
        String cleanUrl = baseUrl == null ? "" : baseUrl.strip();
        String cleanKey = apiKey == null ? "" : apiKey.strip();
        String cleanModel = model == null ? "" : model.strip();
        if (cleanUrl.isBlank() || cleanKey.isBlank() || cleanModel.isBlank()) {
            return new ConnectionProbeResult(false, 0, 0, "", "", cleanModel, "", false, "",
                    "MISSING_CONFIG", "Vui lòng nhập đầy đủ Base URL, API Key và tên Model.");
        }
        URI uri;
        try {
            uri = AiEndpointValidator.resolveChatUri(cleanUrl);
        } catch (AiProviderException ex) {
            return new ConnectionProbeResult(false, 0, 0, "", "", cleanModel, "", false, "",
                    "INVALID_URL", "Base URL không hợp lệ (chỉ chấp nhận https:// hoặc http://localhost).");
        }
        String host = AiEndpointValidator.hostOf(uri);
        String provider = AiEndpointValidator.providerLabel(uri);
        long startedNs = System.nanoTime();
        try {
            boolean jsonModeSupported = true;
            HttpResponse<String> response = OpenAiCompatibleLlmAdapter.postChatRaw(http, mapper, uri, cleanKey,
                    "You are a connectivity probe. Reply ONLY with JSON: {\"ok\":true}",
                    "ping", 0.2, cleanModel, 32, true, 15);
            if (response.statusCode() == 400 || response.statusCode() == 422) {
                jsonModeSupported = false;
                response = OpenAiCompatibleLlmAdapter.postChatRaw(http, mapper, uri, cleanKey,
                        "You are a connectivity probe. Reply ONLY with JSON: {\"ok\":true}",
                        "ping", 0.2, cleanModel, 32, false, 15);
            }
            long latencyMs = Math.max(1L, (System.nanoTime() - startedNs) / 1_000_000L);
            if (response.statusCode() >= 400) {
                String detail = AiErrorFormatter.extractProviderError(mapper, response.body());
                String code = switch (response.statusCode()) {
                    case 401, 403 -> "AUTH_FAILED";
                    case 404 -> "NOT_FOUND";
                    case 429 -> "RATE_LIMITED";
                    default -> "HTTP_" + response.statusCode();
                };
                return new ConnectionProbeResult(false, response.statusCode(), latencyMs, provider, host,
                        cleanModel, "", jsonModeSupported, "", code,
                        detail.isBlank() ? ("HTTP " + response.statusCode()) : detail);
            }
            JsonNode json = mapper.readTree(response.body());
            String resolvedModel = json.path("model").asText(cleanModel);
            String rawContent = OpenAiCompatibleLlmAdapter.extractMessageContent(
                    json.path("choices").path(0).path("message").path("content"));
            String preview = rawContent.length() > 140 ? rawContent.substring(0, 140) + "…" : rawContent;
            if (rawContent.isBlank()) {
                return new ConnectionProbeResult(false, response.statusCode(), latencyMs, provider, host,
                        cleanModel, resolvedModel, jsonModeSupported, "", "EMPTY_RESPONSE",
                        "Provider phản hồi HTTP 200 nhưng choices[0].message.content bị rỗng.");
            }
            return new ConnectionProbeResult(true, response.statusCode(), latencyMs, provider, host,
                    cleanModel, resolvedModel, jsonModeSupported, preview, "", "");
        } catch (HttpTimeoutException ex) {
            long latencyMs = Math.max(1L, (System.nanoTime() - startedNs) / 1_000_000L);
            return new ConnectionProbeResult(false, 0, latencyMs, provider, host, cleanModel, "", false, "",
                    "TIMEOUT", "Quá thời gian chờ phản hồi (15 giây).");
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            long latencyMs = Math.max(1L, (System.nanoTime() - startedNs) / 1_000_000L);
            return new ConnectionProbeResult(false, 0, latencyMs, provider, host, cleanModel, "", false, "",
                    "INTERRUPTED", "Yêu cầu kiểm tra bị gián đoạn.");
        } catch (Exception ex) {
            long latencyMs = Math.max(1L, (System.nanoTime() - startedNs) / 1_000_000L);
            String msg = ex.getMessage() == null ? "Không thể kết nối tới máy chủ provider." : ex.getMessage();
            if (msg.length() > 200) msg = msg.substring(0, 200);
            return new ConnectionProbeResult(false, 0, latencyMs, provider, host, cleanModel, "", false, "",
                    "NETWORK_ERROR", msg);
        }
    }

    public ModelListResult fetchModels(String baseUrl, String apiKey) {
        String cleanUrl = baseUrl == null ? "" : baseUrl.strip();
        String cleanKey = apiKey == null ? "" : apiKey.strip();
        if (cleanUrl.isBlank() || cleanKey.isBlank()) {
            return new ModelListResult(false, 0, 0, "", List.of(),
                    "MISSING_CONFIG", "Vui lòng nhập Base URL và API Key (hoặc lưu API Key trước) để tải danh sách model.");
        }
        URI uri;
        try {
            uri = AiEndpointValidator.resolveModelsUri(cleanUrl);
        } catch (AiProviderException ex) {
            return new ModelListResult(false, 0, 0, "", List.of(),
                    "INVALID_URL", "Base URL không hợp lệ (chỉ chấp nhận https:// hoặc http://localhost).");
        }
        String host = AiEndpointValidator.hostOf(uri);
        long startedNs = System.nanoTime();
        try {
            HttpRequest request = HttpRequest.newBuilder().uri(uri)
                    .timeout(Duration.ofSeconds(12))
                    .header("Authorization", "Bearer " + cleanKey)
                    .header("Accept", "application/json")
                    .GET()
                    .build();
            HttpResponse<String> response = http.send(request, HttpResponse.BodyHandlers.ofString());
            long latencyMs = Math.max(1L, (System.nanoTime() - startedNs) / 1_000_000L);
            if (response.statusCode() >= 400) {
                String detail = AiErrorFormatter.extractProviderError(mapper, response.body());
                String code = switch (response.statusCode()) {
                    case 401, 403 -> "AUTH_FAILED";
                    case 404 -> "NOT_FOUND";
                    case 429 -> "RATE_LIMITED";
                    default -> "HTTP_" + response.statusCode();
                };
                return new ModelListResult(false, response.statusCode(), latencyMs, host, List.of(), code,
                        detail.isBlank() ? ("HTTP " + response.statusCode()) : detail);
            }
            JsonNode root = mapper.readTree(response.body());
            JsonNode items = root.path("data");
            if (!items.isArray()) items = root.path("models");
            if (!items.isArray() && root.isArray()) items = root;
            LinkedHashSet<String> seen = new LinkedHashSet<>();
            if (items != null && items.isArray()) {
                for (JsonNode item : items) {
                    String id = item.isTextual() ? item.asText("") : item.path("id").asText("");
                    if (id.isBlank()) id = item.path("name").asText("");
                    id = id.strip();
                    if (!id.isBlank() && id.length() <= 120) {
                        seen.add(id);
                        if (seen.size() >= 500) break;
                    }
                }
            }
            List<String> sorted = seen.stream().sorted(String.CASE_INSENSITIVE_ORDER).toList();
            if (sorted.isEmpty()) {
                return new ModelListResult(false, response.statusCode(), latencyMs, host, List.of(),
                        "EMPTY_MODELS", "Endpoint /models phản hồi thành công nhưng không có model nào.");
            }
            return new ModelListResult(true, response.statusCode(), latencyMs, host, sorted, "", "");
        } catch (HttpTimeoutException ex) {
            long latencyMs = Math.max(1L, (System.nanoTime() - startedNs) / 1_000_000L);
            return new ModelListResult(false, 0, latencyMs, host, List.of(),
                    "TIMEOUT", "Quá thời gian chờ tải danh sách model (12 giây).");
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            long latencyMs = Math.max(1L, (System.nanoTime() - startedNs) / 1_000_000L);
            return new ModelListResult(false, 0, latencyMs, host, List.of(),
                    "INTERRUPTED", "Yêu cầu tải danh sách model bị gián đoạn.");
        } catch (Exception ex) {
            long latencyMs = Math.max(1L, (System.nanoTime() - startedNs) / 1_000_000L);
            String msg = ex.getMessage() == null ? "Không thể kết nối tới máy chủ provider." : ex.getMessage();
            if (msg.length() > 200) msg = msg.substring(0, 200);
            return new ModelListResult(false, 0, latencyMs, host, List.of(), "NETWORK_ERROR", msg);
        }
    }
}
