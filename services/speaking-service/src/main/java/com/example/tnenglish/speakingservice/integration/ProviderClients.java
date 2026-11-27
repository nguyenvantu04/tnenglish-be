package com.example.tnenglish.speakingservice.integration;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import com.example.tnenglish.speakingservice.SpeakingProperties;
import com.example.tnenglish.speakingservice.operations.RuntimeSettingsService;
import com.fasterxml.jackson.core.type.TypeReference;
import org.springframework.beans.factory.annotation.Autowired;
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
import java.util.List;
import java.util.Map;

/** Gọi provider ngoài transaction. Không log body vì có thể chứa token hoặc transcript. */
@Component
public class ProviderClients {
    public static final String TTS_MODEL = "eleven_multilingual_v2";
    public static final String GEMINI_FLASH_EVAL_MODEL = "gemini-2.5-flash";
    private static final List<String> GEMINI_FLASH_CANDIDATES = List.of(
            "gemini-3-flash-preview", "gemini-flash-lite-latest", "gemini-3.5-flash-lite");
    private static final List<String> GEMINI_TTS_CANDIDATES = List.of(
            "gemini-3.8-flash-lite-tts", "gemini-3.1-flash-tts-preview", "gemini-2.5-flash-preview-tts");

    private final SpeakingProperties properties;
    private final ObjectMapper mapper;
    private final RuntimeSettingsService settings;
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();
    private final java.util.Set<String> jsonFormatUnsupported = java.util.concurrent.ConcurrentHashMap.newKeySet();

    public ProviderClients(SpeakingProperties properties, ObjectMapper mapper) {
        this(properties, mapper, null);
    }

    @Autowired
    public ProviderClients(SpeakingProperties properties, ObjectMapper mapper, RuntimeSettingsService settings) {
        this.properties = properties;
        this.mapper = mapper;
        this.settings = settings;
    }

    public record TextResult(String text, long inputTokens, long outputTokens, String provider, String model) {}

    public record ConnectionTestResult(
            boolean ok,
            int statusCode,
            long latencyMs,
            String provider,
            String host,
            String requestedModel,
            String resolvedModel,
            boolean jsonModeSupported,
            String preview,
            String errorCode,
            String errorMessage) {}

    public record ModelListResult(
            boolean ok,
            int statusCode,
            long latencyMs,
            String host,
            List<String> models,
            String errorCode,
            String errorMessage) {}

    private String activeTextBaseUrl() {
        return settings != null ? settings.textBaseUrl() : (properties.textBaseUrl() == null ? "" : properties.textBaseUrl().strip());
    }

    private String activeTextApiKey() {
        return settings != null ? settings.textApiKey() : (properties.textApiKey() == null ? "" : properties.textApiKey().strip());
    }

    private String activeTextModel() {
        return settings != null ? settings.textModel() : (properties.textModel() == null ? "" : properties.textModel().strip());
    }

    private boolean activeTextConfigured() {
        return settings != null ? settings.textConfigured() : properties.textConfigured();
    }

    private String activeRealtimeBaseUrl() {
        String raw = settings != null ? settings.realtimeBaseUrl() : properties.geminiEndpoint();
        return (raw == null || raw.isBlank()) ? "https://generativelanguage.googleapis.com" : raw.strip().replaceAll("/+$", "");
    }

    private String activeRealtimeApiKey() {
        String raw = settings != null ? settings.realtimeApiKey() : properties.geminiApiKey();
        return raw == null ? "" : raw.strip();
    }

    private String activeRealtimeModel() {
        String raw = settings != null ? settings.realtimeModel() : properties.geminiModel();
        return raw == null ? "" : raw.strip();
    }

    private boolean activeRealtimeConfigured() {
        return settings != null ? settings.realtimeCredentialsConfigured() : properties.geminiCredentialsConfigured();
    }

    public Grant grant(String instruction, Instant expireAt, String resumeHandle) {
        return grant(instruction, expireAt, resumeHandle, null);
    }

    public Grant grant(String instruction, Instant expireAt, String resumeHandle, String voiceName) {
        if (!activeRealtimeConfigured()) throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        String endpoint = normalizeBaseUrl(activeRealtimeBaseUrl());
        String apiKey = activeRealtimeApiKey();
        String modelName = stripModelsPrefix(activeRealtimeModel());
        String resolvedVoice = voiceName != null && !voiceName.isBlank() ? voiceName.strip()
                : (properties.voices().isEmpty() ? "Aoede" : properties.voices().getFirst());
        try {
            ObjectNode setup = mapper.createObjectNode();
            setup.put("model", "models/" + modelName);
            ObjectNode generation = setup.putObject("generationConfig");
            generation.putArray("responseModalities").add("AUDIO");
            generation.putObject("speechConfig").putObject("voiceConfig").putObject("prebuiltVoiceConfig")
                    .put("voiceName", resolvedVoice);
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
                    .uri(URI.create(endpoint + "/v1beta/auth_tokens"))
                    .timeout(Duration.ofSeconds(8))
                    .header("x-goog-api-key", apiKey)
                    .header("Content-Type", "application/json")
                    .POST(HttpRequest.BodyPublishers.ofString(mapper.writeValueAsString(body)))
                    .build();
            HttpResponse<String> response = http.send(request, HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() >= 400) throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
            JsonNode json = mapper.readTree(response.body());
            String token = json.path("name").asText("");
            if (token.isBlank()) throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
            Map<String, Object> setupMap = mapper.convertValue(setup, new TypeReference<>() {});
            String wsUrl = endpoint.startsWith("https://generativelanguage.googleapis.com")
                    ? properties.geminiWebsocket()
                    : endpoint.replaceFirst("^https://", "wss://").replaceFirst("^http://", "ws://")
                            + "/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContentConstrained";
            return new Grant(token, wsUrl, modelName, expireAt, setupMap);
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
                    + mime + "\r\n\r\n").getBytes(java.nio.charset.StandardCharsets.UTF_8);
            byte[] tail = ("\r\n--" + boundary + "--\r\n").getBytes(java.nio.charset.StandardCharsets.UTF_8);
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
        return chatWithUsage(instruction, transcript, 500, false, activeTextModel()).text();
    }

    public String evaluate(String instruction, String transcript) {
        return evaluate(instruction, transcript, activeTextModel());
    }

    public String evaluate(String instruction, String transcript, String pinnedModel) {
        return evaluateWithUsage(instruction, transcript, pinnedModel).text();
    }

    /**
     * Evaluates learner turns / generates AI teacher reports strictly via the configured OpenAI-compatible provider.
     * Gemini Live is reserved exclusively for realtime voice conversations.
     */
    public TextResult evaluateWithUsage(String instruction, String transcript, String pinnedModel) {
        return evaluateWithUsage(instruction, transcript, pinnedModel, 4000);
    }

    public TextResult evaluateWithUsage(String instruction, String transcript, String pinnedModel, int maxTokens) {
        if (!activeTextConfigured()) {
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        }
        String targetModel = activeTextModel();
        return chatWithUsage(instruction, transcript, 16000, true, targetModel, maxTokens);
    }

    /**
     * Sends a lightweight probe to verify an OpenAI-compatible endpoint, API key, and custom model.
     * Never echoes secrets or Authorization headers in the returned diagnostics.
     */
    public ConnectionTestResult testOpenAiCompatible(String baseUrl, String apiKey, String model) {
        String cleanUrl = baseUrl == null ? "" : baseUrl.strip();
        String cleanKey = apiKey == null ? "" : apiKey.strip();
        String cleanModel = model == null ? "" : model.strip();
        if (cleanUrl.isBlank() || cleanKey.isBlank() || cleanModel.isBlank()) {
            return new ConnectionTestResult(false, 0, 0, "", "", cleanModel, "", false, "",
                    "MISSING_CONFIG", "Vui lòng nhập đầy đủ Base URL, API Key và tên Model.");
        }
        URI uri;
        try {
            uri = resolveChatUri(cleanUrl);
        } catch (AppException ex) {
            return new ConnectionTestResult(false, 0, 0, "", "", cleanModel, "", false, "",
                    "INVALID_URL", "Base URL không hợp lệ (chỉ chấp nhận https:// hoặc http://localhost).");
        }
        String host = uri.getPort() > 0 ? uri.getHost() + ":" + uri.getPort() : uri.getHost();
        String provider = providerLabel(uri);
        long startedNs = System.nanoTime();
        try {
            boolean jsonModeSupported = true;
            HttpResponse<String> response = postChatRaw(uri, cleanKey,
                    "You are a connectivity probe. Reply ONLY with JSON: {\"ok\":true}",
                    "ping", true, cleanModel, 32, true, 15);
            if (response.statusCode() == 400 || response.statusCode() == 422) {
                jsonModeSupported = false;
                response = postChatRaw(uri, cleanKey,
                        "You are a connectivity probe. Reply ONLY with JSON: {\"ok\":true}",
                        "ping", true, cleanModel, 32, false, 15);
            }
            long latencyMs = Math.max(1L, (System.nanoTime() - startedNs) / 1_000_000L);
            if (response.statusCode() >= 400) {
                String detail = extractProviderError(response.body());
                String code = switch (response.statusCode()) {
                    case 401, 403 -> "AUTH_FAILED";
                    case 404 -> "NOT_FOUND";
                    case 429 -> "RATE_LIMITED";
                    default -> "HTTP_" + response.statusCode();
                };
                return new ConnectionTestResult(false, response.statusCode(), latencyMs, provider, host,
                        cleanModel, "", jsonModeSupported, "", code,
                        detail.isBlank() ? ("HTTP " + response.statusCode()) : detail);
            }
            JsonNode json = mapper.readTree(response.body());
            String resolvedModel = json.path("model").asText(cleanModel);
            String rawContent = extractMessageContent(json.path("choices").path(0).path("message").path("content"));
            String preview = rawContent.length() > 140 ? rawContent.substring(0, 140) + "…" : rawContent;
            if (rawContent.isBlank()) {
                return new ConnectionTestResult(false, response.statusCode(), latencyMs, provider, host,
                        cleanModel, resolvedModel, jsonModeSupported, "", "EMPTY_RESPONSE",
                        "Provider phản hồi HTTP 200 nhưng choices[0].message.content bị rỗng.");
            }
            return new ConnectionTestResult(true, response.statusCode(), latencyMs, provider, host,
                    cleanModel, resolvedModel, jsonModeSupported, preview, "", "");
        } catch (java.net.http.HttpTimeoutException ex) {
            long latencyMs = Math.max(1L, (System.nanoTime() - startedNs) / 1_000_000L);
            return new ConnectionTestResult(false, 0, latencyMs, provider, host, cleanModel, "", false, "",
                    "TIMEOUT", "Quá thời gian chờ phản hồi (15 giây).");
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            long latencyMs = Math.max(1L, (System.nanoTime() - startedNs) / 1_000_000L);
            return new ConnectionTestResult(false, 0, latencyMs, provider, host, cleanModel, "", false, "",
                    "INTERRUPTED", "Yêu cầu kiểm tra bị gián đoạn.");
        } catch (Exception ex) {
            long latencyMs = Math.max(1L, (System.nanoTime() - startedNs) / 1_000_000L);
            String msg = ex.getMessage() == null ? "Không thể kết nối tới máy chủ provider." : ex.getMessage();
            if (msg.length() > 200) msg = msg.substring(0, 200);
            return new ConnectionTestResult(false, 0, latencyMs, provider, host, cleanModel, "", false, "",
                    "NETWORK_ERROR", msg);
        }
    }

    /**
     * Fetches available model IDs from an OpenAI-compatible GET /models endpoint.
     * Never echoes secrets or Authorization headers in the returned response.
     */
    public ModelListResult fetchOpenAiModels(String baseUrl, String apiKey) {
        String cleanUrl = baseUrl == null ? "" : baseUrl.strip();
        String cleanKey = apiKey == null ? "" : apiKey.strip();
        if (cleanUrl.isBlank() || cleanKey.isBlank()) {
            return new ModelListResult(false, 0, 0, "", List.of(),
                    "MISSING_CONFIG", "Vui lòng nhập Base URL và API Key (hoặc lưu API Key trước) để tải danh sách model.");
        }
        URI uri;
        try {
            uri = resolveModelsUri(cleanUrl);
        } catch (AppException ex) {
            return new ModelListResult(false, 0, 0, "", List.of(),
                    "INVALID_URL", "Base URL không hợp lệ (chỉ chấp nhận https:// hoặc http://localhost).");
        }
        String host = uri.getPort() > 0 ? uri.getHost() + ":" + uri.getPort() : uri.getHost();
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
                String detail = extractProviderError(response.body());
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
            java.util.LinkedHashSet<String> seen = new java.util.LinkedHashSet<>();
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
        } catch (java.net.http.HttpTimeoutException ex) {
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

    /**
     * Verifies a Gemini Live Realtime endpoint + API key + model at zero token cost.
     * Strictly checks that the model exists AND declares bidiGenerateContent (realtime voice support).
     */
    public ConnectionTestResult testGeminiLive(String baseUrl, String apiKey, String model) {
        String cleanUrl = (baseUrl == null || baseUrl.isBlank()) ? "https://generativelanguage.googleapis.com" : baseUrl.strip();
        String cleanKey = apiKey == null ? "" : apiKey.strip();
        String cleanModel = stripModelsPrefix(model);
        if (cleanKey.isBlank() || cleanModel.isBlank()) {
            return new ConnectionTestResult(false, 0, 0, "gemini-live", "", cleanModel, "", false, "",
                    "MISSING_CONFIG", "Vui lòng nhập đầy đủ API Key và tên Model Gemini Live.");
        }
        String normalized;
        try {
            normalized = normalizeBaseUrl(cleanUrl);
        } catch (AppException ex) {
            return new ConnectionTestResult(false, 0, 0, "gemini-live", "", cleanModel, "", false, "",
                    "INVALID_URL", "Endpoint không hợp lệ (chỉ chấp nhận https:// hoặc http://localhost).");
        }
        URI uri = URI.create(normalized + "/v1beta/models/" + cleanModel);
        String host = uri.getPort() > 0 ? uri.getHost() + ":" + uri.getPort() : uri.getHost();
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
                String detail = extractProviderError(response.body());
                String code = switch (response.statusCode()) {
                    case 400 -> detail.toLowerCase(java.util.Locale.ROOT).contains("key") ? "AUTH_FAILED" : "BAD_REQUEST";
                    case 401, 403 -> "AUTH_FAILED";
                    case 404 -> "MODEL_NOT_FOUND";
                    case 429 -> "RATE_LIMITED";
                    default -> "HTTP_" + response.statusCode();
                };
                return new ConnectionTestResult(false, response.statusCode(), latencyMs, "gemini-live", host,
                        cleanModel, "", false, "", code, detail.isBlank() ? ("HTTP " + response.statusCode()) : detail);
            }
            JsonNode json = mapper.readTree(response.body());
            String resolved = stripModelsPrefix(json.path("name").asText(cleanModel));
            boolean supportsBidi = false;
            JsonNode methods = json.path("supportedGenerationMethods");
            if (methods.isArray()) {
                for (JsonNode m : methods) {
                    if ("bidiGenerateContent".equals(m.asText(""))) {
                        supportsBidi = true;
                        break;
                    }
                }
            }
            if (!supportsBidi) {
                return new ConnectionTestResult(false, response.statusCode(), latencyMs, "gemini-live", host,
                        cleanModel, resolved, false, "", "NOT_REALTIME_MODEL",
                        "Model '" + resolved + "' không hỗ trợ nói Realtime (thiếu bidiGenerateContent). Hãy bấm 'Tải model' để chọn đúng model Gemini Live.");
            }
            String displayName = json.path("displayName").asText(resolved);
            return new ConnectionTestResult(true, response.statusCode(), latencyMs, "gemini-live", host,
                    cleanModel, resolved, true, displayName + " (bidiGenerateContent)", "", "");
        } catch (java.net.http.HttpTimeoutException ex) {
            long latencyMs = Math.max(1L, (System.nanoTime() - startedNs) / 1_000_000L);
            return new ConnectionTestResult(false, 0, latencyMs, "gemini-live", host, cleanModel, "", false, "",
                    "TIMEOUT", "Quá thời gian chờ phản hồi từ Gemini (12 giây).");
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            long latencyMs = Math.max(1L, (System.nanoTime() - startedNs) / 1_000_000L);
            return new ConnectionTestResult(false, 0, latencyMs, "gemini-live", host, cleanModel, "", false, "",
                    "INTERRUPTED", "Yêu cầu kiểm tra bị gián đoạn.");
        } catch (Exception ex) {
            long latencyMs = Math.max(1L, (System.nanoTime() - startedNs) / 1_000_000L);
            String msg = ex.getMessage() == null ? "Không thể kết nối tới endpoint Gemini." : ex.getMessage();
            if (msg.length() > 200) msg = msg.substring(0, 200);
            return new ConnectionTestResult(false, 0, latencyMs, "gemini-live", host, cleanModel, "", false, "",
                    "NETWORK_ERROR", msg);
        }
    }

    /**
     * Lists Gemini models that strictly support bidiGenerateContent (Gemini Live realtime audio).
     * Prevents Admin from accidentally selecting text-only models.
     */
    public ModelListResult fetchGeminiLiveModels(String baseUrl, String apiKey) {
        String cleanUrl = (baseUrl == null || baseUrl.isBlank()) ? "https://generativelanguage.googleapis.com" : baseUrl.strip();
        String cleanKey = apiKey == null ? "" : apiKey.strip();
        if (cleanKey.isBlank()) {
            return new ModelListResult(false, 0, 0, "", List.of(),
                    "MISSING_CONFIG", "Vui lòng nhập API Key Gemini (hoặc dùng key đang lưu) để tải danh sách model Realtime.");
        }
        String normalized;
        try {
            normalized = normalizeBaseUrl(cleanUrl);
        } catch (AppException ex) {
            return new ModelListResult(false, 0, 0, "", List.of(),
                    "INVALID_URL", "Endpoint không hợp lệ (chỉ chấp nhận https:// hoặc http://localhost).");
        }
        URI uri = URI.create(normalized + "/v1beta/models?pageSize=200");
        String host = uri.getPort() > 0 ? uri.getHost() + ":" + uri.getPort() : uri.getHost();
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
                String detail = extractProviderError(response.body());
                String code = switch (response.statusCode()) {
                    case 400 -> detail.toLowerCase(java.util.Locale.ROOT).contains("key") ? "AUTH_FAILED" : "BAD_REQUEST";
                    case 401, 403 -> "AUTH_FAILED";
                    case 404 -> "NOT_FOUND";
                    case 429 -> "RATE_LIMITED";
                    default -> "HTTP_" + response.statusCode();
                };
                return new ModelListResult(false, response.statusCode(), latencyMs, host, List.of(), code,
                        detail.isBlank() ? ("HTTP " + response.statusCode()) : detail);
            }
            JsonNode root = mapper.readTree(response.body());
            JsonNode models = root.path("models");
            java.util.LinkedHashSet<String> nativeAudio = new java.util.LinkedHashSet<>();
            java.util.LinkedHashSet<String> otherBidi = new java.util.LinkedHashSet<>();
            if (models.isArray()) {
                for (JsonNode item : models) {
                    boolean supportsBidi = false;
                    JsonNode methods = item.path("supportedGenerationMethods");
                    if (methods.isArray()) {
                        for (JsonNode m : methods) {
                            if ("bidiGenerateContent".equals(m.asText(""))) {
                                supportsBidi = true;
                                break;
                            }
                        }
                    }
                    if (!supportsBidi) continue;
                    String id = stripModelsPrefix(item.path("name").asText(""));
                    if (id.isBlank() || id.length() > 120) continue;
                    if (id.contains("native-audio")) nativeAudio.add(id);
                    else otherBidi.add(id);
                }
            }
            java.util.ArrayList<String> combined = new java.util.ArrayList<>();
            nativeAudio.stream().sorted(String.CASE_INSENSITIVE_ORDER).forEach(combined::add);
            otherBidi.stream().sorted(String.CASE_INSENSITIVE_ORDER).forEach(combined::add);
            if (combined.isEmpty()) {
                return new ModelListResult(false, response.statusCode(), latencyMs, host, List.of(),
                        "NO_REALTIME_MODELS", "API key này hiện không có model nào hỗ trợ Gemini Live (bidiGenerateContent).");
            }
            return new ModelListResult(true, response.statusCode(), latencyMs, host, List.copyOf(combined), "", "");
        } catch (java.net.http.HttpTimeoutException ex) {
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

    private static String stripModelsPrefix(String model) {
        if (model == null) return "";
        String trimmed = model.strip();
        return trimmed.startsWith("models/") ? trimmed.substring("models/".length()) : trimmed;
    }

    private String extractProviderError(String body) {
        if (body == null || body.isBlank()) return "";
        try {
            JsonNode node = mapper.readTree(body);
            String msg = node.path("error").path("message").asText("");
            if (msg.isBlank()) msg = node.path("message").asText("");
            if (msg.isBlank()) msg = node.path("detail").asText("");
            msg = msg.replaceAll("[\r\n]+", " ").strip();
            return msg.length() > 220 ? msg.substring(0, 220) + "…" : msg;
        } catch (Exception ignored) {
            String trimmed = body.replaceAll("[\r\n]+", " ").strip();
            return trimmed.length() > 160 ? trimmed.substring(0, 160) + "…" : trimmed;
        }
    }

    /** Structured JSON evaluation via Gemini Flash REST with fast candidate failover on 404/429/503/timeout. */
    public TextResult geminiJsonEvaluate(String instruction, String transcript, String model) {
        if (!properties.geminiFlashReady() || !GEMINI_FLASH_EVAL_MODEL.equals(model)) {
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        }
        if (instruction == null || transcript == null || instruction.length() > 50_000 || transcript.length() > 100_000) {
            throw new AppException(SpeakingErrorCode.PAYLOAD_TOO_LARGE);
        }
        final String payload;
        try {
            ObjectNode body = mapper.createObjectNode();
            body.putObject("systemInstruction").putArray("parts").addObject().put("text", instruction);
            body.putArray("contents").addObject().put("role", "user")
                    .putArray("parts").addObject().put("text", transcript);
            ObjectNode config = body.putObject("generationConfig");
            config.put("temperature", 0.15);
            config.put("maxOutputTokens", 4096);
            config.put("responseMimeType", "application/json");
            payload = mapper.writeValueAsString(body);
        } catch (Exception ex) {
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        }
        for (String candidate : GEMINI_FLASH_CANDIDATES) {
            try {
                HttpRequest request = HttpRequest.newBuilder()
                        .uri(URI.create(properties.geminiEndpoint() + "/v1beta/models/" + candidate + ":generateContent"))
                        .timeout(Duration.ofSeconds(12))
                        .header("x-goog-api-key", properties.geminiApiKey())
                        .header("Content-Type", "application/json")
                        .POST(HttpRequest.BodyPublishers.ofString(payload))
                        .build();
                JsonNode json = send(request);
                String text = extractCandidateText(json.path("candidates").path(0).path("content").path("parts"));
                if (text.isBlank() || text.length() > 16000) continue;
                long input = json.path("usageMetadata").path("promptTokenCount").asLong(0);
                long output = json.path("usageMetadata").path("candidatesTokenCount").asLong(0);
                return new TextResult(text, input, output, "gemini", candidate);
            } catch (InterruptedException ex) {
                Thread.currentThread().interrupt();
                throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
            } catch (Exception ignored) {
                // Try next fast Flash candidate when a model is deprecated (404) or under spike load (429/503/timeout).
            }
        }
        throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
    }

    private static String extractCandidateText(JsonNode parts) {
        if (parts == null || !parts.isArray()) return "";
        String chosen = "";
        for (JsonNode part : parts) {
            if (part.path("thought").asBoolean(false)) continue;
            String candidate = part.path("text").asText("").strip();
            if (!candidate.isBlank()) chosen = candidate;
        }
        return chosen;
    }

    private TextResult chatWithUsage(String instruction, String transcript, int maxCharacters, boolean jsonOutput, String model) {
        return chatWithUsage(instruction, transcript, maxCharacters, jsonOutput, model, jsonOutput ? 4000 : 300);
    }

    private TextResult chatWithUsage(String instruction, String transcript, int maxCharacters, boolean jsonOutput, String model, int maxTokens) {
        if (!activeTextConfigured()) throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        if (instruction == null || transcript == null || instruction.length() > 50_000 || transcript.length() > 100_000) {
            throw new AppException(SpeakingErrorCode.PAYLOAD_TOO_LARGE);
        }
        URI uri = resolveChatUri(activeTextBaseUrl());
        String apiKey = activeTextApiKey();
        String cacheKey = uri.toString() + "|" + model;
        boolean tryResponseFormat = jsonOutput && !jsonFormatUnsupported.contains(cacheKey);
        try {
            JsonNode json = sendChatCompletion(uri, apiKey, instruction, transcript, jsonOutput, model, maxTokens, tryResponseFormat, cacheKey);
            String rawContent = extractMessageContent(json.path("choices").path(0).path("message").path("content"));
            String text = jsonOutput ? unwrapJsonObject(rawContent) : rawContent;
            if (text.isBlank() || text.length() > maxCharacters) throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
            long input = json.path("usage").path("prompt_tokens").asLong(0);
            long output = json.path("usage").path("completion_tokens").asLong(0);
            String providerName = providerLabel(uri);
            return new TextResult(text, input, output, providerName, model);
        } catch (AppException ex) {
            throw ex;
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        } catch (Exception ex) {
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        }
    }

    private JsonNode sendChatCompletion(URI uri, String apiKey, String instruction, String transcript, boolean jsonOutput,
                                        String model, int maxTokens, boolean useResponseFormat, String cacheKey) throws Exception {
        HttpResponse<String> response = postChatRaw(uri, apiKey, instruction, transcript, jsonOutput,
                model, maxTokens, useResponseFormat, 30);
        if (useResponseFormat && (response.statusCode() == 400 || response.statusCode() == 422)) {
            if (jsonFormatUnsupported.size() < 128) jsonFormatUnsupported.add(cacheKey);
            return sendChatCompletion(uri, apiKey, instruction, transcript, jsonOutput, model, maxTokens, false, cacheKey);
        }
        if (response.statusCode() >= 400) throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        return mapper.readTree(response.body());
    }

    private HttpResponse<String> postChatRaw(URI uri, String apiKey, String instruction, String transcript,
                                             boolean jsonOutput, String model, int maxTokens,
                                             boolean useResponseFormat, int timeoutSeconds) throws Exception {
        ObjectNode body = mapper.createObjectNode();
        body.put("model", model);
        body.put("temperature", jsonOutput ? 0.2 : 0.4);
        body.put("max_tokens", maxTokens);
        if (useResponseFormat) body.putObject("response_format").put("type", "json_object");
        var messages = body.putArray("messages");
        messages.addObject().put("role", "system").put("content", instruction);
        messages.addObject().put("role", "user").put("content", transcript);
        HttpRequest request = HttpRequest.newBuilder().uri(uri)
                .timeout(Duration.ofSeconds(timeoutSeconds))
                .header("Authorization", "Bearer " + apiKey)
                .header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(mapper.writeValueAsString(body)))
                .build();
        return http.send(request, HttpResponse.BodyHandlers.ofString());
    }

    private static String extractMessageContent(JsonNode content) {
        if (content == null || content.isMissingNode() || content.isNull()) return "";
        if (content.isTextual()) return content.asText("").strip();
        if (content.isArray()) {
            StringBuilder out = new StringBuilder();
            for (JsonNode part : content) {
                String chunk = part.path("text").asText("");
                if (!chunk.isBlank()) out.append(chunk);
            }
            return out.toString().strip();
        }
        return "";
    }

    private static String unwrapJsonObject(String raw) {
        if (raw == null) return "";
        String trimmed = raw.strip();
        if (trimmed.startsWith("```")) {
            int firstNewline = trimmed.indexOf('\n');
            int lastFence = trimmed.lastIndexOf("```");
            if (firstNewline > 0 && lastFence > firstNewline) {
                trimmed = trimmed.substring(firstNewline + 1, lastFence).strip();
            }
        }
        int start = trimmed.indexOf('{');
        int end = trimmed.lastIndexOf('}');
        if (start >= 0 && end > start) {
            return trimmed.substring(start, end + 1).strip();
        }
        return trimmed;
    }

    private static String providerLabel(URI uri) {
        String host = uri.getHost() == null ? "openai-compatible" : uri.getHost().toLowerCase(java.util.Locale.ROOT);
        if (host.contains("openrouter")) return "openrouter";
        if (host.contains("openai.com")) return "openai";
        if (host.contains("groq")) return "groq";
        if (host.contains("deepseek")) return "deepseek";
        if (host.contains("anthropic")) return "anthropic";
        if (host.contains("localhost") || host.equals("127.0.0.1")) return "openai-local";
        return host.length() > 32 ? host.substring(0, 32) : host;
    }

    /** Synthesizes a short English voice sample using real Gemini native TTS voices, returned as WAV bytes. */
    public byte[] voicePreview(String voiceName) {
        if (!activeRealtimeConfigured()) throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        String safeVoice = voiceName == null ? "" : voiceName.strip();
        if (!properties.voices().contains(safeVoice)) throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        String sampleText = switch (safeVoice) {
            case "Charon" -> "Hello! I'm Charon. Take your time and speak clearly — we will practise at your own pace.";
            case "Fenrir" -> "Hey there! I'm Fenrir, ready to practise real-life English conversations with you today!";
            case "Kore" -> "Hello! I'm Kore, your speaking partner. Let's practise natural English expressions together.";
            case "Puck" -> "Hi! I'm Puck! Let's have a fun, relaxed English chat whenever you're ready.";
            default -> "Hi there! I'm Aoede, your English speaking partner. Let's practise speaking naturally together!";
        };
        final String payload;
        try {
            ObjectNode body = mapper.createObjectNode();
            body.putArray("contents").addObject().putArray("parts").addObject().put("text", sampleText);
            ObjectNode config = body.putObject("generationConfig");
            config.putArray("responseModalities").add("AUDIO");
            config.putObject("speechConfig").putObject("voiceConfig").putObject("prebuiltVoiceConfig")
                    .put("voiceName", safeVoice);
            payload = mapper.writeValueAsString(body);
        } catch (Exception ex) {
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        }
        for (String model : GEMINI_TTS_CANDIDATES) {
            try {
                HttpRequest request = HttpRequest.newBuilder()
                        .uri(URI.create(activeRealtimeBaseUrl() + "/v1beta/models/" + model + ":generateContent"))
                        .timeout(Duration.ofSeconds(12))
                        .header("x-goog-api-key", activeRealtimeApiKey())
                        .header("Content-Type", "application/json")
                        .POST(HttpRequest.BodyPublishers.ofString(payload))
                        .build();
                JsonNode json = send(request);
                JsonNode inline = json.path("candidates").path(0).path("content").path("parts").path(0).path("inlineData");
                String b64 = inline.path("data").asText("");
                String mime = inline.path("mimeType").asText("").toLowerCase(java.util.Locale.ROOT);
                if (b64.isBlank()) continue;
                byte[] raw = java.util.Base64.getDecoder().decode(b64);
                if (raw.length == 0 || raw.length > 4_000_000) continue;
                if (mime.contains("wav") || (raw.length >= 4 && raw[0] == 'R' && raw[1] == 'I' && raw[2] == 'F' && raw[3] == 'F')) {
                    return raw;
                }
                return pcm16ToWav(raw, 24000, 1);
            } catch (InterruptedException ex) {
                Thread.currentThread().interrupt();
                throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
            } catch (Exception ignored) {
                // Try next TTS candidate.
            }
        }
        throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
    }

    private static byte[] pcm16ToWav(byte[] pcm, int sampleRate, int channels) {
        int byteRate = sampleRate * channels * 2;
        int blockAlign = channels * 2;
        int totalDataLen = pcm.length + 36;
        java.nio.ByteBuffer buf = java.nio.ByteBuffer.allocate(44 + pcm.length).order(java.nio.ByteOrder.LITTLE_ENDIAN);
        buf.put(new byte[]{'R', 'I', 'F', 'F'});
        buf.putInt(totalDataLen);
        buf.put(new byte[]{'W', 'A', 'V', 'E', 'f', 'm', 't', ' '});
        buf.putInt(16);
        buf.putShort((short) 1);
        buf.putShort((short) channels);
        buf.putInt(sampleRate);
        buf.putInt(byteRate);
        buf.putShort((short) blockAlign);
        buf.putShort((short) 16);
        buf.put(new byte[]{'d', 'a', 't', 'a'});
        buf.putInt(pcm.length);
        buf.put(pcm);
        return buf.array();
    }

    public byte[] speak(String text) {
        if (!properties.ttsConfigured() || text.length() > 500) throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        try {
            ObjectNode body = mapper.createObjectNode();
            body.put("text", text);
            body.put("model_id", TTS_MODEL);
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

    /** Accepts any OpenAI-compatible HTTPS endpoint or localhost/127.0.0.1 local proxy. */
    private static URI resolveChatUri(String rawBaseUrl) {
        String normalized = normalizeBaseUrl(rawBaseUrl);
        if (normalized.endsWith("/chat/completions")) {
            return URI.create(normalized);
        }
        return URI.create(normalized + "/chat/completions");
    }

    private static URI resolveModelsUri(String rawBaseUrl) {
        String normalized = normalizeBaseUrl(rawBaseUrl);
        if (normalized.endsWith("/chat/completions")) {
            normalized = normalized.substring(0, normalized.length() - "/chat/completions".length());
        }
        if (normalized.endsWith("/models")) {
            return URI.create(normalized);
        }
        return URI.create(normalized + "/models");
    }

    private static String normalizeBaseUrl(String rawBaseUrl) {
        URI uri;
        try { uri = URI.create(rawBaseUrl.strip()); }
        catch (IllegalArgumentException ex) { throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE); }
        String scheme = uri.getScheme() == null ? "" : uri.getScheme().toLowerCase(java.util.Locale.ROOT);
        String host = uri.getHost() == null ? "" : uri.getHost().toLowerCase(java.util.Locale.ROOT);
        boolean localHttp = "http".equals(scheme) && ("localhost".equals(host) || "127.0.0.1".equals(host));
        if ((!"https".equals(scheme) && !localHttp) || host.isBlank() || uri.getUserInfo() != null || uri.getQuery() != null) {
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        }
        String portPart = uri.getPort() > 0 ? ":" + uri.getPort() : "";
        String path = uri.getPath() == null ? "" : uri.getPath().replaceAll("/+$", "");
        return scheme + "://" + host + portPart + path;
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
