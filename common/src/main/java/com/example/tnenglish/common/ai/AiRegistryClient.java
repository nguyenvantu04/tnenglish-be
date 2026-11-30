package com.example.tnenglish.common.ai;

import org.springframework.http.HttpStatus;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.web.client.RestClient;
import org.springframework.web.server.ResponseStatusException;
import java.time.Duration;
import java.net.URI;
import java.util.Map;

/** Service-to-owner transport. Credentials never travel through the public gateway or redirects. */
public final class AiRegistryClient {
    private static final org.slf4j.Logger log=org.slf4j.LoggerFactory.getLogger(AiRegistryClient.class);
    private final java.util.concurrent.atomic.AtomicLong nextSnapshotWarning=new java.util.concurrent.atomic.AtomicLong();
    private final RestClient client;
    private final String module;
    private final String token;
    public record Snapshot(boolean enabled, Map<String,AiConnectionRegistry.Provider> providers) {
        @Override public String toString() { return "Snapshot[credentials=REDACTED]"; }
    }
    public AiRegistryClient(String baseUrl, String module, String token) {
        this(baseUrl,module,token,"");
    }
    public AiRegistryClient(String baseUrl, String module, String token, String trustedHttpOrigin) {
        URI uri=URI.create(baseUrl);
        // Only an explicit deployment origin may carry credentials over container-network HTTP.
        // Require an origin, not a path/prefix; redirects remain disabled below.
        boolean trustedHttp="http".equals(uri.getScheme()) && !trustedHttpOrigin.isBlank()
                && uri.getRawAuthority()!=null && (uri.getRawPath()==null || uri.getRawPath().isEmpty())
                && ("http://"+uri.getRawAuthority()).equals(trustedHttpOrigin);
        if(uri.getHost()==null || uri.getUserInfo()!=null || uri.getQuery()!=null || uri.getFragment()!=null
                || !("https".equals(uri.getScheme()) || ("http".equals(uri.getScheme())
                && (java.util.Set.of("localhost","127.0.0.1").contains(uri.getHost()) || trustedHttp))))
            throw new IllegalArgumentException("AI registry owner requires HTTPS or explicitly trusted local HTTP");
        this.module=module; this.token=token==null?"":token;
        var factory=new SimpleClientHttpRequestFactory() {
            @Override protected void prepareConnection(java.net.HttpURLConnection connection,String method) throws java.io.IOException {
                super.prepareConnection(connection,method);
                connection.setInstanceFollowRedirects(false);
            }
        };
        factory.setConnectTimeout(Duration.ofSeconds(2)); factory.setReadTimeout(Duration.ofSeconds(3));
        client=RestClient.builder().baseUrl(baseUrl).requestFactory(factory).build();
    }
    public Snapshot snapshot(Map<String,String> versions) {
        if(token.isBlank()) { snapshotFailure("MISSING_SERVICE_TOKEN"); throw unavailable(); }
        try {
            Snapshot result=client.post().uri("/internal/ai-registry/{module}/resolve",module)
                    .header("X-Ai-Service-Token",token).body(versions).retrieve().body(Snapshot.class);
            if(result==null || result.providers()==null) {
                snapshotFailure("INVALID_RESPONSE"); throw unavailable();
            }
            return result;
        } catch(org.springframework.web.client.RestClientResponseException ex) {
            snapshotFailure("HTTP_"+ex.getStatusCode().value()); throw unavailable();
        } catch(org.springframework.web.client.ResourceAccessException ex) {
            snapshotFailure("TRANSPORT_UNAVAILABLE"); throw unavailable();
        } catch(RuntimeException ex) {
            if(!(ex instanceof ResponseStatusException)) snapshotFailure("RESPONSE_DECODE_OR_CLIENT_ERROR");
            throw unavailable();
        }
    }
    public record Heartbeat(String task, boolean registryEnabled, String source, String connectionId) {}
    public record Call(String task,String connectionId,String outcome,long latency,java.time.Instant at) {}
    public record Telemetry(String instance,java.time.Instant started,long dropped,
                            java.util.List<Heartbeat> heartbeats,java.util.List<Call> calls) {}
    public void telemetry(Telemetry payload) {
        if(token.isBlank()) throw unavailable();
        try {
            client.post().uri("/internal/ai-registry/{module}/telemetry",module)
                    .header("X-Ai-Service-Token",token).body(payload).retrieve().toBodilessEntity();
        } catch(RuntimeException ex) { throw unavailable(); }
    }
    public AiVoicePolicy voicePolicy(String task) {
        if(token.isBlank() || !"speaking".equals(module)) throw unavailable();
        try {
            var result=client.post().uri("/internal/ai-registry/{module}/voice-policy",module)
                    .header("X-Ai-Service-Token",token).body(Map.of("task",task)).retrieve().body(AiVoicePolicy.class);
            if(result==null || result.voices()==null) throw unavailable();
            return result;
        } catch(RuntimeException ex){throw unavailable();}
    }
    public byte[] voiceSample(String task,String voice) {
        if(token.isBlank() || !"speaking".equals(module)) throw unavailable();
        try {
            byte[] audio=client.post().uri("/internal/ai-registry/{module}/voice-sample",module)
                    .header("X-Ai-Service-Token",token).body(Map.of("task",task,"voice",voice)).retrieve().body(byte[].class);
            if(audio==null || audio.length<=44 || audio.length>2097152) throw unavailable();
            return audio;
        }catch(RuntimeException ex){throw unavailable();}
    }
    public AiAllowance.Decision allowance(AiAllowance.Request request) {
        if (token.isBlank()) throw unavailable();
        try {
            var result=client.post().uri("/internal/ai-registry/{module}/allowance",module)
                    .header("X-Ai-Service-Token",token).body(request).retrieve().body(AiAllowance.Decision.class);
            if(result==null || result.limit()<0 || result.limit()>1000000) throw unavailable();
            return result;
        } catch(org.springframework.web.client.HttpClientErrorException.Forbidden ex) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN,"AI_ALLOWANCE_BLOCKED");
        } catch(RuntimeException ex) { throw unavailable(); }
    }
    public void allowanceBaseline(String feature, int baseline) {
        if (token.isBlank()) throw unavailable();
        try {
            client.post().uri("/internal/ai-registry/{module}/allowance-baseline",module)
                    .header("X-Ai-Service-Token",token).body(new AiAllowance.Request(feature,"",baseline))
                    .retrieve().toBodilessEntity();
        } catch(RuntimeException ex) { throw unavailable(); }
    }
    private void snapshotFailure(String category) {
        long now=System.nanoTime(), next=nextSnapshotWarning.get();
        if(now>=next && nextSnapshotWarning.compareAndSet(next,now+java.util.concurrent.TimeUnit.SECONDS.toNanos(30)))
            // Never attach the exception: HTTP error messages/bodies may contain decrypted credentials.
            log.warn("AI registry resolve failed: module={}, category={} (warnings limited to once per 30s)",module,category);
    }
    public String module() { return module; }
    private static ResponseStatusException unavailable() {
        return new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,"AI_REGISTRY_UNAVAILABLE");
    }
}
