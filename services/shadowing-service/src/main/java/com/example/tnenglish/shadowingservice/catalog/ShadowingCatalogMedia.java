package com.example.tnenglish.shadowingservice.catalog;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.mediacore.MediaAudioPipeline;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.FileSystemResource;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;

/** Service-owned assets. Normalizes uploaded audio to true CBR MP3 via media-core for exact browser seeking. */
@RestController
@RequestMapping("/shadowing")
public class ShadowingCatalogMedia {
    private static final long MAX_ADMIN_AUDIO_BYTES = 20L * 1024 * 1024;
    private static final long MAX_ADMIN_IMAGE_BYTES = 5L * 1024 * 1024;
    private static final Map<String, String> TYPES = Map.of(
            "audio/mpeg", "mp3",
            "audio/mp3", "mp3",
            "audio/wav", "wav",
            "audio/x-wav", "wav",
            "audio/wave", "wav",
            "audio/mp4", "m4a",
            "audio/x-m4a", "m4a",
            "audio/m4a", "m4a",
            "audio/ogg", "ogg",
            "audio/webm", "webm");
    private static final Map<String, String> IMAGE_TYPES = Map.of(
            "image/png", "png",
            "image/jpeg", "jpg",
            "image/jpg", "jpg",
            "image/webp", "webp");

    private final Path root;
    private final String ffmpegPath;
    private final MediaAudioPipeline pipeline;

    public ShadowingCatalogMedia(
            @Value("${app.shadowing.catalog-media-dir:./uploads/shadowing/catalog}") String root,
            @Value("${app.shadowing.ffmpeg-path:ffmpeg}") String ffmpegPath,
            MediaAudioPipeline pipeline) {
        this.root = Path.of(root).toAbsolutePath().normalize();
        this.ffmpegPath = ffmpegPath;
        this.pipeline = pipeline;
    }

    public Path root() {
        return root;
    }

    public Path lessonDir(long lessonId) throws IOException {
        Path dir = root.resolve("lesson-" + lessonId).normalize();
        if (!dir.startsWith(root)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Mã bài học không hợp lệ");
        }
        Files.createDirectories(dir);
        return dir;
    }

    /** Kiểm tra định dạng/magic bytes và lưu tạm file nguồn cho worker tự động import. */
    public String stageRawAudio(long lessonId, MultipartFile file) throws IOException {
        byte[] bytes = validateAudioBytes(file);
        String verifiedExt = detectMagicExtension(bytes);
        Path dir = lessonDir(lessonId);
        String fileName = "source." + verifiedExt;
        Path target = dir.resolve(fileName).normalize();
        if (!target.startsWith(dir)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Đường dẫn không hợp lệ");
        }
        Files.write(target, bytes, StandardOpenOption.CREATE, StandardOpenOption.TRUNCATE_EXISTING);
        return fileName;
    }

    @PostMapping(value = "/admin/media", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @PreAuthorize("hasRole('ADMIN')")
    public ApiResponse<Map<String, String>> upload(@RequestParam("file") MultipartFile file) throws IOException {
        byte[] bytes = validateAudioBytes(file);
        String verifiedExt = detectMagicExtension(bytes);
        Files.createDirectories(root);
        String id = UUID.randomUUID().toString();
        Path staged = root.resolve("tmp-" + id + "." + verifiedExt);
        Path cbrOutput = root.resolve(id + ".mp3");
        try {
            Files.write(staged, bytes, StandardOpenOption.CREATE_NEW);
            pipeline.encodeToTrueCbrMp3(staged, cbrOutput, ffmpegPath, "normalize shadowing audio");
            return ApiResponse.success("Đã tải audio Shadowing", Map.of("url", "/shadowing/catalog-media/" + cbrOutput.getFileName()));
        } finally {
            Files.deleteIfExists(staged);
        }
    }

    @PostMapping(value = "/admin/thumbnail", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @PreAuthorize("hasRole('ADMIN')")
    public ApiResponse<Map<String, String>> uploadThumbnail(@RequestParam("file") MultipartFile file) throws IOException {
        byte[] bytes = validateImageBytes(file);
        String verifiedExt = detectImageMagicExtension(bytes);
        Files.createDirectories(root);
        String fileName = "thumb-" + UUID.randomUUID() + "." + verifiedExt;
        Path target = root.resolve(fileName).normalize();
        if (!target.startsWith(root)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Đường dẫn không hợp lệ");
        }
        Files.write(target, bytes, StandardOpenOption.CREATE_NEW);
        return ApiResponse.success("Đã tải ảnh bìa Shadowing", Map.of("url", "/shadowing/catalog-media/" + target.getFileName()));
    }

    @GetMapping("/catalog-media/{*file}")
    public ResponseEntity<FileSystemResource> read(@PathVariable String file) throws IOException {
        String relative = file.replaceFirst("^/", "");
        if (relative.isBlank() || relative.contains("..") || relative.contains("\\")
                || !relative.matches("[A-Za-z0-9/_-]+\\.(mp3|wav|m4a|ogg|webm|png|jpg|jpeg|webp)")) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND);
        }
        Path target = root.resolve(relative).normalize();
        if (!target.startsWith(root) || !Files.isRegularFile(target, LinkOption.NOFOLLOW_LINKS)
                || !target.toRealPath().startsWith(root.toRealPath())) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND);
        }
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

    private static byte[] validateAudioBytes(MultipartFile file) throws IOException {
        if (file == null || file.isEmpty() || file.getSize() > MAX_ADMIN_AUDIO_BYTES) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Audio MP3/WAV/M4A/OGG/WebM tối đa 20 MB");
        }
        String ext = resolveExtension(file);
        if (ext == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Định dạng audio không được hỗ trợ");
        }
        byte[] bytes = file.getBytes();
        if (detectMagicExtension(bytes) == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Nội dung file audio không hợp lệ");
        }
        return bytes;
    }

    private static String resolveExtension(MultipartFile file) {
        String rawType = file.getContentType();
        if (rawType != null && !rawType.isBlank()) {
            String normalized = rawType.split(";")[0].trim().toLowerCase(Locale.ROOT);
            String mapped = TYPES.get(normalized);
            if (mapped != null) return mapped;
            if (!"application/octet-stream".equals(normalized)) return null;
        }
        String name = file.getOriginalFilename();
        if (name == null) return null;
        int dot = name.lastIndexOf('.');
        if (dot < 0 || dot == name.length() - 1) return null;
        String ext = name.substring(dot + 1).toLowerCase(Locale.ROOT);
        return switch (ext) {
            case "mp3", "wav", "ogg", "m4a", "webm" -> ext;
            case "mp4" -> "m4a";
            default -> null;
        };
    }

    private static String detectMagicExtension(byte[] bytes) {
        if (bytes == null || bytes.length < 4) return null;
        if (bytes.length >= 12
                && "RIFF".equals(new String(bytes, 0, 4, StandardCharsets.US_ASCII))
                && "WAVE".equals(new String(bytes, 8, 4, StandardCharsets.US_ASCII))) {
            return "wav";
        }
        if ("OggS".equals(new String(bytes, 0, 4, StandardCharsets.US_ASCII))) return "ogg";
        if (bytes.length >= 12 && "ftyp".equals(new String(bytes, 4, 4, StandardCharsets.US_ASCII))) return "m4a";
        if ((bytes[0] & 0xFF) == 0x1A && (bytes[1] & 0xFF) == 0x45
                && (bytes[2] & 0xFF) == 0xDF && (bytes[3] & 0xFF) == 0xA3) {
            return "webm";
        }
        if ((bytes[0] == 'I' && bytes[1] == 'D' && bytes[2] == '3')
                || ((bytes[0] & 0xFF) == 0xFF && (bytes[1] & 0xE0) == 0xE0)) {
            return "mp3";
        }
        return null;
    }

    private static byte[] validateImageBytes(MultipartFile file) throws IOException {
        if (file == null || file.isEmpty() || file.getSize() > MAX_ADMIN_IMAGE_BYTES) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Ảnh bìa phải là PNG, JPG hoặc WebP, tối đa 5 MB");
        }
        if (resolveImageExtension(file) == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Định dạng ảnh bìa chỉ hỗ trợ PNG, JPG hoặc WebP");
        }
        byte[] bytes = file.getBytes();
        if (detectImageMagicExtension(bytes) == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Nội dung file ảnh bìa không hợp lệ");
        }
        return bytes;
    }

    private static String resolveImageExtension(MultipartFile file) {
        String rawType = file.getContentType();
        if (rawType != null && !rawType.isBlank()) {
            String normalized = rawType.split(";")[0].trim().toLowerCase(Locale.ROOT);
            String mapped = IMAGE_TYPES.get(normalized);
            if (mapped != null) return mapped;
            if (!"application/octet-stream".equals(normalized)) return null;
        }
        String name = file.getOriginalFilename();
        if (name == null) return null;
        int dot = name.lastIndexOf('.');
        if (dot < 0 || dot == name.length() - 1) return null;
        String ext = name.substring(dot + 1).toLowerCase(Locale.ROOT);
        return switch (ext) {
            case "png", "webp" -> ext;
            case "jpg", "jpeg" -> "jpg";
            default -> null;
        };
    }

    private static String detectImageMagicExtension(byte[] bytes) {
        if (bytes == null || bytes.length < 12) return null;
        // PNG: 89 50 4E 47 0D 0A 1A 0A
        if ((bytes[0] & 0xFF) == 0x89 && bytes[1] == 'P' && bytes[2] == 'N' && bytes[3] == 'G'
                && (bytes[4] & 0xFF) == 0x0D && (bytes[5] & 0xFF) == 0x0A
                && (bytes[6] & 0xFF) == 0x1A && (bytes[7] & 0xFF) == 0x0A) {
            return "png";
        }
        // JPEG: FF D8 FF
        if ((bytes[0] & 0xFF) == 0xFF && (bytes[1] & 0xFF) == 0xD8 && (bytes[2] & 0xFF) == 0xFF) {
            return "jpg";
        }
        // WebP: RIFF....WEBP
        if ("RIFF".equals(new String(bytes, 0, 4, StandardCharsets.US_ASCII))
                && "WEBP".equals(new String(bytes, 8, 4, StandardCharsets.US_ASCII))) {
            return "webp";
        }
        return null;
    }
}
