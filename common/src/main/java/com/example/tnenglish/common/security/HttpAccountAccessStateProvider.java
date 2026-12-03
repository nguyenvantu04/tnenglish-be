package com.example.tnenglish.common.security;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;

/** Bounded, non-redirecting service-to-service lookup. No bearer token is sent to Identity. */
public final class HttpAccountAccessStateProvider implements AccountAccessStateProvider {
    private final URI base;
    private final String token;
    private final ObjectMapper json;
    private final HttpClient client = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(2)).followRedirects(HttpClient.Redirect.NEVER).build();

    public HttpAccountAccessStateProvider(String baseUrl, String token, String trustedHttpOrigin, ObjectMapper json) {
        this.base = URI.create(baseUrl.endsWith("/") ? baseUrl.substring(0, baseUrl.length() - 1) : baseUrl);
        boolean secure = "https".equals(base.getScheme());
        boolean trustedHttp = "http".equals(base.getScheme())
                && ("localhost".equals(base.getHost()) || "127.0.0.1".equals(base.getHost())
                || "[::1]".equals(base.getHost()) || base.toString().equals(trustedHttpOrigin));
        if ((!secure && !trustedHttp) || base.getHost() == null || base.getUserInfo() != null
                || base.getQuery() != null || base.getFragment() != null
                || !(base.getPath().isEmpty() || "/".equals(base.getPath()))) {
            throw new IllegalStateException("Account-state owner requires HTTPS or an explicitly trusted local HTTP origin");
        }
        if (token == null || token.isBlank()) {
            throw new IllegalStateException("Account-state internal token is required");
        }
        this.token = token;
        this.json = json;
    }

    @Override
    public AccountAccessState find(String userId) {
        java.util.concurrent.CompletableFuture<HttpResponse<byte[]>> pending = null;
        try {
            HttpRequest request = HttpRequest.newBuilder(URI.create(base + "/internal/users/" + userId + "/access-state"))
                    .timeout(Duration.ofSeconds(3)).header("X-Internal-Token", token)
                    .header("Accept", "application/json").GET().build();
            pending = client.sendAsync(request, info -> new BoundedBody());
            // Bound headers AND full body, including a peer that stalls after sending headers.
            var response = pending.get(3, java.util.concurrent.TimeUnit.SECONDS);
            if (response.statusCode() != 200) throw new IllegalStateException("Account-state lookup rejected");
            return json.readValue(response.body(), AccountAccessState.class);
        } catch (InterruptedException error) {
            Thread.currentThread().interrupt();
            throw new IllegalStateException("Account-state lookup interrupted");
        } catch (Exception error) {
            throw new IllegalStateException("Account-state lookup unavailable");
        } finally {
            if (pending != null && !pending.isDone()) pending.cancel(true);
        }
    }

    /** Consume at most 4KB before completing the response future. */
    private static final class BoundedBody implements HttpResponse.BodySubscriber<byte[]> {
        private final java.util.concurrent.CompletableFuture<byte[]> result = new java.util.concurrent.CompletableFuture<>();
        private final java.io.ByteArrayOutputStream bytes = new java.io.ByteArrayOutputStream();
        private java.util.concurrent.Flow.Subscription subscription;
        public java.util.concurrent.CompletionStage<byte[]> getBody() { return result; }
        public void onSubscribe(java.util.concurrent.Flow.Subscription value) {
            subscription = value;
            subscription.request(1);
        }
        public void onNext(java.util.List<java.nio.ByteBuffer> buffers) {
            for (var buffer : buffers) {
                if (buffer.remaining() > 4096 - bytes.size()) {
                    subscription.cancel();
                    result.completeExceptionally(new IllegalStateException("Account-state response too large"));
                    return;
                }
                while (buffer.hasRemaining()) bytes.write(buffer.get());
            }
            subscription.request(1);
        }
        public void onError(Throwable error) { result.completeExceptionally(error); }
        public void onComplete() { result.complete(bytes.toByteArray()); }
    }
}
