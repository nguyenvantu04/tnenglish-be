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

/** Read-only voice metadata. Never generates audio, stores credentials or verifies a provider. */
final class AiVoiceCatalog {
    record Voice(String id, String name, String language, String description) {}
    record Page(boolean ok, List<Voice> voices, String nextPageToken, String errorCode) {}
    private final ObjectMapper mapper;
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5))
            .followRedirects(HttpClient.Redirect.NEVER).build();
    AiVoiceCatalog(ObjectMapper mapper) { this.mapper=mapper; }

    Page fetch(AiConnectionVerificationService.Candidate c, String pageToken) {
        boolean gemini="TTS_GEMINI".equals(c.capability());
        if(!gemini && !"TTS_ELEVENLABS".equals(c.capability())) return failure("VOICE_LIST_UNAVAILABLE");
        try {
            // ElevenLabs connections use /v1 for models and synthesis; discovery lives at /v2.
            String base=c.baseUrl();
            String path;
            if(gemini) path="/v1beta/voices?page_size=100";
            else {
                if(base.endsWith("/v1")) base=base.substring(0,base.length()-3);
                path="/v2/voices?page_size=100&include_total_count=false";
            }
            if(!pageToken.isEmpty()) path+=(gemini?"&page_token=":"&next_page_token=")
                    +URLEncoder.encode(pageToken,StandardCharsets.UTF_8);
            var request=HttpRequest.newBuilder(URI.create(base+path)).timeout(Duration.ofSeconds(12))
                    .header(gemini?"x-goog-api-key":"xi-api-key",c.apiKey())
                    .header("Accept","application/json").GET().build();
            var pending=http.sendAsync(request,ignored->new LimitedBody());
            HttpResponse<byte[]> response;
            try { response=pending.get(12,TimeUnit.SECONDS); }
            finally { if(!pending.isDone()) pending.cancel(true); }
            if(response.statusCode()<200 || response.statusCode()>=300) return failure(switch(response.statusCode()) {
                case 401,403->"AUTH_FAILED";case 404,405->"VOICE_LIST_UNAVAILABLE";
                case 429->"RATE_LIMITED";default->"PROVIDER_ERROR";
            });
            JsonNode root=mapper.readTree(response.body());
            if(root==null || !root.isObject() || !root.path("voices").isArray()) return failure("PROVIDER_ERROR");
            if(root.path("voices").size()>200) return failure("PROVIDER_ERROR");
            Map<String,Voice> voices=new LinkedHashMap<>();
            for(JsonNode item:root.path("voices")) {
                String id=item.path(gemini?"id":"voice_id").asText("");
                if(!id.matches("[A-Za-z0-9_-]{1,160}") || id.contains(c.apiKey())) continue;
                String name=text(item,gemini?"display_name":"name",c.apiKey(),160);
                if(gemini && name.isEmpty()) name=text(item,"displayName",c.apiKey(),160);
                String language=gemini?text(item,"language_code",c.apiKey(),80):text(item.path("labels"),"language",c.apiKey(),80);
                if(gemini && language.isEmpty()) language=text(item,"languageCode",c.apiKey(),80);
                voices.putIfAbsent(id,new Voice(id,name.isEmpty()?id:name,language,text(item,"description",c.apiKey(),240)));
                if(voices.size()>=200) break;
            }
            String next=root.path("next_page_token").asText("");
            if(gemini && next.isEmpty()) next=root.path("nextPageToken").asText("");
            if(!gemini) {
                if(root.path("has_more").asBoolean(false) && next.isEmpty()) return failure("PROVIDER_ERROR");
                if(!root.path("has_more").asBoolean(false)) next="";
            }
            if(next.length()>2048 || next.chars().anyMatch(Character::isISOControl)
                    || (!next.isEmpty() && (next.contains(c.apiKey()) || next.equals(pageToken)))) return failure("PROVIDER_ERROR");
            return new Page(true,List.copyOf(voices.values()),next,"");
        } catch(TimeoutException|HttpTimeoutException ex) { return failure("TIMEOUT"); }
        catch(InterruptedException ex) { Thread.currentThread().interrupt();return failure("INTERRUPTED"); }
        catch(Exception ex) { return failure("PROVIDER_ERROR"); }
    }
    private static Page failure(String code) { return new Page(false,List.of(),"",code); }
    private static String text(JsonNode node,String field,String key,int max) {
        String value=node.path(field).asText("").strip();
        if(value.contains(key) || value.chars().anyMatch(Character::isISOControl)) return "";
        return value.length()>max?value.substring(0,max):value;
    }
    private static final class LimitedBody implements HttpResponse.BodySubscriber<byte[]> {
        private final CompletableFuture<byte[]> body=new CompletableFuture<>();
        private final ByteArrayOutputStream bytes=new ByteArrayOutputStream();
        private Flow.Subscription subscription;
        public CompletionStage<byte[]> getBody(){return body;}
        public void onSubscribe(Flow.Subscription value){subscription=value;body.whenComplete((b,e)->{if(e!=null)value.cancel();});value.request(1);}
        public void onNext(List<ByteBuffer> buffers){
            if(body.isDone())return;
            for(ByteBuffer buffer:buffers){
                if(buffer.remaining()>2*1024*1024-bytes.size()){
                    subscription.cancel();body.completeExceptionally(new IllegalStateException());return;
                }
                byte[] chunk=new byte[buffer.remaining()];buffer.get(chunk);bytes.writeBytes(chunk);
            }
            subscription.request(1);
        }
        public void onError(Throwable error){body.completeExceptionally(error);}
        public void onComplete(){body.complete(bytes.toByteArray());}
    }
}
