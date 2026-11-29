package com.example.tnenglish.dictationworker.service.impl;

import com.example.tnenglish.dictationworker.entity.DictationLesson;
import com.example.tnenglish.dictationworker.enums.DictationStatus;
import com.example.tnenglish.dictationworker.rabbitmq.message.DictationProcessingCompletedMessage;
import com.example.tnenglish.dictationworker.rabbitmq.message.DictationSentencePayload;
import com.example.tnenglish.dictationworker.rabbitmq.message.DictationWordTiming;
import com.example.tnenglish.dictationworker.repository.DictationLessonRepository;
import com.example.tnenglish.mediacore.AudioBoundaryQuality;
import org.junit.jupiter.api.Test;
import java.util.List;
import java.util.Optional;
import static org.assertj.core.api.Assertions.*;
import static org.mockito.Mockito.*;

class DictationProcessingQualityTest {
    final DictationLessonRepository lessons=mock(DictationLessonRepository.class);
    final DictationProcessingImplement service=new DictationProcessingImplement(lessons,new DictationWordTimingExpander());
    private DictationLesson processing() {
        var lesson=new DictationLesson();lesson.setId(7L);lesson.setStatus(DictationStatus.PROCESSING);
        when(lessons.findForUpdate(7L)).thenReturn(Optional.of(lesson));return lesson;
    }
    private DictationProcessingCompletedMessage message() {
        return DictationProcessingCompletedMessage.completed(7L,"admin","dictation/7/full.mp3",null,true,
                List.of(new DictationSentencePayload(0,0d,1.7,null,"Hello.",List.of(new DictationWordTiming("Hello.",.5,1.5)))));
    }
    @Test void workerReportIsPersistedVerbatimWithDraftContent() {
        var lesson=processing();String report="{\"algorithm\":\"spoken-acoustic-v1\",\"status\":\"NEEDS_REVIEW\",\"issues\":[]}";
        assertThat(service.saveProcessedResults(message().withQuality(report))).isEqualTo(DictationStatus.DRAFT);
        assertThat(lesson.getAudioQualityReport()).isEqualTo(report);assertThat(lesson.getSentences()).hasSize(1);
        assertThat(lesson.getSentences().getFirst().getTranscript()).isEqualTo("Hello.");
        verify(lessons).findForUpdate(7L);verify(lessons).save(lesson);
    }
    @Test void legacyProducerWithoutReportNeverCertifiesImport() {
        var lesson=processing();service.saveProcessedResults(message());
        var quality=AudioBoundaryQuality.fromJson(lesson.getAudioQualityReport());
        assertThat(quality.passed()).isFalse();assertThat(quality.issues()).extracting(AudioBoundaryQuality.Issue::code).contains("MISSING_WORKER_REPORT");
    }
    @Test void duplicateSuccessOrFailureCannotOverwritePublishedOrReviewedDraft() {
        for(var status:List.of(DictationStatus.PUBLISHED,DictationStatus.DRAFT,DictationStatus.REVOKED)) {
            var lesson=processing();lesson.setStatus(status);lesson.setAudioQualityReport("reviewed");
            assertThat(service.saveProcessedResults(message())).isEqualTo(status);
            assertThat(service.saveProcessedResults(DictationProcessingCompletedMessage.failed(7L,"admin","late failure"))).isEqualTo(status);
            assertThat(lesson.getAudioQualityReport()).isEqualTo("reviewed");assertThat(lesson.getAudioUrl()).isNull();
        }
        verify(lessons,never()).save(any());
    }
    @Test void publicationAndRecheckSharePessimisticLessonLockContract() throws Exception {
        var method=DictationLessonRepository.class.getMethod("findForUpdate",Long.class);
        assertThat(method.getAnnotation(org.springframework.data.jpa.repository.Lock.class).value())
                .isEqualTo(jakarta.persistence.LockModeType.PESSIMISTIC_WRITE);
        assertThat(DictationAudioQualityService.class.getMethod("recheck",long.class)
                .getAnnotation(org.springframework.transaction.annotation.Transactional.class)).isNotNull();
        assertThat(DictationImplement.class.getMethod("updateStatus",Long.class,DictationStatus.class)
                .getAnnotation(org.springframework.transaction.annotation.Transactional.class)).isNotNull();
    }
}
