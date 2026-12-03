package com.example.tnenglish.shadowingservice.storage;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockMultipartFile;

import java.io.IOException;
import java.nio.file.Path;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/** Kiểm tra validate mime + chống path traversal của storage shadowing. */
class ShadowingFileStorageTest {

    private ShadowingFileStorage storage(String allowed) {
        return new ShadowingFileStorage("target/test-shadowing-uploads", allowed);
    }

    @Test
    @DisplayName("Normalize content-type: bỏ ;codecs=opus của MediaRecorder")
    void normalizesCodecsParameter() {
        assertThat(ShadowingFileStorage.normalizeContentType("audio/webm;codecs=opus"))
                .isEqualTo("audio/webm");
        assertThat(ShadowingFileStorage.normalizeContentType("Audio/MP4"))
                .isEqualTo("audio/mp4");
        assertThat(ShadowingFileStorage.normalizeContentType(null)).isNull();
        assertThat(ShadowingFileStorage.normalizeContentType("  ")).isNull();
    }

    @Test
    @DisplayName("Nhận webm;codecs=opus khi allowlist chỉ ghi audio/webm")
    void acceptsWebmWithCodecParameter() throws IOException {
        ShadowingFileStorage store = storage("audio/webm,audio/mp4");
        store.init();

        ShadowingFileStorage.StoredAudio stored = store.store(new MockMultipartFile(
                "audio", "rec.webm", "audio/webm;codecs=opus", new byte[]{1, 2, 3}));

        assertThat(stored.contentType()).isEqualTo("audio/webm");
        assertThat(stored.fileName()).endsWith(".webm");
        assertThat(ShadowingFileStorage.audioUrl(stored.fileName()))
                .startsWith("/shadowing/audio/");
    }

    @Test
    @DisplayName("Từ chối mime ngoài allowlist (vd video/webm)")
    void rejectsDisallowedType() {
        ShadowingFileStorage store = storage("audio/webm,audio/mp4");

        assertThatThrownBy(() -> store.store(new MockMultipartFile(
                "audio", "x.webm", "video/webm", new byte[]{1})))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("không được hỗ trợ");
    }

    @Test
    @DisplayName("Chặn path traversal khi resolve tên file")
    void blocksPathTraversal() {
        ShadowingFileStorage store = storage("audio/webm");

        assertThatThrownBy(() -> store.resolve("../secrets.txt"))
                .isInstanceOf(IllegalArgumentException.class);
        assertThatThrownBy(() -> store.resolve("a..b\\..\\x.mp3"))
                .isInstanceOf(IllegalArgumentException.class);
    }

    @Test
    @DisplayName("Đuôi file suy từ mime khi thiếu originalFilename")
    void derivesExtensionFromMime() throws IOException {
        ShadowingFileStorage store = storage("audio/webm,audio/mp4,audio/mpeg");
        store.init();

        assertThat(store.store(new MockMultipartFile(
                "audio", null, "audio/mp4", new byte[]{1})).fileName())
                .endsWith(".m4a");
        assertThat(store.store(new MockMultipartFile(
                "audio", null, "audio/mpeg", new byte[]{1})).fileName())
                .endsWith(".mp3");
    }

    @Test
    @DisplayName("resolve trả path nằm trong rootDir")
    void resolveStaysInsideRoot() {
        ShadowingFileStorage store = storage("audio/webm");
        Path resolved = store.resolve("abc-123.mp3");
        assertThat(resolved.toString()).contains("test-shadowing-uploads");
        assertThat(resolved.getFileName().toString()).isEqualTo("abc-123.mp3");
    }
}
