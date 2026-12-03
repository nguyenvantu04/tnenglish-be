package com.example.tnenglish.listening.controller;

import com.example.tnenglish.common.audio.SharedPracticeContent;
import com.example.tnenglish.common.dto.ApiResponse;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/shadowing/admin/lessons/{id}/shared-content")
@PreAuthorize("hasRole('ADMIN')")
public class ShadowingSharedPracticeController {
    private final SharedPracticeContent content;
    public ShadowingSharedPracticeController(@org.springframework.beans.factory.annotation.Qualifier("shadowingSharedPracticeContent") SharedPracticeContent content) { this.content = content; }
    @ExceptionHandler(org.springframework.web.server.ResponseStatusException.class)
    public org.springframework.http.ResponseEntity<ApiResponse<Void>> expectedFailure(org.springframework.web.server.ResponseStatusException error) {
        return org.springframework.http.ResponseEntity.status(error.getStatusCode()).body(ApiResponse.error(error.getReason(), error.getStatusCode().value()));
    }
    @GetMapping
    public ApiResponse<?> state(@PathVariable long id) {
        return ApiResponse.success("Phiên bản nội dung dùng chung", content.state("shadowing", id));
    }
    @PostMapping
    public ApiResponse<?> share(@PathVariable long id, @RequestBody SharedPracticeContent.Request request, Authentication auth) {
        String actor = auth.getPrincipal() instanceof org.springframework.security.oauth2.jwt.Jwt jwt ? jwt.getSubject() : auth.getName();
        return ApiResponse.success("Đã chuẩn bị bản nháp luyện tập, chưa xuất bản", content.share("shadowing", id, request, actor));
    }
}
