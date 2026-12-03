package com.example.tnenglish.authservice.controller;

import com.example.tnenglish.authservice.dto.request.BatchUserRequest;
import com.example.tnenglish.authservice.dto.response.InternalUserStats;
import com.example.tnenglish.authservice.dto.response.InternalUserSummary;
import com.example.tnenglish.authservice.enums.PremiumPackage;
import com.example.tnenglish.authservice.service.InternalUserService;
import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.common.security.AccountAccessStateProvider;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

/**
 * Internal API — CHỈ cho service trong hệ thống (api) gọi, bảo vệ bằng filter
 * kiểm header X-Internal-Token (đăng ký trong SecurityConfig, đứng trước authorize).
 */
@RestController
@RequestMapping("/internal/users")
@RequiredArgsConstructor
@FieldDefaults(makeFinal = true, level = AccessLevel.PRIVATE)
public class InternalUserController {

    InternalUserService internalUserService;
    AccountAccessStateProvider accountAccessStates;

    @GetMapping("/{id}/access-state")
    public ResponseEntity<AccountAccessStateProvider.AccountAccessState> getAccessState(@PathVariable String id) {
        var state = accountAccessStates.find(id);
        return state == null ? ResponseEntity.notFound().build()
                : ResponseEntity.ok().header("Cache-Control", "no-store").body(state);
    }

    @GetMapping("/{id}/summary")
    public ResponseEntity<ApiResponse<InternalUserSummary>> getSummary(@PathVariable String id) {
        return ResponseEntity.ok(ApiResponse.success("OK", internalUserService.getSummary(id)));
    }

    @PostMapping("/batch")
    public ResponseEntity<ApiResponse<List<InternalUserSummary>>> getBatch(
            @RequestBody BatchUserRequest request) {
        return ResponseEntity.ok(ApiResponse.success("OK", internalUserService.getBatch(request.ids())));
    }

    @PostMapping("/{id}/premium/grant")
    public ResponseEntity<ApiResponse<InternalUserSummary>> grantPremium(
            @PathVariable String id, @RequestBody PremiumGrantBody body) {
        return ResponseEntity.ok(ApiResponse.success("OK",
                internalUserService.grantPremium(id, body.packageType(), body.grantKey())));
    }

    @PostMapping("/{id}/deactivate")
    public ResponseEntity<ApiResponse<Void>> deactivate(@PathVariable String id) {
        internalUserService.deactivateUser(id);
        return ResponseEntity.ok(ApiResponse.success("OK"));
    }

    @PostMapping("/{id}/reactivate")
    public ResponseEntity<ApiResponse<InternalUserSummary>> reactivate(@PathVariable String id) {
        return ResponseEntity.ok(ApiResponse.success("OK", internalUserService.reactivateUser(id)));
    }

    @GetMapping("/stats")
    public ResponseEntity<ApiResponse<InternalUserStats>> getStats() {
        return ResponseEntity.ok(ApiResponse.success("OK", internalUserService.getStats()));
    }

    public record PremiumGrantBody(PremiumPackage packageType, String grantKey) {
    }
}
