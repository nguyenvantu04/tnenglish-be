package com.example.tnenglish.ai;

import com.example.tnenglish.aicore.core.AiEndpointValidator;
import com.example.tnenglish.aicore.core.AiProviderException;
import com.example.tnenglish.aicore.probe.OpenAiCompatibleLlmProber;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.Semaphore;

/** Explicit credentials only. Verification never saves keys or falls back to module defaults. */
@Service
public class AiConnectionVerificationService {
    private static final long VALID_SECONDS = 600;
    private final OpenAiCompatibleLlmProber prober;
    private final com.example.tnenglish.aicore.probe.OpenAiCompatibleSttProber stt = new com.example.tnenglish.aicore.probe.OpenAiCompatibleSttProber();
    private final com.example.tnenglish.aicore.probe.GeminiLiveProber live;
    private final com.example.tnenglish.aicore.probe.AzureSpeechProber azure = new com.example.tnenglish.aicore.probe.AzureSpeechProber();
    private final MultimediaConnectionProber multimedia;
    private final TtsModelCatalog ttsModels;
    private final AiVoiceCatalog voices;
    private final Semaphore slots = new Semaphore(4);
    private final ConcurrentHashMap<String, Verification> verified = new ConcurrentHashMap<>();

    public AiConnectionVerificationService(ObjectMapper mapper) {
        this.prober = new OpenAiCompatibleLlmProber(mapper);
        this.live = new com.example.tnenglish.aicore.probe.GeminiLiveProber(mapper);
        this.multimedia = new MultimediaConnectionProber(mapper);
        this.ttsModels = new TtsModelCatalog(mapper);
        this.voices = new AiVoiceCatalog(mapper);
    }

    public record Candidate(String baseUrl, String apiKey, String model, String capability,
                            String region, String voice, String apiSecret, String agentName) {
        @Override public String toString() { return "Candidate[credentials=REDACTED]"; }
    }
    // Do not return provider error bodies or generated content: either may echo credentials.
    public record Models(boolean ok, long latencyMs, List<String> models, String errorCode) {}
    public record Probe(boolean ok, long latencyMs, String errorCode, String verificationToken, Instant expiresAt) {}
    private record Verification(String token, byte[] fingerprint, Instant expiresAt) {}

    public Models models(Candidate raw) {
        Candidate candidate = validate(raw, false);
        acquire();
        try {
            if (java.util.Set.of("TTS_GEMINI", "TTS_ELEVENLABS").contains(candidate.capability()))
                return ttsModels.fetch(candidate);
            List<String> ids;
            boolean ok;
            long latency;
            String code;
            switch(candidate.capability()) {
                case "TEXT_LLM" -> { var r=prober.fetchModels(candidate.baseUrl(),candidate.apiKey());ids=r.models();ok=r.ok();latency=r.latencyMs();code=r.errorCode(); }
                case "STT_OPENAI" -> { var r=stt.fetchSttModels(candidate.baseUrl(),candidate.apiKey());ids=r.models();ok=r.ok();latency=r.latencyMs();code=r.errorCode(); }
                case "REALTIME_GEMINI" -> { var r=live.fetchModels(candidate.baseUrl(),candidate.apiKey());ids=r.models();ok=r.ok();latency=r.latencyMs();code=r.errorCode(); }
                default -> { return new Models(false,0,List.of(),"MODEL_LIST_UNAVAILABLE"); }
            }
            List<String> models = ids.stream()
                    .filter(id -> !id.isBlank() && id.length() <= 160
                            && id.chars().noneMatch(Character::isISOControl)
                            && !id.contains(candidate.apiKey()))
                    .limit(500).toList();
            return new Models(ok && !models.isEmpty(), latency, models,
                    ok && models.isEmpty() ? "EMPTY_MODELS" : safeCode(code));
        } finally { slots.release(); }
    }

    public record VoiceRequest(Candidate candidate, String pageToken) {
        @Override public String toString() { return "VoiceRequest[credentials=REDACTED]"; }
    }
    public AiVoiceCatalog.Page voices(VoiceRequest request) {
        if(request==null) throw invalid();
        Candidate candidate=validate(request.candidate(),false);
        String token=request.pageToken()==null?"":request.pageToken();
        if(token.length()>2048 || token.chars().anyMatch(Character::isISOControl)) throw invalid();
        acquire();
        try { return voices.fetch(candidate,token); }
        finally { slots.release(); }
    }

    public record SavedProbe(boolean ok, long latencyMs, String errorCode, Instant checkedAt) {}

    public SavedProbe probeSaved(com.example.tnenglish.common.ai.AiConnectionRegistry.Provider provider) {
        var result = probe(new Candidate(provider.baseUrl(), provider.apiKey(), provider.model(), provider.capability(),
                provider.region(), provider.voice(), provider.apiSecret(), provider.agentName()), null);
        return new SavedProbe(result.ok(), result.latencyMs(), result.errorCode(), Instant.now());
    }

    public Probe probe(Candidate raw, String actor) {
        Candidate candidate = validate(raw, true);
        acquire();
        try {
            if (actor != null) verified.remove(actor);
            MultimediaConnectionProber.Result result;
            switch(candidate.capability()) {
                case "TEXT_LLM" -> { var r=prober.testConnection(candidate.baseUrl(),candidate.apiKey(),candidate.model());result=new MultimediaConnectionProber.Result(r.ok(),r.latencyMs(),r.errorCode()); }
                case "STT_OPENAI" -> { var r=stt.testSttTranscription(candidate.baseUrl(),candidate.apiKey(),candidate.model());result=new MultimediaConnectionProber.Result(r.ok(),r.latencyMs(),r.errorCode()); }
                case "AZURE_PRONUNCIATION" -> { var r=azure.testAzureSpeech(candidate.region(),candidate.apiKey());result=new MultimediaConnectionProber.Result(r.ok(),r.latencyMs(),r.errorCode()); }
                default -> result=multimedia.probe(candidate);
            }
            if (!result.ok()) return new Probe(false, result.latencyMs(), safeCode(result.errorCode()), "", null);
            // Saved-version checks must not mint a creation token or invalidate an open draft.
            if (actor == null) return new Probe(true, result.latencyMs(), "", "", null);
            Instant now = Instant.now();
            verified.entrySet().removeIf(entry -> !entry.getValue().expiresAt().isAfter(now));
            if (verified.size() >= 256) throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS, "AI_REGISTRY_BUSY");
            var verification = new Verification(UUID.randomUUID().toString(), fingerprint(candidate), now.plusSeconds(VALID_SECONDS));
            verified.put(actor, verification);
            return new Probe(true, result.latencyMs(), "", verification.token(), verification.expiresAt());
        } finally { slots.release(); }
    }

    public Candidate requireVerified(Candidate raw, String token, String actor) {
        Candidate candidate = validate(raw, true);
        Verification verification = verified.get(actor);
        if (verification == null || token == null || !verification.token().equals(token)
                || !verification.expiresAt().isAfter(Instant.now())
                || !MessageDigest.isEqual(verification.fingerprint(), fingerprint(candidate))) {
            throw new ResponseStatusException(HttpStatus.PRECONDITION_FAILED, "AI_REGISTRY_VERIFICATION_REQUIRED");
        }
        return candidate;
    }

    public void consume(String token, String actor) {
        verified.computeIfPresent(actor, (key, value) -> value.token().equals(token) ? null : value);
    }

    private static Candidate validate(Candidate raw, boolean needsModel) {
        if (raw == null) throw invalid();
        String capability=com.example.tnenglish.common.ai.AiCapabilities.type(raw.capability());
        String key=clean(raw.apiKey()),model=clean(raw.model()),region=clean(raw.region()),voice=clean(raw.voice());
        String secret=clean(raw.apiSecret()),agent=clean(raw.agentName());
        if(key.isBlank()||key.length()>2000||model.length()>160||region.length()>80||voice.length()>160
                ||secret.length()>2000||agent.length()>100
                ||List.of(key,model,region,voice,secret,agent).stream().anyMatch(v->v.chars().anyMatch(Character::isISOControl))) throw invalid();
        if(needsModel&&!java.util.Set.of("AZURE_PRONUNCIATION","LIVEKIT").contains(capability)&&model.isBlank()) throw invalid();
        try {
            String base;
            switch(capability) {
                case "AZURE_PRONUNCIATION" -> {
                    if(!region.matches("[a-z][a-z0-9-]{1,39}")) throw invalid();
                    base="https://"+region+".stt.speech.microsoft.com";model="";voice="";secret="";agent="";
                }
                case "LIVEKIT" -> {
                    String value=clean(raw.baseUrl());
                    if(!value.startsWith("wss://")&&!value.matches("ws://(localhost|127\\.0\\.0\\.1)(:\\d{1,5})?/?")) throw invalid();
                    base=AiEndpointValidator.normalizeHttpsOrLocal(value.replaceFirst("^wss://","https://").replaceFirst("^ws://","http://"));
                    if(!java.net.URI.create(base).getPath().isEmpty()) throw invalid();
                    base=base.replaceFirst("^https://","wss://").replaceFirst("^http://","ws://");
                    if(needsModel&&(secret.length()<32||agent.isBlank()||!agent.matches("[A-Za-z0-9._-]+"))) throw invalid();
                    model="";region="";voice="";
                }
                case "STT_OPENAI" -> {
                    base=AiEndpointValidator.normalizeSttBaseUrl(raw.baseUrl());region="";voice="";secret="";agent="";
                }
                default -> {
                    base=AiEndpointValidator.normalizeHttpsOrLocal(raw.baseUrl());
                    if(base.endsWith("/models")) throw invalid();
                    if(base.endsWith("/chat/completions")) base=base.substring(0,base.length()-"/chat/completions".length());
                    if(java.util.Set.of("REALTIME_GEMINI","TTS_GEMINI").contains(capability)) {
                        // Runtime Gemini adapters do not support arbitrary API prefixes.
                        if(!java.net.URI.create(base).getPath().isEmpty()) throw invalid();
                        model=AiEndpointValidator.stripModelsPrefix(model);
                        if(!model.isBlank()&&!model.matches("[A-Za-z0-9._-]+")) throw invalid();
                    }
                    if(java.util.Set.of("TTS_GEMINI","TTS_ELEVENLABS").contains(capability)) {
                        if(needsModel&&!voice.matches("[A-Za-z0-9_-]{1,160}")) throw invalid();
                    } else voice="";
                    region="";secret="";agent="";
                }
            }
            if(base.length()>300) throw invalid();
            return new Candidate(base,key,model,capability,region,voice,secret,agent);
        } catch(AiProviderException|IllegalArgumentException ex) { throw invalid(); }
    }

    private void acquire() {
        if (!slots.tryAcquire()) throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS, "AI_REGISTRY_BUSY");
    }
    private static byte[] fingerprint(Candidate candidate) {
        try {
            // JSON serialization is unnecessary; length prefixes keep field boundaries unambiguous.
            String input = candidate.baseUrl().length() + ":" + candidate.baseUrl()
                    + candidate.apiKey().length() + ":" + candidate.apiKey()
                    + candidate.model().length() + ":" + candidate.model()
                    + candidate.capability().length()+":"+candidate.capability()
                    + candidate.region().length()+":"+candidate.region()
                    + candidate.voice().length()+":"+candidate.voice()
                    + candidate.apiSecret().length()+":"+candidate.apiSecret()
                    + candidate.agentName().length()+":"+candidate.agentName();
            return MessageDigest.getInstance("SHA-256").digest(input.getBytes(StandardCharsets.UTF_8));
        } catch (java.security.NoSuchAlgorithmException ex) { throw new IllegalStateException("SHA-256 unavailable"); }
    }
    private static String safeCode(String code) {
        return switch (code == null ? "" : code) {
            case "" -> "";
            case "AUTH_FAILED", "NOT_FOUND", "RATE_LIMITED", "TIMEOUT", "EMPTY_RESPONSE", "EMPTY_MODELS",
                 "INVALID_URL", "MISSING_CONFIG", "INTERRUPTED", "CAPABILITY_NOT_VERIFIED", "NOT_REALTIME_MODEL",
                 "NO_REALTIME_MODELS", "NO_STT_MODELS", "UNSUPPORTED_FORMAT", "MISSING_SEGMENTS", "MODEL_LIST_UNAVAILABLE" -> code;
            case "HTTP_401", "HTTP_403" -> "AUTH_FAILED";
            case "HTTP_429" -> "RATE_LIMITED";
            case "HTTP_404", "MODEL_NOT_FOUND" -> "NOT_FOUND";
            default -> "PROVIDER_ERROR";
        };
    }
    private static String clean(String value) { return value == null ? "" : value.strip(); }
    private static ResponseStatusException invalid() {
        return new ResponseStatusException(HttpStatus.BAD_REQUEST, "AI_REGISTRY_INVALID");
    }
}
