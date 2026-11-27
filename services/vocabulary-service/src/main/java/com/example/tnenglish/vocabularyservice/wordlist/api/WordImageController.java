package com.example.tnenglish.vocabularyservice.wordlist.api;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import com.example.tnenglish.vocabularyservice.learning.application.VocabularyWriteGate;
import jakarta.persistence.EntityManager;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Profile;
import org.springframework.core.io.FileSystemResource;
import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;
import javax.imageio.ImageIO;
import javax.imageio.ImageReader;
import javax.imageio.stream.ImageInputStream;
import java.awt.RenderingHints;
import java.awt.image.BufferedImage;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.security.MessageDigest;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.*;

/** Ảnh minh họa là asset có URL ngẫu nhiên công khai; không chứa tên file/tài khoản hoặc metadata gốc. */
@RestController
@Profile("!test")
@RequestMapping("/vocabulary")
public class WordImageController {
    private static final long MAX_BYTES = 5L * 1024 * 1024;
    private final Path root;
    private final VocabularyWriteGate gate;
    private final EntityManager em;
    public WordImageController(@Value("${app.vocabulary.wordlist-image-dir:uploads/wordlist-images}") String root,
                                VocabularyWriteGate gate, EntityManager em) {
        this.root = Path.of(root).toAbsolutePath().normalize(); this.gate = gate; this.em = em;
    }
    public record ImageResponse(String imageUrl) { }
    @PostMapping(value="/me/wordlist/images", consumes=MediaType.MULTIPART_FORM_DATA_VALUE)
    public synchronized Object upload(@RequestParam("file") MultipartFile file) throws IOException {
        gate.assertEnabled(); String owner = owner();
        if (file.isEmpty() || file.getSize() > MAX_BYTES) invalid();
        var image = decode(file);
        String id = UUID.randomUUID() + ".png";
        Path markers = root.resolve("owners").resolve(owner); Files.createDirectories(markers);
        // Hạn mức theo tài khoản: 50 ảnh/ngày và 500 ảnh được giữ, kể cả request upload bỏ dở.
        try (var stream = Files.list(markers)) {
            var paths = stream.toList();
            if (paths.size() >= 500) invalid();
            long recent = 0;
            for (var path : paths) if (Files.getLastModifiedTime(path).toInstant().isAfter(Instant.now().minus(1, ChronoUnit.DAYS))) recent++;
            if (recent >= 50) invalid();
        }
        ByteArrayOutputStream encoded = new ByteArrayOutputStream();
        if (!ImageIO.write(image, "png", encoded) || encoded.size() > MAX_BYTES) invalid();
        Path target = root.resolve(id);
        Files.write(target, encoded.toByteArray(), StandardOpenOption.CREATE_NEW);
        try { Files.createFile(markers.resolve(id)); }
        catch (IOException ex) { Files.deleteIfExists(target); throw ex; }
        return ResponseEntity.status(HttpStatus.CREATED).body(ApiResponse.success("Đã tải ảnh", new ImageResponse("/vocabulary/wordlist-images/" + id)));
    }
    @GetMapping("/wordlist-images/{file}")
    public ResponseEntity<FileSystemResource> image(@PathVariable String file) {
        Path path = imagePath(file);
        if (!Files.isRegularFile(path) || Files.isSymbolicLink(path)) throw new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND);
        return ResponseEntity.ok().contentType(MediaType.IMAGE_PNG).cacheControl(CacheControl.noStore())
                .header("X-Content-Type-Options", "nosniff").header("Content-Disposition", "inline")
                .header("Referrer-Policy", "no-referrer").header("X-Robots-Tag", "noindex, nofollow")
                .body(new FileSystemResource(path));
    }
    @DeleteMapping("/me/wordlist/images/{file}")
    public synchronized Object removeUnused(@PathVariable String file) throws IOException {
        gate.assertEnabled(); Path path = imagePath(file); Path marker = root.resolve("owners").resolve(owner()).resolve(file);
        if (!Files.isRegularFile(marker)) throw new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND);
        long references = em.createQuery("select count(w) from SavedWordEntity w where w.imageUrl=:url", Long.class)
                .setParameter("url", "/vocabulary/wordlist-images/" + file).getSingleResult();
        // Ảnh đã được sao chép hoặc đang dùng không được xóa vật lý.
        if (references > 0) throw new AppException(VocabularyErrorCode.REVISION_CONFLICT);
        Files.deleteIfExists(path); Files.deleteIfExists(marker);
        return ResponseEntity.ok(ApiResponse.success("Đã gỡ ảnh chưa dùng"));
    }
    private BufferedImage decode(MultipartFile file) throws IOException {
        try (InputStream input = file.getInputStream(); ImageInputStream stream = ImageIO.createImageInputStream(input)) {
            if (stream == null) invalid();
            var readers = ImageIO.getImageReaders(stream);
            if (!readers.hasNext()) invalid();
            ImageReader reader = readers.next();
            try {
                if (!Set.of("JPEG", "JPG", "PNG", "GIF").contains(reader.getFormatName().toUpperCase(Locale.ROOT))) invalid();
                reader.setInput(stream, true, true);
                int w = reader.getWidth(0), h = reader.getHeight(0);
                if (w <= 0 || h <= 0 || (long)w*h > 16_000_000L) invalid();
                BufferedImage original = reader.read(0);
                double scale = Math.min(1d, 1600d / Math.max(w, h));
                BufferedImage result = new BufferedImage(Math.max(1,(int)(w*scale)), Math.max(1,(int)(h*scale)), BufferedImage.TYPE_INT_ARGB);
                var graphics = result.createGraphics();
                try { graphics.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BILINEAR);
                    graphics.drawImage(original, 0, 0, result.getWidth(), result.getHeight(), null);
                } finally { graphics.dispose(); }
                return result;
            } finally { reader.dispose(); }
        } catch (javax.imageio.IIOException | IllegalArgumentException ex) { throw new AppException(VocabularyErrorCode.REQUEST_INVALID); }
    }
    private Path imagePath(String file) {
        if (!file.matches("[a-f0-9-]{36}\\.png")) invalid();
        return root.resolve(file);
    }
    private static String owner() {
        var learner = Learner.fromSecurityContext();
        if (!learner.authenticated() || learner.userId() == null) throw new AppException(VocabularyErrorCode.AUTH_REQUIRED);
        try { return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(learner.userId().getBytes(StandardCharsets.UTF_8))); }
        catch (java.security.NoSuchAlgorithmException ex) { throw new IllegalStateException(ex); }
    }
    private static void invalid() { throw new AppException(VocabularyErrorCode.REQUEST_INVALID); }
}
