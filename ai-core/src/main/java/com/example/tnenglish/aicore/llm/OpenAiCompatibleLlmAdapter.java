package com.example.tnenglish.aicore.llm;

import com.example.tnenglish.aicore.core.AiEndpointValidator;
import com.example.tnenglish.aicore.core.AiErrorCode;
import com.example.tnenglish.aicore.core.AiProviderException;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Adapter gọi bất kỳ endpoint chat/completions chuẩn OpenAI-compatible (OpenAI, OpenRouter, Groq,
 * DeepSeek, local proxy...). Tự ghi nhớ các endpoint/model không hỗ trợ {@code response_format: json_object}.
 */
public class OpenAiCompatibleLlmAdapter implements LlmPort {

    private final ObjectMapper mapper;
    private final HttpClient http;
    private final Set<String> jsonFormatUnsupported = ConcurrentHashMap.newKeySet();

    public OpenAiCompatibleLlmAdapter(ObjectMapper mapper) {
        this(mapper, HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build());
    }

    public OpenAiCompatibleLlmAdapter(ObjectMapper mapper, HttpClient http) {
        this.mapper = mapper;
        this.http = http;
    }

    @Override
    public LlmResponse complete(LlmConfig config, LlmRequest request) {
        if (config == null || !config.isConfigured()) {
            throw new AiProviderException(AiErrorCode.MISSING_CONFIG, "LLM provider chưa được cấu hình.");
        }
        if (request == null || request.systemInstruction() == null || request.userContent() == null
                || request.systemInstruction().length() > 50_000
                || request.userContent().length() > 100_000) {
            throw new AiProviderException(AiErrorCode.PAYLOAD_TOO_LARGE, "Nội dung gửi LLM vượt giới hạn cho phép.");
        }
        URI uri = AiEndpointValidator.resolveChatUri(config.baseUrl());
        String apiKey = config.apiKey().strip();
        String model = config.model().strip();
        String cacheKey = uri + "|" + model;
        boolean tryResponseFormat = request.jsonOutput() && !jsonFormatUnsupported.contains(cacheKey);
        try {
            JsonNode json = sendChatCompletion(uri, apiKey, model, request, tryResponseFormat, cacheKey);
            String rawContent = extractMessageContent(json.path("choices").path(0).path("message").path("content"));
            String text = request.jsonOutput() ? unwrapJsonObject(rawContent) : rawContent;
            if (text.isBlank() || text.length() > request.maxResponseChars()) {
                throw new AiProviderException(AiErrorCode.INVALID_RESPONSE, "Phản hồi LLM rỗng hoặc quá dài.");
            }
            long input = json.path("usage").path("prompt_tokens").asLong(0);
            long output = json.path("usage").path("completion_tokens").asLong(0);
            return new LlmResponse(text, input, output, AiEndpointValidator.providerLabel(uri), model);
        } catch (AiProviderException ex) {
            throw ex;
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw new AiProviderException(AiErrorCode.INTERRUPTED, "Yêu cầu gọi LLM bị gián đoạn.", ex);
        } catch (Exception ex) {
            throw new AiProviderException(AiErrorCode.PROVIDER_UNAVAILABLE, "Gọi LLM thất bại.", ex);
        }
    }

    private JsonNode sendChatCompletion(URI uri, String apiKey, String model, LlmRequest request,
                                        boolean useResponseFormat, String cacheKey) throws Exception {
        HttpResponse<String> response = postChatRaw(http, mapper, uri, apiKey,
                request.systemInstruction(), request.userContent(),
                request.temperature(), model, request.maxTokens(), useResponseFormat, request.timeoutSeconds());
        if (useResponseFormat && (response.statusCode() == 400 || response.statusCode() == 422)) {
            if (jsonFormatUnsupported.size() < 128) {
                jsonFormatUnsupported.add(cacheKey);
            }
            return sendChatCompletion(uri, apiKey, model, request, false, cacheKey);
        }
        if (response.statusCode() >= 400) {
            throw new AiProviderException(AiErrorCode.PROVIDER_UNAVAILABLE, response.statusCode(),
                    "LLM HTTP " + response.statusCode());
        }
        return mapper.readTree(response.body());
    }

    public static HttpResponse<String> postChatRaw(HttpClient http, ObjectMapper mapper, URI uri, String apiKey,
                                                   String instruction, String userContent, double temperature,
                                                   String model, int maxTokens, boolean useResponseFormat,
                                                   int timeoutSeconds) throws Exception {
        ObjectNode body = mapper.createObjectNode();
        body.put("model", model);
        body.put("temperature", temperature);
        body.put("max_tokens", maxTokens);
        if (useResponseFormat) {
            body.putObject("response_format").put("type", "json_object");
        }
        var messages = body.putArray("messages");
        messages.addObject().put("role", "system").put("content", instruction);
        messages.addObject().put("role", "user").put("content", userContent);
        HttpRequest request = HttpRequest.newBuilder().uri(uri)
                .timeout(Duration.ofSeconds(timeoutSeconds))
                .header("Authorization", "Bearer " + apiKey)
                .header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(mapper.writeValueAsString(body)))
                .build();
        return http.send(request, HttpResponse.BodyHandlers.ofString());
    }

    public static String extractMessageContent(JsonNode content) {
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

    public static String unwrapJsonObject(String raw) {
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
}
