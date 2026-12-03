package com.example.tnenglish.literacy.controller;

import com.example.tnenglish.literacy.dto.ReadingModels;
import com.example.tnenglish.literacy.exception.ReadingFailure;
import com.example.tnenglish.literacy.repository.ReadingStore;
import com.example.tnenglish.literacy.service.ReadingAiService;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.common.topics.ModuleTopicController;
import java.util.UUID;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import static com.example.tnenglish.literacy.dto.ReadingModels.*;

@RestController
@RequestMapping("/reading")
public class ReadingController {
    private final ReadingStore store;
    private final ReadingAiService ai;
    public ReadingController(ReadingStore store,ReadingAiService ai){this.store=store;this.ai=ai;}
    private static String user(Jwt jwt){String id=jwt==null?null:jwt.getClaimAsString("userId");if(id==null || id.isBlank() || id.length()>36)throw new ReadingFailure(401,"AUTH_REQUIRED");return id;}
    private static <T>ApiResponse<T> ok(T data){return ApiResponse.success("OK",data);}
    @GetMapping("/categories") Object categories(){return ok(store.categories());}
    @GetMapping("/lessons") Object lessons(@AuthenticationPrincipal Jwt jwt,@RequestParam(defaultValue="") String q,@RequestParam(required=false) String level,@RequestParam(required=false) Long category,@RequestParam(required=false) String status,@RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="12") int size){return ok(store.catalog(user(jwt),false,q,level,category,status,page,size));}
    @GetMapping("/lessons/{id}") Object detail(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id){return ok(store.detail(id,user(jwt)));}
    @PostMapping("/lessons/{id}/attempts") Object start(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id,@RequestHeader("Idempotency-Key") String key,@RequestBody Start body){return ok(store.start(id,user(jwt),key,body));}
    @PostMapping("/lessons/{id}/restart") Object restart(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id,@RequestHeader("Idempotency-Key") String key,@RequestBody Restart body){return ok(store.restart(id,user(jwt),key,body));}
    @GetMapping("/me/attempts/{id}") Object attempt(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id){return ok(store.getAttempt(id,user(jwt)));}
    @GetMapping("/me/attempts/{id}/activity-access") ResponseEntity<Void> activity(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id){store.activity(id,user(jwt));return ResponseEntity.noContent().build();}
    @PutMapping("/me/attempts/{id}/answers") Object answers(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id,@RequestHeader("Idempotency-Key") String key,@RequestBody Answers body){return ok(store.saveAnswers(id,user(jwt),key,body,false));}
    @PostMapping("/me/attempts/{id}/submit") Object submit(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id,@RequestHeader("Idempotency-Key") String key,@RequestBody Answers body){return ok(store.saveAnswers(id,user(jwt),key,body,true));}
    @PostMapping("/me/attempts/{id}/abandon") Object abandon(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id,@RequestHeader("Idempotency-Key") String key,@RequestBody Mutation body){return ok(store.abandon(id,user(jwt),key,body));}
    @GetMapping("/me/attempts/{id}/result") Object result(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id){return ok(store.result(id,user(jwt)));}
    @PostMapping("/me/attempts/{id}/questions/{slotId}/explanation") Object explanation(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id,@PathVariable String slotId,@RequestBody ReadingAiService.Request body){return ok(ai.explain(id,slotId,user(jwt),body));}
    @PutMapping("/me/attempts/{id}/questions/{slotId}/explanation/feedback") Object feedback(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id,@PathVariable String slotId,@RequestBody ReadingAiService.Feedback body){ai.feedback(id,slotId,user(jwt),body);return ok(java.util.Map.of("saved",true));}
    @GetMapping("/me/attempts") Object history(@AuthenticationPrincipal Jwt jwt,@RequestParam(required=false) String status,@RequestParam(required=false) String level,@RequestParam(required=false) String from,@RequestParam(required=false) String to,@RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size){return ok(store.history(user(jwt),status,level,from,to,page,size));}
    @GetMapping("/me/progress") Object progress(@AuthenticationPrincipal Jwt jwt){return ok(store.progress(user(jwt)));}
    @GetMapping("/admin/lessons") @PreAuthorize("hasRole('ADMIN')") Object adminLessons(@AuthenticationPrincipal Jwt jwt,@RequestParam(defaultValue="") String q,@RequestParam(required=false) String level,@RequestParam(required=false) Long category,@RequestParam(required=false) String status,@RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size){return ok(store.catalog(user(jwt),true,q,level,category,status,page,size));}
    @PostMapping("/admin/lessons") @PreAuthorize("hasRole('ADMIN')") Object create(@AuthenticationPrincipal Jwt jwt,@RequestHeader("Idempotency-Key") String key,@RequestBody SaveDraft body){return ok(store.create(user(jwt),key,body));}
    @GetMapping({"/admin/lessons/{id}","/admin/lessons/{id}/draft"}) @PreAuthorize("hasRole('ADMIN')") Object workspace(@PathVariable UUID id){return ok(store.workspace(id));}
    @PostMapping("/admin/lessons/{id}/draft") @PreAuthorize("hasRole('ADMIN')") Object draft(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id,@RequestHeader("Idempotency-Key") String key,@RequestBody Mutation body){return ok(store.ensureDraft(id,user(jwt),key,body));}
    @PutMapping("/admin/lessons/{id}/draft") @PreAuthorize("hasRole('ADMIN')") Object save(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id,@RequestHeader("Idempotency-Key") String key,@RequestBody SaveDraft body){return ok(store.saveDraft(id,user(jwt),key,body));}
    @PostMapping("/admin/lessons/{id}/draft/validate") @PreAuthorize("hasRole('ADMIN')") Object validate(@PathVariable UUID id){return ok(store.validate(id));}
    @PostMapping("/admin/preview-grade") @PreAuthorize("hasRole('ADMIN')") Object preview(@RequestBody Preview body){return ok(store.preview(body));}
    @PostMapping("/admin/lessons/{id}/{action:publish|archive|restore|block-access|unblock-access}") @PreAuthorize("hasRole('ADMIN')") Object mutate(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id,@PathVariable String action,@RequestHeader("Idempotency-Key") String key,@RequestBody Mutation body){String operation=switch(action){case "block-access"->"BLOCK";case "unblock-access"->"UNBLOCK";default->action.toUpperCase(java.util.Locale.ROOT);};return ok(store.adminMutation(id,user(jwt),operation,key,body));}
    @GetMapping("/admin/lessons/{id}/versions") @PreAuthorize("hasRole('ADMIN')") Object versions(@PathVariable UUID id){return ok(store.versions(id));}
}
