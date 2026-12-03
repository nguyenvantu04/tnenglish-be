package com.example.tnenglish.literacy.controller;

import com.example.tnenglish.literacy.exception.WritingFailure;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.literacy.service.WritingTaskTypes;
import com.example.tnenglish.literacy.service.WritingTaskTypes.SaveType;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;
import java.util.UUID;

@RestController
@RequestMapping("/writing")
public class WritingTaskTypesController {
    private final WritingTaskTypes types;
    public WritingTaskTypesController(WritingTaskTypes types) { this.types = types; }
    private static String user(Jwt jwt) {
        String id = jwt == null ? null : jwt.getClaimAsString("userId");
        try { UUID.fromString(id); return id; }
        catch (Exception e) { throw new WritingFailure(401, "AUTH_REQUIRED"); }
    }
    private static <T> ResponseEntity<ApiResponse<T>> ok(T data) {
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(ApiResponse.success("OK", data));
    }
    // Include inactive labels for existing lessons and history; they do not hide published lessons.
    @GetMapping("/task-types") Object list() { return ok(types.all()); }
    @GetMapping("/admin/task-types") @PreAuthorize("hasRole('ADMIN')") Object admin() { return ok(types.all()); }
    @PostMapping("/admin/task-types") @PreAuthorize("hasRole('ADMIN')")
    Object create(@AuthenticationPrincipal Jwt jwt, @RequestHeader("Idempotency-Key") String key, @RequestBody SaveType body) {
        return ok(types.save(null, user(jwt), key, body));
    }
    @PutMapping("/admin/task-types/{id}") @PreAuthorize("hasRole('ADMIN')")
    Object update(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @RequestHeader("Idempotency-Key") String key, @RequestBody SaveType body) {
        return ok(types.save(id, user(jwt), key, body));
    }
}
