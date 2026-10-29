package com.example.tnenglish.shadowingservice.service;

import com.example.tnenglish.shadowingservice.entity.ShadowingAttempt;
import com.example.tnenglish.shadowingservice.rabbitmq.ShadowingScoringMessage;
import com.example.tnenglish.shadowingservice.repository.ShadowingAttemptRepository;
import com.example.tnenglish.shadowingservice.storage.ShadowingFileStorage;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.io.IOException;
import java.nio.file.Path;
import java.util.List;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

/** Chọn engine tường minh, quyền fallback và metadata minh bạch. Không gọi AI thật. */
@ExtendWith(MockitoExtension.class)
class ShadowingScoringServiceTest {
    @Mock ShadowingAttemptRepository repository;
    @Mock ShadowingFileStorage storage;
    @Mock AudioTranscoder transcoder;
    @Mock AzurePronunciationAssessor azure;
    @Mock GroqWhisperClient whisper;
    ShadowingScoringService service;
    ShadowingAttempt attempt;

    @BeforeEach
    void setUp() throws Exception {
        service = new ShadowingScoringService(repository, storage, transcoder, azure, whisper, new LcsWordScorer());
        attempt = ShadowingAttempt.builder().id(9L).userId("user-42").lessonId(3L).sentenceId(7L)
                .audioUrl("/shadowing/audio/uuid-1.webm").status("PENDING").build();
        lenient().when(repository.findById(9L)).thenReturn(Optional.of(attempt));
        lenient().when(storage.resolve(anyString())).thenReturn(Path.of("uploads/uuid-1.webm"));
        lenient().when(transcoder.toMp3(any())).thenReturn(Path.of("uploads/uuid-1.mp3"));
        lenient().when(whisper.isConfigured()).thenReturn(true);
        lenient().when(whisper.transcribe(any(), anyString())).thenReturn("the cat sat on the mat");
    }

    private ShadowingScoringMessage message(String engine, boolean premium) {
        return new ShadowingScoringMessage(9L, "user-42", 3L, 7L,
                "the cat sat on the mat", "uuid-1.webm", "audio/webm", engine, premium);
    }

    private void configureAzure() throws Exception {
        when(azure.isConfigured()).thenReturn(true);
        when(azure.assess(any(), anyString())).thenReturn(new AzurePronunciationAssessor.Assessment(
                88.0, 90.0, 95.0, 80.0, List.of()));
    }

    @Test
    void explicitAzureSavesFourDimensionsAndDeletesAudio() throws Exception {
        configureAzure();
        var result = service.process(message("azure", true));
        assertThat(result.orElseThrow().status()).isEqualTo("COMPLETED");
        assertThat(attempt.getScorer()).isEqualTo("azure");
        assertThat(attempt.getAccuracyScore()).isEqualTo(88.0);
        assertThat(attempt.getFluencyScore()).isEqualTo(90.0);
        assertThat(attempt.getCompletenessScore()).isEqualTo(95.0);
        assertThat(attempt.getProsodyScore()).isEqualTo(80.0);
        assertThat(attempt.getWordDetails()).contains("\"requestedScorer\":\"azure\"");
        assertThat(attempt.getAudioUrl()).isNull();
        verify(storage).delete("uuid-1.webm");
        verify(storage).delete("uuid-1.mp3");
        verify(whisper, never()).transcribe(any(), anyString());
    }

    @Test
    void whisperSelectionIsRespectedEvenWhenAzureIsConfigured() throws Exception {
        // Azure có key không được tự đổi lựa chọn Whisper của user.
        lenient().when(azure.isConfigured()).thenReturn(true);
        service.process(message("whisper", true));
        assertThat(attempt.getScorer()).isEqualTo("whisper");
        assertThat(attempt.getAccuracyScore()).isEqualTo(100.0);
        assertThat(attempt.getTranscribedText()).isEqualTo("the cat sat on the mat");
        assertThat(attempt.getFluencyScore()).isNull();
        assertThat(attempt.getWordDetails()).doesNotContain("fallbackReason");
        verify(whisper).transcribe(Path.of("uploads/uuid-1.mp3"), "audio/mpeg");
        verify(azure, never()).assess(any(), anyString());
    }

    @Test
    void premiumAzureFailureFallsBackWithPersistentMetadata() throws Exception {
        when(azure.isConfigured()).thenReturn(true);
        when(azure.assess(any(), anyString())).thenThrow(new IOException("Azure temporarily unavailable"));
        service.process(message("azure", true));
        assertThat(attempt.getStatus()).isEqualTo("COMPLETED");
        assertThat(attempt.getScorer()).isEqualTo("whisper");
        var details = new ObjectMapper().readTree(attempt.getWordDetails());
        assertThat(details.path("requestedScorer").asText()).isEqualTo("azure");
        assertThat(details.path("fallbackReason").asText()).isEqualTo("ENGINE_ERROR");
    }

    @Test
    void premiumWhisperFailureCanFallBackToAzure() throws Exception {
        configureAzure();
        when(whisper.transcribe(any(), anyString())).thenThrow(new IOException("Groq unavailable"));
        service.process(message("whisper", true));
        assertThat(attempt.getStatus()).isEqualTo("COMPLETED");
        assertThat(attempt.getScorer()).isEqualTo("azure");
        assertThat(attempt.getTranscribedText()).isNull();
        assertThat(attempt.getWordDetails()).contains("\"requestedScorer\":\"whisper\"", "ENGINE_ERROR");
    }

    @Test
    void unavailableAzureIsDisclosedInsteadOfSilentSelection() {
        service.process(message("azure", true));
        assertThat(attempt.getScorer()).isEqualTo("whisper");
        assertThat(attempt.getWordDetails()).contains("ENGINE_UNAVAILABLE");
    }

    @Test
    void freeWhisperFailureDoesNotUseAzure() throws Exception {
        when(whisper.transcribe(any(), anyString())).thenThrow(new IOException("Groq HTTP 429"));
        var result = service.process(message("whisper", false));
        assertThat(result.orElseThrow().status()).isEqualTo("FAILED");
        assertThat(attempt.getErrorMessage()).contains("429");
        assertThat(attempt.getAudioUrl()).isNull();
        verify(storage).delete("uuid-1.webm");
        verify(azure, never()).assess(any(), anyString());
    }

    @Test
    void queueCannotUseAzureWithoutPremiumSnapshot() throws Exception {
        service.process(message("azure", false));
        assertThat(attempt.getStatus()).isEqualTo("FAILED");
        verify(azure, never()).assess(any(), anyString());
    }

    @Test
    void bothEnginesFailMarksFailedAndCleansAudio() throws Exception {
        when(whisper.transcribe(any(), anyString())).thenThrow(new IOException("Groq unavailable"));
        service.process(message("azure", true));
        assertThat(attempt.getStatus()).isEqualTo("FAILED");
        verify(storage).delete("uuid-1.webm");
        verify(storage).delete("uuid-1.mp3");
    }

    @Test
    void legacyMessageDefaultsToWhisperWithoutAzureEntitlement() throws Exception {
        service.process(message(null, false));
        assertThat(attempt.getScorer()).isEqualTo("whisper");
        verify(azure, never()).assess(any(), anyString());
    }

    @Test
    void transcodeFailureStillUsesOriginalAudio() throws Exception {
        when(transcoder.toMp3(any())).thenThrow(new IOException("ffmpeg missing"));
        service.process(message("whisper", false));
        assertThat(attempt.getStatus()).isEqualTo("COMPLETED");
        verify(whisper).transcribe(Path.of("uploads/uuid-1.webm"), "audio/webm");
    }

    @Test
    void completedAttemptIsIdempotent() {
        attempt.setStatus("COMPLETED");
        assertThat(service.process(message("whisper", false))).isEmpty();
        verify(repository, never()).save(any());
    }

    @Test
    void missingAttemptIsIgnored() {
        when(repository.findById(9L)).thenReturn(Optional.empty());
        assertThat(service.process(message("whisper", false))).isEmpty();
        verify(repository, never()).save(any());
    }
}
