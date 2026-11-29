package com.example.tnenglish.shadowingservice.storage;

import jakarta.annotation.PostConstruct;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardOpenOption;
import com.example.tnenglish.shadowingservice.service.RecordingAudioInspector;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;
import java.util.regex.Pattern;

/**
 * Lưu trữ file ghi âm shadowing trong thư mục RIÊNG của service
 * (${app.shadowing.upload-dir} = .../uploads/shadowing) — không dùng chung
 * layout với api. File được serve qua {@code GET /shadowing/audio/{fileName}}.
 *
 * <p>Tên file là UUID + đuôi gốc nên không đoán được — tương đương capability
 * token, giống cách api đang expose /uploads/**.
 */
@Component
@Slf4j
public class ShadowingFileStorage {

    /** Tên file hợp lệ: chỉ chữ/số/dấu chấm/gạch dưới/gạch ngang — chặn path traversal. */
    private static final Pattern SAFE_FILE_NAME = Pattern.compile("^[A-Za-z0-9._-]+$");

    private final Path rootDir;
    private final Set<String> allowedTypes;

    public ShadowingFileStorage(
            @Value("${app.shadowing.upload-dir:./uploads/shadowing}") String uploadDir,
            @Value("${app.shadowing.allowed-audio-types}") String allowedTypesStr) {
        this.rootDir = Paths.get(uploadDir).toAbsolutePath().normalize();
        this.allowedTypes = Set.of(allowedTypesStr.split(","));
    }

    @PostConstruct
    void init() {
        try {
            Files.createDirectories(rootDir);
        } catch (IOException e) {
            throw new IllegalStateException("Không thể tạo thư mục lưu ghi âm shadowing: " + rootDir, e);
        }
    }

    /**
     * Lưu bản ghi gốc. Content-Type được normalize (bỏ tham số {@code ;codecs=...}
     * mà MediaRecorder gắn kèm, ví dụ {@code audio/webm;codecs=opus}) trước khi
     * đối chiếu danh sách cho phép.
     *
     * @return tên file đã lưu (UUID + đuôi gốc).
     */
    public StoredAudio store(MultipartFile file) {
        if (file == null || file.isEmpty() || file.getSize() > RecordingAudioInspector.MAX_BYTES) {
            throw new IllegalArgumentException("File ghi âm phải có dữ liệu và không vượt quá 20 MB");
        }
        String normalizedType = normalizeContentType(file.getContentType());
        if (normalizedType == null || !allowedTypes.contains(normalizedType)) {
            throw new IllegalArgumentException("Định dạng âm thanh không được hỗ trợ: " + normalizedType);
        }

        String ext = extensionOf(normalizedType, file.getOriginalFilename());
        String storedName = UUID.randomUUID() + ext;
        Path target = rootDir.resolve(storedName);
        boolean retained = false;
        try {
            try (var input = file.getInputStream(); var output = Files.newOutputStream(target, StandardOpenOption.CREATE_NEW)) {
                byte[] buffer = new byte[65536];
                long total = 0;
                int n;
                while ((n = input.read(buffer)) != -1) {
                    total += n;
                    if (total > RecordingAudioInspector.MAX_BYTES)
                        throw new IllegalArgumentException("File ghi âm vượt quá 20 MB");
                    output.write(buffer, 0, n);
                }
                if (total == 0) throw new IllegalArgumentException("File ghi âm trống");
            }
            retained = true;
            return new StoredAudio(storedName, normalizedType);
        } catch (IOException e) {
            log.error("Lưu file ghi âm thất bại");
            throw new IllegalStateException("Không thể lưu file ghi âm", e);
        } finally {
            if (!retained) delete(storedName);
        }
    }

    /** Đường dẫn tuyệt đối của file đã lưu (để ffmpeg/AI đọc) — chỉ nhận tên an toàn. */
    public Path resolve(String fileName) {
        if (fileName == null || !SAFE_FILE_NAME.matcher(fileName).matches()) {
            throw new IllegalArgumentException("Tên file không hợp lệ");
        }
        Path path = rootDir.resolve(fileName).normalize();
        if (!path.startsWith(rootDir)) {
            throw new IllegalArgumentException("Tên file không hợp lệ");
        }
        return path;
    }

    public void delete(String fileName) {
        if (fileName == null || fileName.isBlank()) {
            return;
        }
        try {
            Files.deleteIfExists(resolve(fileName));
        } catch (IOException e) {
            log.warn("Xóa file ghi âm {} thất bại: {}", fileName, e.getMessage());
        }
    }

    /** URL phục vụ FE (qua gateway :8080). */
    public static String audioUrl(String fileName) {
        return "/shadowing/audio/" + fileName;
    }

    /** Cắt tham số {@code ;codecs=opus} để so sánh với danh sách mime cho phép. */
    static String normalizeContentType(String contentType) {
        if (contentType == null || contentType.isBlank()) {
            return null;
        }
        String base = contentType.split(";", 2)[0].trim().toLowerCase(Locale.ROOT);
        return base.isEmpty() ? null : base;
    }

    private static String extensionOf(String normalizedType, String originalFilename) {
        // Không tin tên file client: cả hai luồng dùng MIME chuẩn, inspector xác minh nội dung thực.
        return switch (normalizedType) {
            case "audio/webm" -> ".webm";
            case "audio/mp4", "audio/x-m4a", "audio/m4a" -> ".m4a";
            case "audio/wav", "audio/x-wav" -> ".wav";
            case "audio/mpeg" -> ".mp3";
            case "audio/ogg" -> ".ogg";
            default -> "";
        };
    }

    public record StoredAudio(String fileName, String contentType) {
    }
}
