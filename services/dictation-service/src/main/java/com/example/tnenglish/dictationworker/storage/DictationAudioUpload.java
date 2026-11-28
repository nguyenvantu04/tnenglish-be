package com.example.tnenglish.dictationworker.storage;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.multipart.MultipartFile;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Locale;
import java.util.Map;

/** Stage only local audio; never accept a client path or fetch an arbitrary remote URL. */
@Component
public class DictationAudioUpload {
    private final Path root;
    private static final Map<String, String> TYPES = Map.of(
            "audio/mpeg", "mp3",
            "audio/mp3", "mp3",
            "audio/wav", "wav",
            "audio/x-wav", "wav",
            "audio/wave", "wav",
            "audio/ogg", "ogg",
            "audio/mp4", "m4a",
            "audio/x-m4a", "m4a",
            "audio/m4a", "m4a",
            "audio/webm", "webm");

    public DictationAudioUpload(@Value("${app.dictation.upload-dir}") String dir) {
        root = Path.of(dir).toAbsolutePath().normalize();
    }

    public String store(Long lessonId, MultipartFile file) {
        return storeNamed(lessonId, "source", file);
    }

    public String storeNamed(Long lessonId, String baseName, MultipartFile file) {
        if (lessonId == null || baseName == null || !baseName.matches("[a-zA-Z0-9_-]{1,64}")) {
            throw new IllegalArgumentException("Invalid lesson or target name");
        }
        String ext = resolveExtension(file);
        // Stay below Whisper's 25 MB limit and leave room for multipart framing.
        if (file == null || file.isEmpty() || file.getSize() > 20L * 1024 * 1024 || ext == null) {
            throw new com.example.tnenglish.common.exception.AppException(
                    com.example.tnenglish.dictationworker.exception.DictationErrorCode.DICTATION_AUDIO_UPLOAD_INVALID);
        }
        byte[] bytes;
        try {
            bytes = file.getBytes();
        } catch (java.io.IOException ex) {
            throw new com.example.tnenglish.common.exception.AppException(
                    com.example.tnenglish.dictationworker.exception.DictationErrorCode.DICTATION_AUDIO_UPLOAD_FAILED);
        }
        String verifiedExt = detectMagicExtension(bytes);
        if (verifiedExt == null) {
            throw new com.example.tnenglish.common.exception.AppException(
                    com.example.tnenglish.dictationworker.exception.DictationErrorCode.DICTATION_AUDIO_UPLOAD_INVALID);
        }
        String fileName = baseName + "." + verifiedExt;
        try {
            Path dir = root.resolve(lessonId.toString()).normalize();
            if (!dir.startsWith(root)) throw new IllegalArgumentException("Invalid lesson");
            Files.createDirectories(dir);
            Path destination = dir.resolve(fileName).normalize();
            if (!destination.startsWith(dir)) throw new IllegalArgumentException("Invalid target");
            Files.write(destination, bytes);
            return fileName;
        } catch (java.io.IOException ex) {
            remove(lessonId, fileName);
            throw new com.example.tnenglish.common.exception.AppException(
                    com.example.tnenglish.dictationworker.exception.DictationErrorCode.DICTATION_AUDIO_UPLOAD_FAILED);
        }
    }

    private static String resolveExtension(MultipartFile file) {
        if (file == null) return null;
        String rawType = file.getContentType();
        if (rawType != null && !rawType.isBlank()) {
            String normalized = rawType.split(";")[0].trim().toLowerCase(Locale.ROOT);
            String mapped = TYPES.get(normalized);
            if (mapped != null) return mapped;
            if (!"application/octet-stream".equals(normalized)) {
                return null;
            }
        }
        String original = file.getOriginalFilename();
        if (original == null) return null;
        int dot = original.lastIndexOf('.');
        if (dot < 0 || dot == original.length() - 1) return null;
        String ext = original.substring(dot + 1).toLowerCase(Locale.ROOT);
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
        if ("OggS".equals(new String(bytes, 0, 4, StandardCharsets.US_ASCII))) {
            return "ogg";
        }
        if (bytes.length >= 12
                && "ftyp".equals(new String(bytes, 4, 4, StandardCharsets.US_ASCII))) {
            return "m4a";
        }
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

    public void remove(Long id, String filename) {
        if (filename == null) return;
        try { Files.deleteIfExists(root.resolve(id.toString()).resolve(filename)); }
        catch (java.io.IOException ignored) { /* Cleanup can be retried operationally. */ }
    }
}
