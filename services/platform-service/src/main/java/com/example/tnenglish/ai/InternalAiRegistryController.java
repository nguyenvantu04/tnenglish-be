package com.example.tnenglish.ai;

import com.example.tnenglish.common.ai.AiConnectionRegistry;
import com.example.tnenglish.common.ai.AiRegistryClient;
import org.springframework.core.env.Environment;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.Map;
import java.util.Set;

/** Direct service-port only. Per-module credentials cannot resolve another module's secrets. */
@RestController
@RequestMapping("/internal/ai-registry")
public class InternalAiRegistryController {
    private static final Set<String> MODULES=Set.of("reading","writing","vocabulary","dictation","shadowing","speaking");
    private final AiConnectionRegistry registry;
    private final Environment environment;
    private final org.springframework.jdbc.core.JdbcTemplate jdbc;
    private final AiVoicePolicyService voices;
    public InternalAiRegistryController(AiConnectionRegistry registry,Environment environment,org.springframework.jdbc.core.JdbcTemplate jdbc, AiVoicePolicyService voices) {
        this.registry=registry; this.environment=environment; this.jdbc=jdbc; this.voices=voices;
    }
    @org.springframework.beans.factory.annotation.Autowired
    private AiAllowanceService allowances;
    @PostMapping("/{module}/allowance")
    public ResponseEntity<com.example.tnenglish.common.ai.AiAllowance.Decision> allowance(@PathVariable String module,
            @RequestHeader(value="X-Ai-Service-Token",required=false) String token,
            @RequestBody com.example.tnenglish.common.ai.AiAllowance.Request request) {
        authorize(module,token);
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(allowances.decision(module,request));
    }
    @PostMapping("/{module}/allowance-baseline")
    public ResponseEntity<Void> allowanceBaseline(@PathVariable String module,
            @RequestHeader(value="X-Ai-Service-Token",required=false) String token,
            @RequestBody com.example.tnenglish.common.ai.AiAllowance.Request request) {
        authorize(module,token); allowances.baseline(module,request);
        return ResponseEntity.noContent().cacheControl(CacheControl.noStore()).build();
    }
    @PostMapping("/{module}/voice-policy")
    public ResponseEntity<com.example.tnenglish.common.ai.AiVoicePolicy> voicePolicy(@PathVariable String module,
            @RequestHeader(value="X-Ai-Service-Token",required=false) String presented,
            @RequestBody Map<String,String> request) {
        authorize(module,presented);
        if(!"speaking".equals(module) || request.size()!=1) throw new ResponseStatusException(HttpStatus.FORBIDDEN);
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(voices.effective(request.get("task")));
    }
    @PostMapping("/{module}/voice-sample")
    public ResponseEntity<byte[]> voiceSample(@PathVariable String module,
            @RequestHeader(value="X-Ai-Service-Token",required=false) String presented,
            @RequestBody Map<String,String> request) {
        authorize(module,presented);
        if(!"speaking".equals(module) || request.size()!=2) throw new ResponseStatusException(HttpStatus.FORBIDDEN);
        var sample=voices.learnerSample(request.get("task"),request.get("voice"));
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).contentType(org.springframework.http.MediaType.parseMediaType(sample.mime())).body(sample.audio());
    }
    @PostMapping("/{module}/resolve")
    public ResponseEntity<AiRegistryClient.Snapshot> resolve(@PathVariable String module,
            @RequestHeader(value="X-Ai-Service-Token",required=false) String presented,
            @RequestBody Map<String,String> versions) {
        authorize(module,presented);
        if(versions.size()>AiConnectionRegistry.TASKS.size() || versions.entrySet().stream().anyMatch(e->
                !AiConnectionRegistry.TASKS.contains(e.getKey()) || !e.getKey().startsWith(module+".")
                        || e.getValue()==null || e.getValue().length()>36))
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST);
        if(!registry.enabled() && versions.values().stream().anyMatch(v->!v.isBlank()))
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,"AI_REGISTRY_UNAVAILABLE");
        return ResponseEntity.ok().cacheControl(CacheControl.noStore())
                .header("Pragma","no-cache")
                .body(new AiRegistryClient.Snapshot(registry.enabled(),registry.moduleSnapshot(module,versions)));
    }
    @PostMapping("/{module}/telemetry")
    public ResponseEntity<Void> telemetry(@PathVariable String module,
            @RequestHeader(value="X-Ai-Service-Token",required=false) String presented,
            @RequestBody AiRegistryClient.Telemetry payload) {
        authorize(module,presented);
        if(payload==null || payload.heartbeats()==null || payload.calls()==null || payload.started()==null
                || payload.heartbeats().size()>13 || payload.calls().size()>100 || payload.dropped()<0)
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST);
        try { java.util.UUID.fromString(payload.instance()); }
        catch(RuntimeException ex) { throw new ResponseStatusException(HttpStatus.BAD_REQUEST); }
        for(var h:payload.heartbeats()) {
            validateTask(module,h.task(),h.connectionId());
            if(!Set.of("MODULE","SHARED","UNRESOLVED").contains(h.source())) throw new ResponseStatusException(HttpStatus.BAD_REQUEST);
        }
        for(var c:payload.calls()) {
            validateTask(module,c.task(),c.connectionId());
            if(c.at()==null || c.latency()<0 || c.latency()>86400000 || c.outcome()==null
                    || !Set.of("SUCCESS","TIMEOUT","RATE_LIMITED","PROVIDER_ERROR","INVALID_RESPONSE","PAYLOAD_TOO_LARGE","AUTH_FAILED","UNAVAILABLE").contains(c.outcome()))
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST);
        }
        for(var h:payload.heartbeats()) {
            int changed=jdbc.update("UPDATE tnenglish.dbo.ai_runtime_heartbeats SET registry_enabled=?,source=?,connection_id=CONVERT(uniqueidentifier,?),last_seen_at=SYSUTCDATETIME(),dropped_events=? WHERE instance_id=CONVERT(uniqueidentifier,?) AND task=?",
                    h.registryEnabled(),h.source(),h.connectionId(),payload.dropped(),payload.instance(),h.task());
            if(changed==0) jdbc.update("INSERT tnenglish.dbo.ai_runtime_heartbeats(instance_id,task,registry_enabled,source,connection_id,started_at,last_seen_at,dropped_events) VALUES(CONVERT(uniqueidentifier,?),?,?,?,CONVERT(uniqueidentifier,?),?,SYSUTCDATETIME(),?)",
                    payload.instance(),h.task(),h.registryEnabled(),h.source(),h.connectionId(),java.time.LocalDateTime.ofInstant(payload.started(),java.time.ZoneOffset.UTC),payload.dropped());
        }
        jdbc.batchUpdate("INSERT tnenglish.dbo.ai_call_events(instance_id,task,connection_id,outcome,latency_ms,occurred_at) VALUES(CONVERT(uniqueidentifier,?),?,CONVERT(uniqueidentifier,?),?,?,?)",
                payload.calls().stream().map(c->new Object[]{payload.instance(),c.task(),c.connectionId(),c.outcome(),c.latency(),java.time.LocalDateTime.ofInstant(c.at(),java.time.ZoneOffset.UTC)}).toList());
        return ResponseEntity.noContent().cacheControl(CacheControl.noStore()).build();
    }
    private void validateTask(String module,String task,String id) {
        if(task==null || !com.example.tnenglish.common.ai.AiCapabilities.TEXT_TASKS.contains(task) || !task.startsWith(module+"."))
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST);
        if(id!=null) try { java.util.UUID.fromString(id); }
        catch(RuntimeException ex) { throw new ResponseStatusException(HttpStatus.BAD_REQUEST); }
    }
    private void authorize(String module,String presented) {
        if(!MODULES.contains(module)) throw new ResponseStatusException(HttpStatus.FORBIDDEN);
        String expected=environment.getProperty("app.ai-registry.service-tokens."+module,"");
        if(expected.isBlank() || presented==null || presented.length()>512
                || !MessageDigest.isEqual(expected.getBytes(StandardCharsets.UTF_8),presented.getBytes(StandardCharsets.UTF_8)))
            throw new ResponseStatusException(HttpStatus.FORBIDDEN);
    }
}
