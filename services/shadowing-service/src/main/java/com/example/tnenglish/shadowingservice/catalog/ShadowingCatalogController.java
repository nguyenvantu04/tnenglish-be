package com.example.tnenglish.shadowingservice.catalog;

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

    public ShadowingCatalogController(ShadowingCatalogService catalog, ShadowingImportService importer) {
        this.catalog = catalog;
        this.importer = importer;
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

    @PutMapping("/admin/lessons/{id}/status")
    @PreAuthorize("hasRole('ADMIN')")
    public ApiResponse<?> status(@PathVariable long id, @RequestBody ShadowingCatalogService.Status request, Authentication auth) {
        return ApiResponse.success("Đã đổi trạng thái", catalog.status(id, request, auth.getName()));
    }
}
