package com.example.tnenglish.ai;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.net.URI;
import java.net.http.*;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.Instant;
import java.util.*;
import java.util.concurrent.*;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;

/** Explicit draft credentials only; never return provider payloads, tokens or exception messages. */
final class MultimediaConnectionProber {
    record Result(boolean ok, long latencyMs, String errorCode) {}
    private final ObjectMapper mapper;
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();
    MultimediaConnectionProber(ObjectMapper mapper) { this.mapper=mapper; }

    Result probe(AiConnectionVerificationService.Candidate c) {
        long start=System.nanoTime();
        try {
            String code=switch(c.capability()) {
                case "REALTIME_GEMINI" -> realtime(c);
                case "TTS_GEMINI" -> geminiTts(c);
                case "TTS_ELEVENLABS" -> elevenTts(c);
                case "LIVEKIT" -> livekit(c);
                default -> "UNSUPPORTED_CAPABILITY";
            };
            return new Result(code.isEmpty(),elapsed(start),code);
        } catch(InterruptedException ex) {
            Thread.currentThread().interrupt();
            return new Result(false,elapsed(start),"INTERRUPTED");
        } catch(TimeoutException ex) { return new Result(false,elapsed(start),"TIMEOUT"); }
        catch(Exception ex) { return new Result(false,elapsed(start),"PROVIDER_ERROR"); }
    }
    private String realtime(AiConnectionVerificationService.Candidate c) throws Exception {
        // x-goog-api-key stays in a header, never query strings or logs.
        URI base=URI.create(c.baseUrl());
        String scheme=base.getScheme().equals("https")?"wss":"ws";
        URI uri=new URI(scheme,base.getRawAuthority(),"/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent",null,null);
        CompletableFuture<Boolean> ready=new CompletableFuture<>();
        WebSocket.Listener listener=new WebSocket.Listener() {
            final StringBuilder message=new StringBuilder();
            final java.io.ByteArrayOutputStream binary=new java.io.ByteArrayOutputStream();
            private void accept(JsonNode json) {
                if(json==null || !json.isObject() || json.has("error")) ready.complete(false);
                else if(json.path("setupComplete").isObject() || json.path("setup_complete").isObject()) ready.complete(true);
            }
            @Override public void onOpen(WebSocket socket) { socket.request(1); }
            @Override public CompletionStage<?> onText(WebSocket socket,CharSequence data,boolean last) {
                if(message.length()+data.length()>65536) { ready.complete(false);socket.abort();return null; }
                message.append(data);
                if(last) {
                    try { accept(mapper.readTree(message.toString())); }
                    catch(Exception ex) { ready.complete(false); }
                    message.setLength(0);
                }
                socket.request(1);return null;
            }
            @Override public CompletionStage<?> onBinary(WebSocket socket,ByteBuffer data,boolean last) {
                // Gemini can send UTF-8 JSON (including setupComplete) in binary frames.
                // Accumulate fragments before parsing, with the same bounded message policy.
                if(binary.size()+(long)data.remaining()>65536) { ready.complete(false);socket.abort();return null; }
                byte[] part=new byte[data.remaining()];data.get(part);binary.writeBytes(part);
                if(last) {
                    try { accept(mapper.readTree(binary.toByteArray())); }
                    catch(Exception ex) { ready.complete(false); }
                    binary.reset();
                }
                socket.request(1);return null;
            }
            @Override public CompletionStage<?> onClose(WebSocket socket,int status,String reason) { ready.complete(false);return null; }
            @Override public void onError(WebSocket socket,Throwable error) { ready.complete(false); }
        };
        WebSocket socket=null;
        var opening=http.newWebSocketBuilder().connectTimeout(Duration.ofSeconds(8))
                .header("x-goog-api-key",c.apiKey()).buildAsync(uri,listener);
        try {
            socket=opening.get(10,TimeUnit.SECONDS);
            String setup=mapper.writeValueAsString(Map.of("setup",Map.of("model","models/"+c.model(),
                    "generationConfig",Map.of("responseModalities",List.of("AUDIO")))));
            socket.sendText(setup,true).get(5,TimeUnit.SECONDS);
            return ready.get(12,TimeUnit.SECONDS)?"":"CAPABILITY_NOT_VERIFIED";
        } catch(TimeoutException ex) { return "TIMEOUT"; }
        catch(ExecutionException ex) {
            // Classify only safe protocol status; never expose a URL, key or provider body.
            if(ex.getCause() instanceof WebSocketHandshakeException handshake)
                return status(handshake.getResponse().statusCode());
            if(ex.getCause() instanceof HttpTimeoutException) return "TIMEOUT";
            return "PROVIDER_ERROR";
        }
        finally {
            if(socket!=null) socket.abort();
            else opening.whenComplete((late,error)->{if(late!=null) late.abort();});
        }
    }
    private String geminiTts(AiConnectionVerificationService.Candidate c) throws Exception {
        var body=Map.of("contents",List.of(Map.of("parts",List.of(Map.of("text","Hello.")))),
                "generationConfig",Map.of("responseModalities",List.of("AUDIO"),"speechConfig",
                        Map.of("voiceConfig",Map.of("prebuiltVoiceConfig",Map.of("voiceName",c.voice())))));
        var response=send(c.baseUrl()+"/v1beta/models/"+c.model()+":generateContent","x-goog-api-key",c.apiKey(),body);
        String error=status(response.statusCode()); if(!error.isEmpty()) return error;
        JsonNode parts=mapper.readTree(response.body()).path("candidates").path(0).path("content").path("parts");
        for(JsonNode part:parts) {
            JsonNode inline=part.path("inlineData");
            String mime=inline.path("mimeType").asText("");
            String data=inline.path("data").asText("");
            if(mime.startsWith("audio/")&&!data.isBlank()&&Base64.getDecoder().decode(data).length>0) return "";
        }
        return "CAPABILITY_NOT_VERIFIED";
    }
    private String elevenTts(AiConnectionVerificationService.Candidate c) throws Exception {
        var response=send(c.baseUrl()+"/text-to-speech/"+c.voice(),"xi-api-key",c.apiKey(),
                Map.of("text","Hello.","model_id",c.model()));
        String error=status(response.statusCode());if(!error.isEmpty()) return error;
        byte[] bytes=response.body();
        boolean mp3=bytes.length>3&&((bytes[0]=='I'&&bytes[1]=='D'&&bytes[2]=='3')
                ||((bytes[0]&255)==255&&(bytes[1]&224)==224));
        return mp3&&response.headers().firstValue("Content-Type").orElse("").startsWith("audio/")?"":"CAPABILITY_NOT_VERIFIED";
    }
    private String livekit(AiConnectionVerificationService.Candidate c) throws Exception {
        String base=c.baseUrl().replaceFirst("^wss://","https://").replaceFirst("^ws://","http://");
        long now=Instant.now().getEpochSecond();
        String unsigned=encoded(mapper.writeValueAsBytes(Map.of("alg","HS256","typ","JWT")))+"."
                +encoded(mapper.writeValueAsBytes(Map.of("iss",c.apiKey(),"nbf",now-5,"exp",now+60,
                        "video",Map.of("roomList",true))));
        Mac mac=Mac.getInstance("HmacSHA256");
        mac.init(new SecretKeySpec(c.apiSecret().getBytes(StandardCharsets.UTF_8),"HmacSHA256"));
        String token=unsigned+"."+encoded(mac.doFinal(unsigned.getBytes(StandardCharsets.US_ASCII)));
        var response=send(base+"/twirp/livekit.RoomService/ListRooms","Authorization","Bearer "+token,Map.of());
        String error=status(response.statusCode());if(!error.isEmpty()) return error;
        // Empty protobuf JSON can omit rooms. This checks credentials/control API only, not an agent session.
        JsonNode root=mapper.readTree(response.body());
        return root!=null&&root.isObject()&&!root.has("error")&&(!root.has("rooms")||root.path("rooms").isArray())?"":"CAPABILITY_NOT_VERIFIED";
    }
    private HttpResponse<byte[]> send(String url,String header,String credential,Object body) throws Exception {
        HttpRequest request=HttpRequest.newBuilder(URI.create(url)).timeout(Duration.ofSeconds(25))
                .header(header,credential).header("Content-Type","application/json")
                .POST(HttpRequest.BodyPublishers.ofByteArray(mapper.writeValueAsBytes(body))).build();
        // Limit both response bytes and total wall time, including a server stalling after headers.
        var future=http.sendAsync(request,info->new LimitedBody());
        try { return future.get(30,TimeUnit.SECONDS); }
        finally { if(!future.isDone()) future.cancel(true); }
    }
    private static final class LimitedBody implements HttpResponse.BodySubscriber<byte[]> {
        private final CompletableFuture<byte[]> body=new CompletableFuture<>();
        private final java.io.ByteArrayOutputStream output=new java.io.ByteArrayOutputStream();
        private java.util.concurrent.Flow.Subscription subscription;
        public CompletionStage<byte[]> getBody(){return body;}
        public void onSubscribe(java.util.concurrent.Flow.Subscription value) {
            subscription=value;
            body.whenComplete((bytes,error)->{if(error!=null) subscription.cancel();});
            subscription.request(1);
        }
        public void onNext(List<ByteBuffer> buffers) {
            for(ByteBuffer buffer:buffers) {
                if(output.size()+(long)buffer.remaining()>4_000_000) {
                    subscription.cancel();body.completeExceptionally(new IllegalArgumentException());return;
                }
                byte[] part=new byte[buffer.remaining()];buffer.get(part);output.writeBytes(part);
            }
            subscription.request(1);
        }
        public void onError(Throwable error){body.completeExceptionally(error);}
        public void onComplete(){body.complete(output.toByteArray());}
    }
    private static String status(int status) {
        if(status>=200&&status<300) return "";
        return switch(status){case 401,403->"AUTH_FAILED";case 404->"NOT_FOUND";case 429->"RATE_LIMITED";default->"PROVIDER_ERROR";};
    }
    private static String encoded(byte[] value){return Base64.getUrlEncoder().withoutPadding().encodeToString(value);}
    private static long elapsed(long start){return Math.max(0,(System.nanoTime()-start)/1_000_000);}
}
