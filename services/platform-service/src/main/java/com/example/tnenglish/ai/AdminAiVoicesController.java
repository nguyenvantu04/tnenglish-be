package com.example.tnenglish.ai;

import org.springframework.http.*;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/admin/ai-voices")
@PreAuthorize("hasRole('ADMIN')")
public class AdminAiVoicesController {
    private final AiVoicePolicyService voices;
    public AdminAiVoicesController(AiVoicePolicyService voices){this.voices=voices;}
    public record CatalogRequest(String connectionId,String pageToken) {}
    public record PreviewRequest(String connectionId,String voice,boolean generate) {}
    @GetMapping("/{task}") public ResponseEntity<AiVoicePolicyService.Editor> editor(@PathVariable String task){
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(voices.editor(task));
    }
    @PutMapping("/{task}") public ResponseEntity<com.example.tnenglish.common.ai.AiVoicePolicy> save(
            @PathVariable String task,@RequestBody AiVoicePolicyService.Save request,Authentication auth){
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(voices.save(task,request,auth.getName()));
    }
    @PostMapping("/{task}/catalog") public ResponseEntity<AiVoiceCatalog.Page> catalog(@PathVariable String task,@RequestBody CatalogRequest r){
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(voices.catalog(task,r.connectionId(),r.pageToken()));
    }
    @PostMapping("/{task}/preview") public ResponseEntity<byte[]> preview(@PathVariable String task,@RequestBody PreviewRequest r){
        var sample=voices.preview(task,r.connectionId(),r.voice(),r.generate());
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).contentType(MediaType.parseMediaType(sample.mime())).body(sample.audio());
    }
}
