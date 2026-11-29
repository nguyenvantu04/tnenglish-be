package com.example.tnenglish.ai;

import com.example.tnenglish.common.ai.AiConnectionRegistry;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.http.HttpStatus;
import java.util.*;

@RestController
@RequestMapping("/admin/ai-connections")
@PreAuthorize("hasRole('ADMIN')")
public class AdminAiConnectionsController {
    private final AiConnectionRegistry registry;
    private final AiConnectionVerificationService verification;
    private final AiMonitoringQueryService monitoring;
    public AdminAiConnectionsController(AiConnectionRegistry registry, AiConnectionVerificationService verification, AiMonitoringQueryService monitoring) {
        this.registry=registry;
        this.verification=verification;
        this.monitoring=monitoring;
    }
    @GetMapping("/monitoring")
    public AiMonitoringQueryService.Snapshot monitoring(@RequestParam(defaultValue="24") int hours,
            @RequestParam(defaultValue="") String task, @RequestParam(defaultValue="") String connection) {
        return monitoring.snapshot(hours,task,connection);
    }
    public record CreateRequest(String name, String baseUrl, String model, String apiKey, String verificationToken,
                                String capability, String region, String voice, String apiSecret, String agentName) {
        @Override public String toString() { return "CreateRequest[credentials=REDACTED]"; }
    }
    public record BindingPatch(String connectionId, long expectedRevision) {}
    @PostMapping("/fetch-models")
    public AiConnectionVerificationService.Models models(@RequestBody AiConnectionVerificationService.Candidate request) {
        return verification.models(request);
    }
    @PostMapping("/fetch-voices")
    public org.springframework.http.ResponseEntity<AiVoiceCatalog.Page> voices(
            @RequestBody AiConnectionVerificationService.VoiceRequest request) {
        return org.springframework.http.ResponseEntity.ok().cacheControl(org.springframework.http.CacheControl.noStore())
                .body(verification.voices(request));
    }
    @PostMapping("/test-connection")
    public AiConnectionVerificationService.Probe probe(@RequestBody AiConnectionVerificationService.Candidate request, Authentication auth) {
        return verification.probe(request, auth.getName());
    }
    @PostMapping("/{id}/test-connection")
    public AiConnectionVerificationService.SavedProbe probeSaved(@PathVariable String id) {
        try { return verification.probeSaved(registry.connectionForProbe(id)); }
        catch (ResponseStatusException ex) { throw ex; }
        catch (RuntimeException ex) { throw unavailable(); }
    }
    @GetMapping public Map<String,Object> list() {
        try { return Map.of("connections",registry.connections(),"bindings",registry.bindings(),"enabled",registry.enabled(),
                "taskCapabilities",com.example.tnenglish.common.ai.AiCapabilities.TASK_TYPES); }
        catch (RuntimeException ex) { throw unavailable(); }
    }
    @PostMapping public AiConnectionRegistry.View create(@RequestBody CreateRequest request,Authentication auth) {
        if (request == null) throw new ResponseStatusException(HttpStatus.BAD_REQUEST,"AI_REGISTRY_INVALID");
        var candidate = verification.requireVerified(new AiConnectionVerificationService.Candidate(request.baseUrl(), request.apiKey(), request.model(),
                request.capability(),request.region(),request.voice(),request.apiSecret(),request.agentName()),
                request.verificationToken(), auth.getName());
        try {
            var result = registry.create(new AiConnectionRegistry.Create(request.name(), candidate.baseUrl(), candidate.model(), candidate.apiKey(),
                    candidate.capability(),candidate.region(),candidate.voice(),candidate.apiSecret(),candidate.agentName()), auth.getName());
            verification.consume(request.verificationToken(), auth.getName());
            return result;
        }
        catch (ResponseStatusException ex) { throw ex; }
        catch (RuntimeException ex) { throw unavailable(); }
    }
    @PutMapping("/bindings/{task}") public Map<String,Boolean> bind(@PathVariable String task,@RequestBody BindingPatch request,Authentication auth) {
        if (request==null) throw new ResponseStatusException(HttpStatus.BAD_REQUEST,"AI_REGISTRY_INVALID");
        try { registry.bind(task,request.connectionId(),request.expectedRevision(),auth.getName()); return Map.of("staged",true); }
        catch (ResponseStatusException ex) { throw ex; }
        catch (RuntimeException ex) { throw unavailable(); }
    }
    @ExceptionHandler(ResponseStatusException.class)
    public org.springframework.http.ResponseEntity<Map<String,String>> registryFailure(ResponseStatusException ex) {
        return org.springframework.http.ResponseEntity.status(ex.getStatusCode()).body(Map.of("code",ex.getReason()==null?"AI_REGISTRY_UNAVAILABLE":ex.getReason()));
    }
    private static ResponseStatusException unavailable() { return new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,"AI_REGISTRY_UNAVAILABLE"); }
}
