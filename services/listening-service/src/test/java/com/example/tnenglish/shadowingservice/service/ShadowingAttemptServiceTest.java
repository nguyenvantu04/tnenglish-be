package com.example.tnenglish.shadowingservice.service;

import com.example.tnenglish.shadowingservice.dto.DictationSentenceClientDto;
import com.example.tnenglish.shadowingservice.dto.ShadowingAttemptResponse;
import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.shadowingservice.exception.ShadowingErrorCode;
import com.example.tnenglish.shadowingservice.rabbitmq.ShadowingScoringMessage;
import com.example.tnenglish.shadowingservice.rabbitmq.ShadowingScoringPublisher;
import com.example.tnenglish.shadowingservice.repository.ShadowingAttemptRepository;
import com.example.tnenglish.shadowingservice.storage.ShadowingFileStorage;
import com.example.tnenglish.shadowingservice.util.CurrentUserIdProvider;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.web.multipart.MultipartFile;

import java.time.Instant;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/** Kiểm tra vòng đời submit attempt: validate đề bài, giới hạn, lưu file, publish. */
@ExtendWith(MockitoExtension.class)
class ShadowingAttemptServiceTest {

    @Mock ShadowingAttemptRepository repository;
    @Mock ShadowingFileStorage storage;
    @Mock DictationApiClient dictationApiClient;
    @Mock ShadowingScoringPublisher publisher;
    @Mock CurrentUserIdProvider currentUserProvider;
    @Mock ShadowingScoringAccessService scoringAccess;

    ShadowingAttemptService service;

    private static final String USER = "user-42";

    @BeforeEach
    void setUp() {
        service = new ShadowingAttemptService(
                repository, storage, dictationApiClient, publisher, currentUserProvider, scoringAccess, 120, 100);
        lenient().when(currentUserProvider.getCurrentUserId()).thenReturn(USER);
        lenient().when(repository.save(any())).thenAnswer(inv -> inv.getArgument(0));
    }

    private DictationSentenceClientDto publishedSentence() {
        return new DictationSentenceClientDto(
                7L, 3L, 1, 1.0, 4.0, "The cat sat on the mat", "PUBLISHED");
    }

    private MultipartFile webmAudio() {
        return new MockMultipartFile("audio", "rec.webm", "audio/webm", new byte[]{1, 2, 3});
    }

    @Test
    @DisplayName("Submit hợp lệ: row PENDING + publish job sau commit kèm transcript từ api")
    void submitHappyPath() {
        when(dictationApiClient.fetchSentence(7L)).thenReturn(publishedSentence());
        when(repository.countByUserIdAndCreatedAtAfter(eq(USER), any(Instant.class))).thenReturn(0L);
        when(storage.store(any())).thenReturn(
                new ShadowingFileStorage.StoredAudio("uuid-1.webm", "audio/webm"));

        ShadowingAttemptResponse response = service.submit(7L, 3L, webmAudio(), 3500);

        assertThat(response.status()).isEqualTo("PENDING");
        assertThat(response.audioUrl()).isEqualTo("/shadowing/audio/uuid-1.webm");

        ArgumentCaptor<ShadowingScoringMessage> captor =
                ArgumentCaptor.forClass(ShadowingScoringMessage.class);
        verify(publisher).publish(captor.capture());
        assertThat(captor.getValue().transcript()).isEqualTo("The cat sat on the mat");
        assertThat(captor.getValue().userId()).isEqualTo(USER);
        assertThat(captor.getValue().audioFileName()).isEqualTo("uuid-1.webm");
        assertThat(captor.getValue().requestedScorer()).isEqualTo("whisper");
        assertThat(captor.getValue().allowFallback()).isFalse();
    }

    @Test
    void freeCannotRequestAzure() {
        assertThatThrownBy(() -> service.submit(7L, 3L, webmAudio(), 3500, "azure"))
                .isInstanceOf(AppException.class)
                .extracting(e -> ((AppException) e).getErrorCode())
                .isEqualTo(ShadowingErrorCode.PREMIUM_REQUIRED);
        verify(storage, never()).store(any());
        verify(publisher, never()).publish(any());
    }

    @Test
    void premiumCanChooseAzureAndFallbackIsAuthorizedByServer() {
        when(scoringAccess.hasPremium()).thenReturn(true);
        when(dictationApiClient.fetchSentence(7L)).thenReturn(publishedSentence());
        when(storage.store(any())).thenReturn(
                new ShadowingFileStorage.StoredAudio("uuid-1.webm", "audio/webm"));
        var response = service.submit(7L, 3L, webmAudio(), 3500, "azure");
        assertThat(response.scorer()).isEqualTo("azure");
        ArgumentCaptor<ShadowingScoringMessage> job = ArgumentCaptor.forClass(ShadowingScoringMessage.class);
        verify(publisher).publish(job.capture());
        assertThat(job.getValue().requestedScorer()).isEqualTo("azure");
        assertThat(job.getValue().allowFallback()).isTrue();
    }

    @Test
    void invalidScorerIsRejectedBeforeUpload() {
        assertThatThrownBy(() -> service.submit(7L, 3L, webmAudio(), 3500, "auto"))
                .isInstanceOf(AppException.class)
                .extracting(e -> ((AppException) e).getErrorCode())
                .isEqualTo(ShadowingErrorCode.INVALID_SCORER);
        verify(storage, never()).store(any());
    }

    @Test
    void authFailureDoesNotSilentlyDowngradePremium() {
        when(scoringAccess.hasPremium()).thenThrow(new AppException(ShadowingErrorCode.AUTH_UNAVAILABLE));
        assertThatThrownBy(() -> service.submit(7L, 3L, webmAudio(), 3500, "azure"))
                .isInstanceOf(AppException.class)
                .extracting(e -> ((AppException) e).getErrorCode())
                .isEqualTo(ShadowingErrorCode.AUTH_UNAVAILABLE);
        verify(storage, never()).store(any());
    }

    @Test
    @DisplayName("Bài chưa PUBLISHED → từ chối, không lưu file")
    void rejectsUnpublishedLesson() {
        when(dictationApiClient.fetchSentence(7L)).thenReturn(new DictationSentenceClientDto(
                7L, 3L, 1, 1.0, 4.0, "text", "DRAFT"));

        assertThatThrownBy(() -> service.submit(7L, 3L, webmAudio(), 1000))
                .isInstanceOf(AppException.class)
                .extracting(e -> ((AppException) e).getErrorCode())
                .isEqualTo(ShadowingErrorCode.LESSON_NOT_PUBLISHED);
        verify(storage, never()).store(any());
    }

    @Test
    @DisplayName("Quá 120 giây → từ chối RECORDING_TOO_LONG")
    void rejectsTooLongRecording() {
        when(dictationApiClient.fetchSentence(7L)).thenReturn(publishedSentence());

        assertThatThrownBy(() -> service.submit(7L, 3L, webmAudio(), 121_000))
                .isInstanceOf(AppException.class)
                .extracting(e -> ((AppException) e).getErrorCode())
                .isEqualTo(ShadowingErrorCode.RECORDING_TOO_LONG);
    }

    @Test
    @DisplayName("Vượt daily cap → 429 DAILY_LIMIT_REACHED")
    void rejectsDailyCapReached() {
        when(dictationApiClient.fetchSentence(7L)).thenReturn(publishedSentence());
        when(repository.countByUserIdAndCreatedAtAfter(eq(USER), any(Instant.class))).thenReturn(100L);

        assertThatThrownBy(() -> service.submit(7L, 3L, webmAudio(), 1000))
                .isInstanceOf(AppException.class)
                .extracting(e -> ((AppException) e).getErrorCode())
                .isEqualTo(ShadowingErrorCode.DAILY_LIMIT_REACHED);
    }

    @Test
    @DisplayName("Mime lạ → RECORDING_FILE_INVALID, không đụng repository")
    void rejectsInvalidMime() {
        when(dictationApiClient.fetchSentence(7L)).thenReturn(publishedSentence());
        when(repository.countByUserIdAndCreatedAtAfter(eq(USER), any(Instant.class))).thenReturn(0L);
        when(storage.store(any())).thenThrow(new IllegalArgumentException("Định dạng âm thanh không được hỗ trợ"));

        assertThatThrownBy(() -> service.submit(7L, 3L, webmAudio(), 1000))
                .isInstanceOf(AppException.class)
                .extracting(e -> ((AppException) e).getErrorCode())
                .isEqualTo(ShadowingErrorCode.RECORDING_FILE_INVALID);
        verify(publisher, never()).publish(any());
    }

    @Test
    @DisplayName("Api sập → 502 API_DICTATION_UNAVAILABLE, không lưu file")
    void propagatesApiUnavailable() {
        when(dictationApiClient.fetchSentence(7L))
                .thenThrow(new AppException(ShadowingErrorCode.API_DICTATION_UNAVAILABLE));

        assertThatThrownBy(() -> service.submit(7L, 3L, webmAudio(), 1000))
                .isInstanceOf(AppException.class)
                .extracting(e -> ((AppException) e).getErrorCode())
                .isEqualTo(ShadowingErrorCode.API_DICTATION_UNAVAILABLE);
        verify(storage, never()).store(any());
        verify(publisher, never()).publish(any());
    }

    @Test
    @DisplayName("Delete: xóa row + dọn cả file mp3 transcode")
    void deleteRemovesRowAndFiles() {
        var attempt = com.example.tnenglish.shadowingservice.entity.ShadowingAttempt.builder()
                .id(9L).userId(USER).lessonId(3L).sentenceId(7L)
                .audioUrl("/shadowing/audio/uuid-2.mp3")
                .status("COMPLETED").build();
        when(repository.findByIdAndUserId(9L, USER)).thenReturn(java.util.Optional.of(attempt));

        service.deleteAttempt(9L);

        verify(repository).delete(attempt);
        verify(storage).delete("uuid-2.mp3");
        verify(storage).delete("uuid-2.webm");
        verify(storage).delete("uuid-2.m4a");
    }

    @Test
    @DisplayName("Lấy attempt của người khác → ATTEMPT_NOT_FOUND")
    void cannotReadOthersAttempt() {
        when(repository.findByIdAndUserId(9L, USER)).thenReturn(java.util.Optional.empty());

        assertThatThrownBy(() -> service.getAttempt(9L))
                .isInstanceOf(AppException.class)
                .extracting(e -> ((AppException) e).getErrorCode())
                .isEqualTo(ShadowingErrorCode.ATTEMPT_NOT_FOUND);
    }
}
