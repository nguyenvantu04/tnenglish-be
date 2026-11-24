package com.example.tnenglish.dictationworker.storage;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.multipart.MultipartFile;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Map;

/** Stage only local audio; never accept a client path or fetch an arbitrary remote URL. */
@Component
public class DictationAudioUpload {
    private final Path root;
    private static final Map<String, String> TYPES = Map.of(
            "audio/mpeg", "mp3", "audio/wav", "wav", "audio/x-wav", "wav",
            "audio/ogg", "ogg", "audio/mp4", "m4a", "audio/x-m4a", "m4a", "audio/webm", "webm");

    public DictationAudioUpload(@Value("${app.dictation.upload-dir}") String dir) {
        root = Path.of(dir).toAbsolutePath().normalize();
    }

    public String store(Long lessonId, MultipartFile file) {
        String ext = file.getContentType() == null ? null : TYPES.get(file.getContentType());
        // Stay below Whisper's 25 MB limit and leave room for multipart framing.
        if (file.isEmpty() || file.getSize() > 20L * 1024 * 1024 || ext == null) {
            throw new com.example.tnenglish.common.exception.AppException(com.example.tnenglish.dictationworker.exception.DictationErrorCode.DICTATION_AUDIO_UPLOAD_INVALID);
        }
        try {
            Path dir = root.resolve(lessonId.toString()).normalize();
            if (!dir.startsWith(root)) throw new IllegalArgumentException("Invalid lesson");
            Files.createDirectories(dir);
            Path destination = dir.resolve("source." + ext);
            try (var stream = file.getInputStream()) { Files.copy(stream, destination); }
            return "source." + ext;
        } catch (java.io.IOException ex) {
            remove(lessonId, "source." + ext);
            throw new com.example.tnenglish.common.exception.AppException(com.example.tnenglish.dictationworker.exception.DictationErrorCode.DICTATION_AUDIO_UPLOAD_FAILED);
        }
    }

    public void remove(Long id, String filename) {
        if (filename == null) return;
        try { Files.deleteIfExists(root.resolve(id.toString()).resolve(filename)); }
        catch (java.io.IOException ignored) { /* Cleanup can be retried operationally. */ }
    }
}
