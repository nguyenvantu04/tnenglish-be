package com.example.tnenglish.listening.controller;

import com.example.tnenglish.listening.service.ShadowingAudioQualityService;
import com.example.tnenglish.listening.service.ShadowingCatalogService;
import com.example.tnenglish.listening.service.ShadowingImportService;

import com.example.tnenglish.common.dto.ApiResponse;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;

@RestController
@RequestMapping("/shadowing")
public class ShadowingCatalogController {
    private final ShadowingCatalogService catalog;
    private final ShadowingImportService importer;
    private final ShadowingAudioQualityService audioQuality;

    public ShadowingCatalogController(ShadowingCatalogService catalog, ShadowingImportService importer, ShadowingAudioQualityService audioQuality) {
        this.catalog = catalog;
        this.importer = importer;
        this.audioQuality = audioQuality;
    }

    @GetMapping("/lessons")
    public ApiResponse<?> list(@RequestParam(defaultValue = "") String keyword, @RequestParam(required = false) Long topicId,
            @RequestParam(defaultValue = "0") int page, @RequestParam(defaultValue = "12") int size) {
        return ApiResponse.success("Bài Shadowing đã xuất bản", catalog.list(false, keyword, topicId, page, size));
    }

    @GetMapping("/lessons/{id}")
    public ApiResponse<?> get(@PathVariable long id) {
        return ApiResponse.success("Bài Shadowing", catalog.get(id, false));
    }

    @GetMapping("/topics")
    public ApiResponse<?> topics(@RequestParam(defaultValue = "0") int page, @RequestParam(defaultValue = "50") int size) {
        return ApiResponse.success("Danh mục Shadowing", catalog.publicTopics(page, size));
    }

    @GetMapping("/admin/lessons")
    @PreAuthorize("hasRole('ADMIN')")
    public ApiResponse<?> adminList(@RequestParam(defaultValue = "") String keyword, @RequestParam(required = false) Long topicId,
            @RequestParam(defaultValue = "0") int page, @RequestParam(defaultValue = "20") int size) {
        return ApiResponse.success("Kho bài Shadowing", catalog.list(true, keyword, topicId, page, size));
    }

    @GetMapping("/admin/lessons/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public ApiResponse<?> adminGet(@PathVariable long id) {
        return ApiResponse.success("Biên tập Shadowing", catalog.get(id, true));
    }

    @PostMapping("/admin/lessons")
    @PreAuthorize("hasRole('ADMIN')")
    public ApiResponse<?> create(@RequestBody ShadowingCatalogService.Draft draft, Authentication auth) {
        return ApiResponse.success("Đã tạo bản nháp", catalog.save(null, draft, auth.getName()));
    }

    @PostMapping("/admin/lessons/auto")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<ApiResponse<?>> createAuto(
            @RequestBody ShadowingImportService.AutoImportRequest request, Authentication auth) {
        return ResponseEntity.status(HttpStatus.CREATED).body(ApiResponse.success(
                "Đã nhận link YouTube để xử lý bài Shadowing",
                importer.startYoutubeImport(request, auth.getName())));
    }

    @PostMapping(value = "/admin/lessons/audio", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<ApiResponse<?>> createAudio(
            @RequestParam("file") MultipartFile file,
            @RequestParam String title,
            @RequestParam(required = false) String level,
            @RequestParam(required = false) Long topicId,
            Authentication auth) throws IOException {
        return ResponseEntity.status(HttpStatus.CREATED).body(ApiResponse.success(
                "Đã nhận audio để xử lý bài Shadowing",
                importer.startAudioImport(file, title, level, topicId, auth.getName())));
    }

    @PutMapping("/admin/lessons/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public ApiResponse<?> save(@PathVariable long id, @RequestBody ShadowingCatalogService.Draft draft, Authentication auth) {
        return ApiResponse.success("Đã lưu bản nháp", catalog.save(id, draft, auth.getName()));
    }

    @GetMapping("/admin/lessons/{id}/audio-quality")
    @PreAuthorize("hasRole('ADMIN')")
    public ApiResponse<?> audioQuality(@PathVariable long id) {
        return ApiResponse.success("Báo cáo kiểm định căn âm",audioQuality.report(id));
    }

    @GetMapping("/admin/lessons/{id}/audio-quality/review")
    @PreAuthorize("hasRole('ADMIN')")
    public ApiResponse<?> audioReview(@PathVariable long id) {
        return ApiResponse.success("Trạng thái duyệt căn âm",audioQuality.reviewState(id));
    }

    @PostMapping("/admin/lessons/{id}/audio-quality/approve")
    @PreAuthorize("hasRole('ADMIN')")
    public ApiResponse<?> approveAudio(@PathVariable long id,
            @RequestBody com.example.tnenglish.mediacore.AudioQualityReview.Request request, Authentication auth) {
        return ApiResponse.success("Đã lưu duyệt, chưa xuất bản", audioQuality.approve(id, request, resolveReviewer(auth)));
    }

    private static String resolveReviewer(Authentication auth) {
        if (auth != null && auth.getPrincipal() instanceof org.springframework.security.oauth2.jwt.Jwt jwt) {
            String subject = jwt.getSubject();
            if (subject != null && !subject.isBlank()) {
                return subject;
            }
            String userId = jwt.getClaimAsString("userId");
            if (userId != null && !userId.isBlank()) {
                return userId;
            }
        }
        return auth != null && auth.getName() != null && !auth.getName().isBlank() ? auth.getName() : "admin";
    }

    @PostMapping("/admin/lessons/{id}/audio-quality/preview")
    @PreAuthorize("hasRole('ADMIN')")
    public ApiResponse<?> previewAudioQuality(@PathVariable long id) {
        return ApiResponse.success("Đề xuất căn âm — chưa thay đổi bài học",audioQuality.preview(id));
    }

    @PostMapping("/admin/lessons/{id}/audio-quality/sentences/{number}/preview")
    @PreAuthorize("hasRole('ADMIN')")
    public ApiResponse<?> previewSentenceAudioQuality(@PathVariable long id, @PathVariable int number,
            @RequestBody com.example.tnenglish.mediacore.SentenceAlignmentPreview.Request request) {
        return ApiResponse.success("Đề xuất cho một câu — chưa thay đổi bài học", audioQuality.previewSentence(id, number, request));
    }

    public record Recheck(Long expectedVersion) {}

    @PostMapping("/admin/lessons/{id}/audio-quality/recheck")
    @PreAuthorize("hasRole('ADMIN')")
    public ApiResponse<?> recheckAudioQuality(@PathVariable long id, @RequestBody Recheck request) {
        return ApiResponse.success("Đã kiểm định mốc đang lưu, không sửa nội dung",
                audioQuality.recheck(id,request == null ? null : request.expectedVersion()));
    }

    @PutMapping("/admin/lessons/{id}/status")
    @PreAuthorize("hasRole('ADMIN')")
    public ApiResponse<?> status(@PathVariable long id, @RequestBody ShadowingCatalogService.Status request, Authentication auth) {
        return ApiResponse.success("Đã đổi trạng thái", catalog.status(id, request, auth.getName()));
    }
}
