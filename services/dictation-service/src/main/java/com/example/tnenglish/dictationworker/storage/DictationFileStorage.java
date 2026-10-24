package com.example.tnenglish.dictationworker.storage;

import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;

/**
 * Dọn file media dictation (audio/thumbnail) trong thư mục upload dùng chung.
 * Chỉ cần delete — việc ghi file do MediaProcessingService (worker) đảm nhiệm.
 */
@Component
@Slf4j
public class DictationFileStorage {

    private final Path rootDir;

    public DictationFileStorage(@Value("${app.dictation.upload-dir}") String uploadDir) {
        this.rootDir = Paths.get(uploadDir).toAbsolutePath().normalize();
    }

    public void delete(String relativePath) {
        if (relativePath == null || relativePath.isBlank()) {
            return;
        }
        try {
            Path filePath = rootDir.resolve(relativePath).normalize();
            if (!filePath.startsWith(rootDir)) {
                return;
            }
            Files.deleteIfExists(filePath);
        } catch (IOException e) {
            log.warn("Xoá file dictation {} thất bại: {}", relativePath, e.getMessage());
        }
    }
}
