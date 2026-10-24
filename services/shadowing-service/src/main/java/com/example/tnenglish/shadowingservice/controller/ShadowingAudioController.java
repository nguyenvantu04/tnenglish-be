package com.example.tnenglish.shadowingservice.controller;

import com.example.tnenglish.shadowingservice.storage.ShadowingFileStorage;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RestController;

import java.nio.file.Files;
import java.nio.file.Path;

/**
 * Serve file ghi âm qua {@code GET /shadowing/audio/{fileName}} (qua gateway).
 * Công khai theo tên UUID không đoán được — nhất quán cách api đang expose /uploads/**.
 */
@RestController
@RequiredArgsConstructor
@FieldDefaults(makeFinal = true, level = AccessLevel.PRIVATE)
public class ShadowingAudioController {

    ShadowingFileStorage storage;

    @GetMapping("/shadowing/audio/{fileName}")
    public ResponseEntity<byte[]> serve(@PathVariable String fileName) {
        Path path = storage.resolve(fileName);
        if (!Files.exists(path)) {
            return ResponseEntity.notFound().build();
        }
        try {
            return ResponseEntity.ok()
                    .contentType(guessMediaType(fileName))
                    .body(Files.readAllBytes(path));
        } catch (Exception e) {
            return ResponseEntity.internalServerError().build();
        }
    }

    private static MediaType guessMediaType(String fileName) {
        String lower = fileName.toLowerCase();
        if (lower.endsWith(".mp3")) {
            return MediaType.parseMediaType("audio/mpeg");
        }
        if (lower.endsWith(".wav")) {
            return MediaType.parseMediaType("audio/wav");
        }
        if (lower.endsWith(".m4a")) {
            return MediaType.parseMediaType("audio/mp4");
        }
        if (lower.endsWith(".ogg")) {
            return MediaType.parseMediaType("audio/ogg");
        }
        // webm (Chrome/Edge/Firefox) — mặc định.
        return MediaType.parseMediaType("audio/webm");
    }
}
