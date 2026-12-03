package com.example.tnenglish.ai;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.io.ByteArrayOutputStream;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.*;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.*;
import java.util.concurrent.*;
import java.util.concurrent.Flow;

/** Metadata only, using the explicit draft endpoint/key. Never generates audio or verifies a connection. */
final class TtsModelCatalog {
    private static final int MAX_BYTES = 2 * 1024 * 1024;
    private final ObjectMapper mapper;
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5))
            .followRedirects(HttpClient.Redirect.NEVER).build();

    TtsModelCatalog(ObjectMapper mapper) { this.mapper = mapper; }

    AiConnectionVerificationService.Models fetch(AiConnectionVerificationService.Candidate candidate) {
        long start = System.nanoTime();
        try {
            Set<String> ids = new TreeSet<>(String.CASE_INSENSITIVE_ORDER);
            boolean gemini = "TTS_GEMINI".equals(candidate.capability());
            if (!gemini && !"TTS_ELEVENLABS".equals(candidate.capability()))
                return result(start, List.of(), "MODEL_LIST_UNAVAILABLE");
            String pageToken = "";
            Set<String> visited = new HashSet<>();
            for (int page = 0; page < 5; page++) {
                String url = candidate.baseUrl() + (gemini ? "/v1beta/models?pageSize=200" : "/models");
                if (!pageToken.isEmpty()) url += "&pageToken=" + URLEncoder.encode(pageToken, StandardCharsets.UTF_8);
                long remaining = 12_000 - elapsed(start);
                if (remaining <= 0) return result(start, List.of(), "TIMEOUT");
                HttpRequest request = HttpRequest.newBuilder(URI.create(url)).timeout(Duration.ofMillis(remaining))
                        .header(gemini ? "x-goog-api-key" : "xi-api-key", candidate.apiKey())
                        .header("Accept", "application/json").GET().build();
                HttpResponse<byte[]> response = http.send(request, ignored -> new LimitedBody());
                if (response.statusCode() < 200 || response.statusCode() >= 300)
                    return result(start, List.of(), status(response.statusCode()));
                JsonNode root = mapper.readTree(response.body());
                JsonNode items = gemini && root != null ? root.path("models") : root;
                if (items == null || !items.isArray()) return result(start, List.of(), "PROVIDER_ERROR");
                for (JsonNode item : items) {
                    String id;
                    if (gemini) {
                        id = item.path("name").asText("").replaceFirst("^models/", "");
                        // generateContent alone also includes text/image models. TTS is a discovery hint,
                        // not proof of audio capability; the separate audio probe remains mandatory.
                        if (!id.toLowerCase(Locale.ROOT).matches(".*(?:^|[-_.])tts(?:$|[-_.]).*")
                                || !supportsGenerateContent(item.path("supportedGenerationMethods"))) continue;
                    } else {
                        if (!item.path("can_do_text_to_speech").asBoolean(false)) continue;
                        id = item.path("model_id").asText("");
                    }
                    if (validId(id, candidate.apiKey())) ids.add(id);
                    if (ids.size() >= 500) break;
                }
                if (!gemini || ids.size() >= 500) break;
                pageToken = root.path("nextPageToken").asText("");
                if (pageToken.isEmpty()) break;
                if (pageToken.length() > 2048 || !visited.add(pageToken))
                    return result(start, List.of(), "PROVIDER_ERROR");
                if (page == 4) return result(start, List.of(), "PROVIDER_ERROR");
            }
            return result(start, List.copyOf(ids), ids.isEmpty() ? "EMPTY_MODELS" : "");
        } catch (HttpTimeoutException ex) {
            return result(start, List.of(), "TIMEOUT");
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            return result(start, List.of(), "INTERRUPTED");
        } catch (Exception ex) {
            // No provider body, request URL, key, or exception detail may reach logs/Admin.
            return result(start, List.of(), "PROVIDER_ERROR");
        }
    }

    private static boolean supportsGenerateContent(JsonNode methods) {
        if (!methods.isArray()) return false;
        for (JsonNode method : methods) if ("generateContent".equals(method.asText())) return true;
        return false;
    }

    private static boolean validId(String id, String key) {
        return !id.isBlank() && id.length() <= 160 && !id.contains(key)
                && id.matches("[A-Za-z0-9._-]+");
    }

    private static long elapsed(long start) { return Math.max(0, (System.nanoTime() - start) / 1_000_000); }
    private static AiConnectionVerificationService.Models result(long start, List<String> ids, String code) {
        return new AiConnectionVerificationService.Models(code.isEmpty() && !ids.isEmpty(), elapsed(start), ids, code);
    }
    private static String status(int status) {
        return switch (status) {
            case 400 -> "INVALID_URL";
            case 401, 403 -> "AUTH_FAILED";
            case 404 -> "NOT_FOUND";
            case 429 -> "RATE_LIMITED";
            default -> "PROVIDER_ERROR";
        };
    }

    /** Bound bytes while receiving, not after allocating an arbitrary provider response. */
    private static final class LimitedBody implements HttpResponse.BodySubscriber<byte[]> {
        private final CompletableFuture<byte[]> body = new CompletableFuture<>();
        private final ByteArrayOutputStream bytes = new ByteArrayOutputStream();
        private Flow.Subscription subscription;
        @Override public CompletionStage<byte[]> getBody() { return body; }
        @Override public void onSubscribe(Flow.Subscription value) { subscription = value; value.request(1); }
        @Override public void onNext(List<ByteBuffer> buffers) {
            if (body.isDone()) return;
            for (ByteBuffer buffer : buffers) {
                if (buffer.remaining() > MAX_BYTES - bytes.size()) {
                    subscription.cancel();
                    body.completeExceptionally(new IllegalStateException("Model catalog response too large"));
                    return;
                }
                byte[] chunk = new byte[buffer.remaining()];
                buffer.get(chunk);
                bytes.writeBytes(chunk);
            }
            subscription.request(1);
        }
        @Override public void onError(Throwable error) { body.completeExceptionally(error); }
        @Override public void onComplete() { body.complete(bytes.toByteArray()); }
    }
}
