package com.example.tnenglish.shadowingservice.service;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.nio.charset.StandardCharsets;
import java.nio.file.Path;

import static org.assertj.core.api.Assertions.assertThat;

/** Kiểm tra client Groq Whisper: cấu trúc multipart + parse text (không gọi mạng). */
class GroqWhisperClientTest {

    private final GroqWhisperClient client = new GroqWhisperClient("test-key", "whisper-large-v3-turbo");

    @Test
    @DisplayName("Multipart body chứa model, format json, language và file part đúng mime")
    void multipartBodyHasRequiredFields() throws Exception {
        byte[] body = client.buildMultipartBody(
                "----b", "rec.webm", "hello".getBytes(StandardCharsets.UTF_8), "audio/webm");

        String text = new String(body, StandardCharsets.UTF_8);
        assertThat(text).contains("name=\"model\"");
        assertThat(text).contains("whisper-large-v3-turbo");
        assertThat(text).contains("name=\"response_format\"");
        assertThat(text).contains("json");
        assertThat(text).contains("name=\"language\"");
        assertThat(text).contains("name=\"file\"; filename=\"rec.webm\"");
        assertThat(text).contains("Content-Type: audio/webm");
        assertThat(text).endsWith("--\r\n");
    }

    @Test
    @DisplayName("transcribe trả text từ response json (override sender, không mạng)")
    void transcribeParsesTextFromJson() throws Exception {
        GroqWhisperClient stubbed = new GroqWhisperClient("k", "m") {
            @Override
            protected String sendGroqRequest(Path audioFile, String mimeType) {
                return "{\"text\":\"the cat sat on the mat\"}";
            }
        };

        String text = stubbed.transcribe(Path.of("fake.webm"), "audio/webm");

        assertThat(text).isEqualTo("the cat sat on the mat");
    }

    @Test
    @DisplayName("Whisper không nhận ra lời nói → throw IOException rõ ràng")
    void blankTextThrows() {
        GroqWhisperClient stubbed = new GroqWhisperClient("k", "m") {
            @Override
            protected String sendGroqRequest(Path audioFile, String mimeType) {
                return "{\"text\":\"\"}";
            }
        };

        org.assertj.core.api.Assertions.assertThatThrownBy(
                        () -> stubbed.transcribe(Path.of("fake.webm"), "audio/webm"))
                .isInstanceOf(java.io.IOException.class)
                .hasMessageContaining("không nhận dạng");
    }

    @Test
    @DisplayName("isConfigured=false khi key rỗng")
    void blankKeyMeansNotConfigured() {
        assertThat(new GroqWhisperClient("", "m").isConfigured()).isFalse();
    }
}
