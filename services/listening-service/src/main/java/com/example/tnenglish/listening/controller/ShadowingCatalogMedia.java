package com.example.tnenglish.listening.controller;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.listening.storage.ShadowingCatalogStorage;
import org.springframework.core.io.FileSystemResource;
import org.springframework.http.CacheControl;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.nio.file.Path;
import java.util.Locale;
import java.util.Map;

/** HTTP contract for service-owned catalog assets. Storage is shared with the import worker. */
@RestController
@RequestMapping("/shadowing")
public class ShadowingCatalogMedia {
    private final ShadowingCatalogStorage storage;

    public ShadowingCatalogMedia(ShadowingCatalogStorage storage) {
        this.storage = storage;
    }

    @PostMapping(value = "/admin/media", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @PreAuthorize("hasRole('ADMIN')")
    public ApiResponse<Map<String, String>> upload(@RequestParam("file") MultipartFile file) throws IOException {
        String fileName = storage.storeAudio(file);
        return ApiResponse.success("Đã tải audio Shadowing", Map.of("url", "/shadowing/catalog-media/" + fileName));
    }

    @PostMapping(value = "/admin/thumbnail", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @PreAuthorize("hasRole('ADMIN')")
    public ApiResponse<Map<String, String>> uploadThumbnail(@RequestParam("file") MultipartFile file) throws IOException {
        String fileName = storage.storeThumbnail(file);
        return ApiResponse.success("Đã tải ảnh bìa Shadowing", Map.of("url", "/shadowing/catalog-media/" + fileName));
    }

    @GetMapping("/catalog-media/{*file}")
    public ResponseEntity<FileSystemResource> read(@PathVariable String file) throws IOException {
        Path target = storage.resolve(file);
        String name = target.getFileName().toString().toLowerCase(Locale.ROOT);
        String type = name.endsWith(".mp3") ? "audio/mpeg"
                : name.endsWith(".wav") ? "audio/wav"
                : name.endsWith(".m4a") ? "audio/mp4"
                : name.endsWith(".ogg") ? "audio/ogg"
                : name.endsWith(".webm") ? "audio/webm"
                : name.endsWith(".png") ? "image/png"
                : name.endsWith(".webp") ? "image/webp" : "image/jpeg";
        return ResponseEntity.ok()
                .header("X-Content-Type-Options", "nosniff")
                .header("Referrer-Policy", "no-referrer")
                .cacheControl(CacheControl.noStore())
                .contentType(MediaType.parseMediaType(type))
                .body(new FileSystemResource(target));
    }
}
