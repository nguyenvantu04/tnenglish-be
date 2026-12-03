package com.example.tnenglish.dictationworker.service.impl;

import com.example.tnenglish.dictationworker.entity.DictationLesson;
import com.example.tnenglish.dictationworker.entity.DictationSentence;
import com.example.tnenglish.dictationworker.enums.DictationStatus;
import com.example.tnenglish.dictationworker.rabbitmq.message.DictationWordTiming;
import com.example.tnenglish.dictationworker.repository.DictationLessonRepository;
import com.example.tnenglish.dictationworker.service.MediaProcessingService;
import com.example.tnenglish.mediacore.AudioBoundaryQuality;
import com.example.tnenglish.mediacore.MediaSentence;
import com.example.tnenglish.mediacore.MediaWordTiming;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.web.server.ResponseStatusException;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Optional;

import static org.assertj.core.api.Assertions.*;
import static org.mockito.Mockito.*;

/** No server/database/provider calls: exercises the actual persistence/publication boundary with local files. */
class DictationAudioQualityServiceTest {
    @TempDir Path root;
    final DictationLessonRepository lessons=mock(DictationLessonRepository.class);
    final MediaProcessingService worker=mock(MediaProcessingService.class);
    final DictationWordTimingExpander timings=new DictationWordTimingExpander();
    DictationAudioQualityService service;
    DictationLesson lesson;
    DictationSentence sentence;
    Path media;

    @BeforeEach void setup() throws Exception {
        service=new DictationAudioQualityService(lessons,timings,worker);
        ReflectionTestUtils.setField(service,"uploadDir",root.toString());
        media=root.resolve("7/full.mp3"); Files.createDirectories(media.getParent()); Files.write(media,new byte[]{1,2,3});
        lesson=new DictationLesson(); lesson.setId(7L); lesson.setAudioUrl("dictation/7/full.mp3");
        sentence=DictationSentence.builder().lesson(lesson).orderIndex(0).startTime(0d).endTime(1.7)
                .transcript("Hello.").wordTimings(timings.toJson(List.of(new DictationWordTiming("Hello.",.5,1.5)))).build();
        lesson.getSentences().add(sentence);
        when(lessons.findByIdWithSentences(7L)).thenReturn(Optional.of(lesson));
        when(lessons.findForUpdate(7L)).thenReturn(Optional.of(lesson));
    }
    private List<MediaSentence> content() {
        return List.of(new MediaSentence(0,0,1.7,"Hello.",List.of(new MediaWordTiming("Hello.",.5,1.5))));
    }
    private void passingReport() throws Exception {
        lesson.setAudioQualityReport(AudioBoundaryQuality.toJson(new AudioBoundaryQuality.Report(AudioBoundaryQuality.VERSION,
                AudioBoundaryQuality.fingerprint(content()),AudioBoundaryQuality.mediaHash(media),"2026-11-28T00:00:00Z","PASS",List.of())));
    }
    private void conflict(org.assertj.core.api.ThrowableAssert.ThrowingCallable action) {
        assertThatThrownBy(action).isInstanceOfSatisfying(ResponseStatusException.class,e->assertThat(e.getStatusCode().value()).isEqualTo(409));
    }
    @Test void missingReportCannotPublish() { conflict(()->service.requirePublishable(lesson)); }
    @Test void currentReportCanPublishButNeverPublishesByItself() throws Exception {
        passingReport(); assertThatCode(()->service.requirePublishable(lesson)).doesNotThrowAnyException();
        assertThat(lesson.getStatus()).isEqualTo(DictationStatus.DRAFT); verifyNoInteractions(worker);
    }
    @Test void contentEditMarksReportStaleAndBlocksPublication() throws Exception {
        passingReport(); sentence.setEndTime(1.8);
        assertThat(service.report(7).issues()).extracting(AudioBoundaryQuality.Issue::code).contains("STALE_CONTENT");
        conflict(()->service.requirePublishable(lesson));
    }
    @Test void oldAlgorithmCannotRemainPassingInAdminReport() throws Exception {
        passingReport(); lesson.setAudioQualityReport(lesson.getAudioQualityReport().replace(AudioBoundaryQuality.VERSION,"old-algorithm"));
        assertThat(service.report(7).status()).isEqualTo("NEEDS_REVIEW");
        assertThat(service.report(7).issues()).extracting(AudioBoundaryQuality.Issue::code).contains("STALE_ALGORITHM");
        conflict(()->service.requirePublishable(lesson));
    }
    @Test void replacementAtSamePathBlocksPublication() throws Exception {
        passingReport(); Files.write(media,new byte[]{9,8,7}); conflict(()->service.requirePublishable(lesson));
        assertThat(service.report(7).issues()).extracting(AudioBoundaryQuality.Issue::code).contains("STALE_MEDIA");
    }
    @Test void separateSentenceFileIsNotCoveredByWholeFileReport() throws Exception {
        passingReport(); sentence.setAudioUrl("dictation/7/sentence-other.mp3"); conflict(()->service.requirePublishable(lesson));
    }
    @Test void publishedRecheckCannotWriteOrInvokeAlignment() {
        lesson.setStatus(DictationStatus.PUBLISHED); lesson.setAudioQualityReport("original");
        conflict(()->service.recheck(7)); assertThat(lesson.getAudioQualityReport()).isEqualTo("original"); verifyNoInteractions(worker);
    }
    @Test void draftRecheckLocksAndStoresOnlyReportNotProposalTimestamps() {
        var review=new AudioBoundaryQuality.Report(AudioBoundaryQuality.VERSION,"content","media","now","NEEDS_REVIEW",
                List.of(new AudioBoundaryQuality.Issue(1,"ACTIVE_AUDIO_AT_END","review")));
        when(worker.inspectStoredAlignment(eq(media.toAbsolutePath()),anyList())).thenReturn(review);
        assertThat(service.recheck(7)).isEqualTo(review);
        verify(lessons).findForUpdate(7L); verify(lessons,never()).findByIdWithSentences(anyLong());
        assertThat(AudioBoundaryQuality.fromJson(lesson.getAudioQualityReport())).isEqualTo(review);
        assertThat(sentence.getStartTime()).isZero(); assertThat(sentence.getEndTime()).isEqualTo(1.7);
        assertThat(sentence.getTranscript()).isEqualTo("Hello."); assertThat(lesson.getStatus()).isEqualTo(DictationStatus.DRAFT);
        verify(worker,never()).previewAlignment(any(),anyList());
    }
    @Test void traversalOrMissingAudioCannotBeCertified() throws Exception {
        passingReport(); lesson.setAudioUrl("dictation/7/../8/full.mp3"); conflict(()->service.requirePublishable(lesson));
        lesson.setAudioUrl("dictation/7/missing.mp3"); conflict(()->service.requirePublishable(lesson));
    }
}
