package com.example.tnenglish.ai;

import com.example.tnenglish.aicore.core.AiWavUtils;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.io.ByteArrayOutputStream;
import java.net.URI;
import java.net.http.*;
import java.nio.ByteBuffer;
import java.time.Duration;
import java.util.*;
import java.util.concurrent.*;
import java.util.concurrent.Flow;

/** Explicit admin action only. One exact provider/model/voice; no fallback and no provider error text. */
final class AiVoiceSampleGenerator {
    record Sample(String mime, byte[] audio) {
        @Override public String toString() { return "Sample[audio=OMITTED]"; }
    }
    private static final int LIMIT=2*1024*1024;
    private static final String TEXT="Hello! Let's practise speaking English together. Take your time and enjoy the conversation.";
    private final ObjectMapper mapper;
    private final HttpClient http=HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5))
            .followRedirects(HttpClient.Redirect.NEVER).build();
    AiVoiceSampleGenerator(ObjectMapper mapper) { this.mapper=mapper; }
    static final class Failure extends Exception {
        private final String code;
        Failure(String code) { super(code); this.code=code; }
        String code(){return code;}
    }
    Sample generate(AiConnectionVerificationService.Candidate c) throws Exception {
        try { return synthesize(c); }
        catch(Failure | InterruptedException ex){throw ex;}
        catch(TimeoutException | HttpTimeoutException ex){throw new Failure("VOICE_TIMEOUT");}
        catch(ExecutionException ex){
            Throwable cause=ex.getCause();
            if(cause instanceof Failure failure) throw failure;
            if(cause instanceof HttpTimeoutException) throw new Failure("VOICE_TIMEOUT");
            throw new Failure("VOICE_TRANSPORT_ERROR");
        }
        catch(Exception ex){throw new Failure("VOICE_INVALID_AUDIO");}
    }
    private Sample synthesize(AiConnectionVerificationService.Candidate c) throws Exception {
        if("REALTIME_GEMINI".equals(c.capability())) return live(c);
        boolean gemini="TTS_GEMINI".equals(c.capability());
        if(!gemini && !"TTS_ELEVENLABS".equals(c.capability())) throw new IllegalArgumentException();
        String base=c.baseUrl();
        if(!gemini && !base.endsWith("/v1")) throw new IllegalArgumentException();
        String url=gemini?base+"/v1beta/models/"+c.model()+":generateContent":base+"/text-to-speech/"+c.voice();
        Object payload=gemini?Map.of("contents",List.of(Map.of("parts",List.of(Map.of("text",TEXT)))),
                "generationConfig",Map.of("responseModalities",List.of("AUDIO"),"speechConfig",
                Map.of("voiceConfig",Map.of("prebuiltVoiceConfig",Map.of("voiceName",c.voice())))))
                :Map.of("text",TEXT,"model_id",c.model());
        var request=HttpRequest.newBuilder(URI.create(url)).timeout(Duration.ofSeconds(25))
                .header(gemini?"x-goog-api-key":"xi-api-key",c.apiKey()).header("Content-Type","application/json")
                .POST(HttpRequest.BodyPublishers.ofByteArray(mapper.writeValueAsBytes(payload))).build();
        var pending=http.sendAsync(request,ignored->new LimitedBody());
        HttpResponse<byte[]> response;
        try { response=pending.get(28,TimeUnit.SECONDS); }
        finally { if(!pending.isDone()) pending.cancel(true); }
        if(response.statusCode()<200 || response.statusCode()>=300) throw new Failure(switch(response.statusCode()){
            case 401,403 -> "VOICE_AUTH_FAILED";
            case 429 -> "VOICE_RATE_LIMITED";
            case 400,404,422 -> "VOICE_NOT_SUPPORTED";
            default -> "VOICE_PROVIDER_ERROR";
        });
        if(!gemini) {
            byte[] bytes=response.body();
            if(!response.headers().firstValue("Content-Type").orElse("").startsWith("audio/") || !mp3(bytes)) throw new IllegalStateException();
            return new Sample("audio/mpeg",bytes);
        }
        var pcm=new ByteArrayOutputStream();
        for(JsonNode part:mapper.readTree(response.body()).path("candidates").path(0).path("content").path("parts")) {
            JsonNode inline=part.has("inlineData")?part.path("inlineData"):part.path("inline_data");
            String mime=(inline.has("mimeType")?inline.path("mimeType"):inline.path("mime_type")).asText("").toLowerCase(Locale.ROOT);
            if(!mime.startsWith("audio/")) continue;
            byte[] bytes=Base64.getDecoder().decode(inline.path("data").asText(""));
            if(bytes.length>LIMIT-pcm.size()-44) throw new Failure("VOICE_AUDIO_TOO_LARGE");
            if(mime.startsWith("audio/wav") || mime.startsWith("audio/x-wav")) {
                if(pcm.size()!=0 || !wav(bytes)) throw new Failure("VOICE_INVALID_AUDIO");
                return new Sample("audio/wav",bytes);
            }
            if(!mime.startsWith("audio/l16") && !mime.startsWith("audio/pcm")) throw new Failure("VOICE_INVALID_AUDIO");
            var rate=java.util.regex.Pattern.compile("(?:^|;)\\s*rate\\s*=\\s*([0-9]+)").matcher(mime);
            if(!rate.find() || !"24000".equals(rate.group(1)) || bytes.length%2!=0) throw new Failure("VOICE_INVALID_AUDIO");
            pcm.writeBytes(bytes);
        }
        byte[] bytes=pcm.toByteArray();
        if(bytes.length<2) throw new IllegalStateException();
        return new Sample("audio/wav",AiWavUtils.pcm16ToWav(bytes,24000,1));
    }
    private Sample live(AiConnectionVerificationService.Candidate c) throws Exception {
        URI base=URI.create(c.baseUrl());
        URI uri=new URI(base.getScheme().equals("https")?"wss":"ws",base.getRawAuthority(),
                "/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent",null,null);
        CompletableFuture<Sample> result=new CompletableFuture<>();
        WebSocket.Listener listener=new WebSocket.Listener() {
            final ByteArrayOutputStream frames=new ByteArrayOutputStream(), pcm=new ByteArrayOutputStream();
            boolean prompted;
            private void accept(WebSocket socket,JsonNode json) throws Exception {
                if(json==null || !json.isObject() || json.has("error")) throw new IllegalStateException();
                if(!prompted && (json.path("setupComplete").isObject() || json.path("setup_complete").isObject())) {
                    prompted=true;
                    socket.sendText(mapper.writeValueAsString(Map.of("clientContent",Map.of("turns",List.of(
                            Map.of("role","user","parts",List.of(Map.of("text","Say only this sentence, exactly: "+TEXT)))),"turnComplete",true))),true);
                }
                JsonNode content=json.has("serverContent")?json.path("serverContent"):json.path("server_content");
                JsonNode turn=content.has("modelTurn")?content.path("modelTurn"):content.path("model_turn");
                for(JsonNode part:turn.path("parts")) {
                    JsonNode inline=part.has("inlineData")?part.path("inlineData"):part.path("inline_data");
                    String mime=inline.has("mimeType")?inline.path("mimeType").asText(""):inline.path("mime_type").asText("");
                    if(!mime.startsWith("audio/pcm") || (!mime.contains("rate=24000"))) continue;
                    byte[] bytes=Base64.getDecoder().decode(inline.path("data").asText(""));
                    if(bytes.length>LIMIT-pcm.size()-44) throw new Failure("VOICE_AUDIO_TOO_LARGE");
                    pcm.writeBytes(bytes);
                }
                if(content.path("turnComplete").asBoolean() || content.path("turn_complete").asBoolean()) {
                    if(pcm.size()<2) throw new IllegalStateException();
                    result.complete(new Sample("audio/wav",AiWavUtils.pcm16ToWav(pcm.toByteArray(),24000,1)));
                }
            }
            public void onOpen(WebSocket socket){socket.request(1);}
            private void fragment(WebSocket socket,byte[] bytes,boolean last) {
                try {
                    if(bytes.length>LIMIT-frames.size()) throw new IllegalStateException();
                    frames.writeBytes(bytes);
                    if(last) { accept(socket,mapper.readTree(frames.toByteArray())); frames.reset(); }
                } catch(Exception ex){result.completeExceptionally(ex instanceof Failure?ex:new Failure("VOICE_INVALID_AUDIO"));socket.abort();}
                if(!result.isDone()) socket.request(1);
            }
            public CompletionStage<?> onText(WebSocket socket,CharSequence data,boolean last){fragment(socket,data.toString().getBytes(java.nio.charset.StandardCharsets.UTF_8),last);return null;}
            public CompletionStage<?> onBinary(WebSocket socket,ByteBuffer data,boolean last){byte[] bytes=new byte[data.remaining()];data.get(bytes);fragment(socket,bytes,last);return null;}
            public CompletionStage<?> onClose(WebSocket socket,int code,String reason){result.completeExceptionally(new Failure("VOICE_PROVIDER_ERROR"));return null;}
            public void onError(WebSocket socket,Throwable error){result.completeExceptionally(new Failure("VOICE_TRANSPORT_ERROR"));}
        };
        var opening=http.newWebSocketBuilder().connectTimeout(Duration.ofSeconds(6)).header("x-goog-api-key",c.apiKey()).buildAsync(uri,listener);
        WebSocket socket=null;
        try {
            socket=opening.get(8,TimeUnit.SECONDS);
            socket.sendText(mapper.writeValueAsString(Map.of("setup",Map.of("model","models/"+c.model(),
                    "generationConfig",Map.of("responseModalities",List.of("AUDIO"),"speechConfig",Map.of(
                    "voiceConfig",Map.of("prebuiltVoiceConfig",Map.of("voiceName",c.voice()))))))),true).get(3,TimeUnit.SECONDS);
            return result.get(20,TimeUnit.SECONDS);
        } finally {
            if(socket!=null) socket.abort(); else opening.whenComplete((late,error)->{if(late!=null)late.abort();});
        }
    }
    private static boolean mp3(byte[] b){return b.length>44 && ((b[0]=='I'&&b[1]=='D'&&b[2]=='3')||((b[0]&255)==255&&(b[1]&224)==224));}
    private static boolean wav(byte[] b){return b.length>44&&b[0]=='R'&&b[1]=='I'&&b[2]=='F'&&b[3]=='F'&&b[8]=='W'&&b[9]=='A'&&b[10]=='V'&&b[11]=='E';}
    private static final class LimitedBody implements HttpResponse.BodySubscriber<byte[]> {
        final CompletableFuture<byte[]> result=new CompletableFuture<>(); final ByteArrayOutputStream bytes=new ByteArrayOutputStream(); Flow.Subscription subscription;
        public CompletionStage<byte[]> getBody(){return result;}
        public void onSubscribe(Flow.Subscription s){subscription=s;result.whenComplete((b,e)->{if(e!=null)s.cancel();});s.request(1);}
        public void onNext(List<ByteBuffer> buffers){for(var b:buffers){if(b.remaining()>LIMIT-bytes.size()){subscription.cancel();result.completeExceptionally(new Failure("VOICE_AUDIO_TOO_LARGE"));return;}byte[] part=new byte[b.remaining()];b.get(part);bytes.writeBytes(part);}subscription.request(1);}
        public void onError(Throwable error){result.completeExceptionally(error);}
        public void onComplete(){result.complete(bytes.toByteArray());}
    }
}
