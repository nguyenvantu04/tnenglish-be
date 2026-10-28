package com.example.tnenglish.shadowingservice.service;

import com.example.tnenglish.shadowingservice.dto.ShadowingNotification;
import com.example.tnenglish.shadowingservice.entity.ShadowingAttempt;
import com.example.tnenglish.shadowingservice.rabbitmq.ShadowingScoringMessage;
import com.example.tnenglish.shadowingservice.repository.ShadowingAttemptRepository;
import com.example.tnenglish.shadowingservice.storage.ShadowingFileStorage;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.nio.file.Path;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/** Kiểm tra pipeline chấm: chọn engine, idempotent, quy lỗi về FAILED. */
@ExtendWith(MockitoExtension.class)
class ShadowingScoringServiceTest {

    @Mock ShadowingAttemptRepository repository;
    @Mock ShadowingFileStorage storage;
    @Mock AudioTranscoder transcoder;
    @Mock AzurePronunciationAssessor azureAssessor;
    @Mock GroqWhisperClient groqWhisperClient;

    ShadowingScoringService service;

    private static final ShadowingScoringMessage MESSAGE = new ShadowingScoringMessage(
            9L, "user-42", 3L, 7L, "the cat sat on the mat", "uuid-1.webm", "audio/webm");

    @BeforeEach
    void setUp() {
        service = new ShadowingScoringService(
                repository, storage, transcoder, azureAssessor, groqWhisperClient,
                new LcsWordScorer());
        lenient().when(repository.save(any())).thenAnswer(inv -> inv.getArgument(0));
        lenient().when(storage.resolve(anyString())).thenReturn(Path.of("uploads/uuid-1.webm"));
    }

    private ShadowingAttempt pendingAttempt() {
        return ShadowingAttempt.builder()
                .id(9L).userId("user-42").lessonId(3L).sentenceId(7L)
                .audioUrl("/shadowing/audio/uuid-1.webm")
                .mimeType("audio/webm").status(ShadowingAttempt.STATUS_PENDING).build();
    }

    @Test
    @DisplayName("Azure path: transcode wav + chấm phoneme, lưu đủ 4 điểm")
    void azurePathScoresWithFourDimensions() throws Exception {
        when(repository.findById(9L)).thenReturn(Optional.of(pendingAttempt()));
        when(azureAssessor.isConfigured()).thenReturn(true);
        when(transcoder.toMp3(any())).thenReturn(Path.of("uploads/uuid-1.mp3"));
        when(transcoder.toWav16kMono(any(), any())).thenReturn(Path.of("uploads/tmp.wav"));
        when(azureAssessor.assess(any(), eq("the cat sat on the mat")))
                .thenReturn(new AzurePronunciationAssessor.Assessment(
                        88.0, 90.0, 95.0, 80.0, java.util.List.of()));

        Optional<ShadowingNotification> notification = service.process(MESSAGE);

        assertThat(notification).isPresent();
        assertThat(notification.get().status()).isEqualTo("COMPLETED");

        ArgumentCaptor<ShadowingAttempt> captor = ArgumentCaptor.forClass(ShadowingAttempt.class);
        verify(repository).save(captor.capture());
        ShadowingAttempt saved = captor.getValue();
        assertThat(saved.getStatus()).isEqualTo("COMPLETED");
        assertThat(saved.getScorer()).isEqualTo("azure");
        assertThat(saved.getAccuracyScore()).isEqualTo(88.0);
        assertThat(saved.getFluencyScore()).isEqualTo(90.0);
        // Không lưu audio: file gốc + mp3 đã bị xóa ngay sau khi chấm.
        assertThat(saved.getAudioUrl()).isNull();
        verify(storage).delete("uuid-1.webm");
        verify(storage).delete("uuid-1.mp3");
        assertThat(saved.getWordDetails()).contains("\"scorer\":\"azure\"");
    }

    @Test
    @DisplayName("Whisper fallback: transcribe + LCS, accuracy từ F1")
    void whisperFallbackPath() throws Exception {
        when(repository.findById(9L)).thenReturn(Optional.of(pendingAttempt()));
        when(azureAssessor.isConfigured()).thenReturn(false);
        when(transcoder.toMp3(any())).thenReturn(Path.of("uploads/uuid-1.mp3"));
        when(groqWhisperClient.transcribe(any(), anyString()))
                .thenReturn("the cat sat on the mat");

        Optional<ShadowingNotification> notification = service.process(MESSAGE);

        assertThat(notification).isPresent();
        assertThat(notification.get().status()).isEqualTo("COMPLETED");

        ArgumentCaptor<ShadowingAttempt> captor = ArgumentCaptor.forClass(ShadowingAttempt.class);
        verify(repository).save(captor.capture());
        ShadowingAttempt saved = captor.getValue();
        assertThat(saved.getScorer()).isEqualTo("whisper");
        assertThat(saved.getAccuracyScore()).isEqualTo(100.0);
        assertThat(saved.getTranscribedText()).isEqualTo("the cat sat on the mat");
        assertThat(saved.getFluencyScore()).isNull();
        // Mime gửi Groq phải khớp file mp3 thực tế (không phải audio/webm của bản gốc).
        verify(groqWhisperClient).transcribe(Path.of("uploads/uuid-1.mp3"), "audio/mpeg");
        // Không lưu audio: xóa file ngay sau khi chấm.
        assertThat(saved.getAudioUrl()).isNull();
        verify(storage).delete("uuid-1.webm");
        verify(storage).delete("uuid-1.mp3");
        // Whisper path không đụng wav/Azure.
        verify(transcoder, never()).toWav16kMono(any(), any());
        verify(azureAssessor, never()).assess(any(), anyString());
    }

    @Test
    @DisplayName("AI lỗi → attempt FAILED + notify FAILED, không ném ra ngoài")
    void engineFailureMarksAttemptFailed() throws Exception {
        when(repository.findById(9L)).thenReturn(Optional.of(pendingAttempt()));
        when(azureAssessor.isConfigured()).thenReturn(false);
        when(transcoder.toMp3(any())).thenThrow(new java.io.IOException("ffmpeg missing"));
        when(groqWhisperClient.transcribe(any(), anyString()))
                .thenThrow(new java.io.IOException("Groq API HTTP 429"));

        Optional<ShadowingNotification> notification = service.process(MESSAGE);

        assertThat(notification).isPresent();
        assertThat(notification.get().status()).isEqualTo("FAILED");

        ArgumentCaptor<ShadowingAttempt> captor = ArgumentCaptor.forClass(ShadowingAttempt.class);
        verify(repository).save(captor.capture());
        assertThat(captor.getValue().getStatus()).isEqualTo("FAILED");
        assertThat(captor.getValue().getErrorMessage()).contains("429");
        // Chấm thất bại cũng không giữ file bản ghi.
        assertThat(captor.getValue().getAudioUrl()).isNull();
        verify(storage).delete("uuid-1.webm");
    }

    @Test
    @DisplayName("Attempt đã COMPLETED → bỏ qua (idempotent khi replay)")
    void skipsAlreadyCompletedAttempt() {
        ShadowingAttempt done = pendingAttempt();
        done.setStatus(ShadowingAttempt.STATUS_COMPLETED);
        when(repository.findById(9L)).thenReturn(Optional.of(done));

        Optional<ShadowingNotification> notification = service.process(MESSAGE);

        assertThat(notification).isEmpty();
        verify(repository, never()).save(any());
    }

    @Test
    @DisplayName("Attempt không tồn tại (đã bị cleanup) → bỏ job")
    void skipsMissingAttempt() {
        when(repository.findById(9L)).thenReturn(Optional.empty());

        assertThat(service.process(MESSAGE)).isEmpty();
        verify(repository, never()).save(any());
    }

    @Test
    @DisplayName("Transcode mp3 lỗi nhưng whisper vẫn chấm được bằng file gốc")
    void transcodeFailureFallsBackToOriginalFile() throws Exception {
        when(repository.findById(9L)).thenReturn(Optional.of(pendingAttempt()));
        when(azureAssessor.isConfigured()).thenReturn(false);
        when(transcoder.toMp3(any())).thenThrow(new java.io.IOException("no libmp3lame"));
        when(groqWhisperClient.transcribe(any(Path.class), anyString()))
                .thenReturn("the cat sat on the mat");

        Optional<ShadowingNotification> notification = service.process(MESSAGE);

        assertThat(notification).isPresent();
        assertThat(notification.get().status()).isEqualTo("COMPLETED");
        // Vẫn transcribe từ file gốc (webm) khi mp3 lỗi.
        verify(groqWhisperClient).transcribe(Path.of("uploads/uuid-1.webm"), "audio/webm");
    }
}
