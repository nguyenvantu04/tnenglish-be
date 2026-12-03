package com.example.tnenglish.literacy.controller;

import com.example.tnenglish.literacy.dto.WritingModels;
import com.example.tnenglish.literacy.exception.WritingFailure;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.common.topics.ModuleTopicController;
import com.example.tnenglish.literacy.service.WritingCatalog;
import com.example.tnenglish.literacy.repository.WritingDb;
import com.example.tnenglish.literacy.service.WritingWorkspace;
import org.springframework.http.*;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;
import java.util.*;
import static com.example.tnenglish.literacy.dto.WritingModels.*;

@RestController
@RequestMapping("/writing")
public class WritingController {
    private final WritingCatalog catalog;private final WritingWorkspace works;private final WritingDb db;
    public WritingController(WritingCatalog catalog,WritingWorkspace works,WritingDb db){this.catalog=catalog;this.works=works;this.db=db;}
    private static String user(Jwt jwt){String id=jwt==null?null:jwt.getClaimAsString("userId");try{UUID.fromString(id);return id;}catch(Exception e){throw new WritingFailure(401,"AUTH_REQUIRED");}}
    private static <T>ResponseEntity<ApiResponse<T>> ok(T data){return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(ApiResponse.success("OK",data));}
    @GetMapping("/options") Object options(@AuthenticationPrincipal Jwt jwt){return ok(works.options(user(jwt)));}
    @GetMapping("/categories") Object categories(){return ok(catalog.topics.all().stream().filter(t->t.active()).toList());}
    @GetMapping("/lessons") Object lessons(@AuthenticationPrincipal Jwt jwt,@RequestParam(defaultValue="") String q,@RequestParam(required=false) String level,@RequestParam(required=false) String type,@RequestParam(required=false) Long category,@RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="12") int size){return ok(catalog.catalog(user(jwt),q,level,type,category,page,size));}
    @GetMapping("/lessons/{id}") Object lesson(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id){return ok(catalog.detail(id,user(jwt)));}
    @PostMapping("/lessons/{id}/works") Object start(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id,@RequestHeader("Idempotency-Key") String key,@RequestBody Start body){return ok(works.start(id,user(jwt),key,body));}
    @PostMapping("/lessons/{id}/restart") Object restart(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id,@RequestHeader("Idempotency-Key") String key,@RequestBody Restart body){return ok(works.restart(id,user(jwt),key,body));}
    @GetMapping("/me/works") Object history(@AuthenticationPrincipal Jwt jwt,@RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size,@RequestParam(defaultValue="") String state){return ok(works.history(user(jwt),page,size,state));}
    @GetMapping("/me/works/{id}") Object work(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id){return ok(works.get(id,user(jwt)));}
    @PutMapping("/me/works/{id}/draft") Object save(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id,@RequestHeader("Idempotency-Key") String key,@RequestBody Draft body){return ok(works.save(id,user(jwt),key,body));}
    @PostMapping("/me/works/{id}/submit") ResponseEntity<?> submit(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id,@RequestHeader("Idempotency-Key") String key,@RequestBody Draft body){return ResponseEntity.accepted().cacheControl(CacheControl.noStore()).body(ApiResponse.success("OK",works.submit(id,user(jwt),key,body)));}
    @PostMapping("/me/works/{id}/revise") Object revise(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id,@RequestHeader("Idempotency-Key") String key,@RequestBody Mutation body){return ok(works.revise(id,user(jwt),key,body));}
    @GetMapping("/me/works/{id}/submissions/{sid}") Object submission(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id,@PathVariable UUID sid){return ok(works.submission(id,sid,user(jwt)));}
    @PostMapping("/me/works/{id}/submissions/{sid}/retry") Object retry(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id,@PathVariable UUID sid,@RequestHeader("Idempotency-Key") String key,@RequestBody Mutation body){return ok(works.retry(id,sid,user(jwt),key,body));}
    @GetMapping("/me/activity-contexts/{edit}/access") ResponseEntity<Void> activity(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID edit){works.activity(edit,user(jwt));return ResponseEntity.noContent().cacheControl(CacheControl.noStore()).build();}
    @GetMapping("/me/works/{id}/export") ResponseEntity<String> export(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id){return ResponseEntity.ok().cacheControl(CacheControl.noStore()).header("Content-Disposition","attachment; filename=writing.txt").contentType(new MediaType("text","plain",java.nio.charset.StandardCharsets.UTF_8)).body(WritingDb.text(works.owned(id,user(jwt)),"draft_text"));}
    @GetMapping("/me/progress") Object progress(@AuthenticationPrincipal Jwt jwt){return ok(works.progress(user(jwt)));}
    @GetMapping("/admin/lessons") @PreAuthorize("hasRole('ADMIN')") Object adminList(@RequestParam(defaultValue="") String q,@RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size,@RequestParam(defaultValue="") String level,@RequestParam(defaultValue="") String type,@RequestParam(defaultValue="") String state){return ok(catalog.adminList(q,page,size,level,type,state));}
    @GetMapping("/admin/lessons/{id}") @PreAuthorize("hasRole('ADMIN')") Object admin(@PathVariable UUID id){return ok(catalog.workspace(id));}
    @PostMapping("/admin/lessons") @PreAuthorize("hasRole('ADMIN')") Object create(@AuthenticationPrincipal Jwt jwt,@RequestHeader("Idempotency-Key") String key,@RequestBody SaveDocument body){return ok(catalog.create(user(jwt),key,body));}
    @PutMapping("/admin/lessons/{id}/draft") @PreAuthorize("hasRole('ADMIN')") Object saveDocument(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id,@RequestHeader("Idempotency-Key") String key,@RequestBody SaveDocument body){return ok(catalog.save(id,user(jwt),key,body));}
    @PostMapping("/admin/lessons/{id}/draft/validate") @PreAuthorize("hasRole('ADMIN')") Object validate(@PathVariable UUID id){catalog.validate(catalog.workspace(id).document(),true);return ok(Map.of("valid",true));}
    @PostMapping("/admin/lessons/{id}/{action:publish|archive|restore|block-access|unblock-access}") @PreAuthorize("hasRole('ADMIN')") Object mutate(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id,@PathVariable String action,@RequestHeader("Idempotency-Key") String key,@RequestBody Mutation body){return ok(catalog.mutate(id,user(jwt),key,action,body));}
    @GetMapping("/admin/lessons/{id}/versions") @PreAuthorize("hasRole('ADMIN')") Object versions(@PathVariable UUID id){return ok(catalog.versions(id));}
    @GetMapping("/admin/operations/summary") @PreAuthorize("hasRole('ADMIN')") Object operations(){return ok(db.jdbc.queryForList("SELECT state,usage_state,COUNT_BIG(*) AS count,SUM(input_tokens) AS inputTokens,SUM(output_tokens) AS outputTokens FROM writing.writing_evaluations GROUP BY state,usage_state"));}
}
