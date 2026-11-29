package com.example.tnenglish.dictationworker.service.impl;

import com.example.tnenglish.dictationworker.entity.*;
import com.example.tnenglish.dictationworker.enums.DictationStatus;
import com.example.tnenglish.dictationworker.mapper.DictationMapper;
import com.example.tnenglish.dictationworker.repository.*;
import com.example.tnenglish.dictationworker.controller.AdminAudioQualityErrors;
import org.junit.jupiter.api.Test;
import org.mockito.InOrder;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;
import java.util.Optional;
import static org.assertj.core.api.Assertions.*;
import static org.mockito.Mockito.*;

class DictationPublicationGateTest {
    final DictationLessonRepository repository=mock(DictationLessonRepository.class);
    final DictationAudioQualityService quality=mock(DictationAudioQualityService.class);
    final DictationMapper mapper=mock(DictationMapper.class);
    final DictationImplement service=new DictationImplement(repository,mock(DictationSentenceRepository.class),
            mock(DictationResultRepository.class),null,mapper,null,null,quality,null,null,null,null,null);
    private DictationLesson draft() {
        var lesson=new DictationLesson();lesson.setId(7L);lesson.setAudioUrl("dictation/7/full.mp3");
        lesson.getSentences().add(DictationSentence.builder().lesson(lesson).orderIndex(0).startTime(0d).endTime(1d).transcript("Hello.").build());
        when(repository.findForUpdate(7L)).thenReturn(Optional.of(lesson));when(repository.save(lesson)).thenReturn(lesson);return lesson;
    }
    @Test void rejectedQualityCannotPersistPublishedStatus() {
        var lesson=draft();doThrow(new ResponseStatusException(HttpStatus.CONFLICT,"needs review")).when(quality).requirePublishable(lesson);
        assertThatThrownBy(()->service.updateStatus(7L,DictationStatus.PUBLISHED)).isInstanceOf(ResponseStatusException.class);
        assertThat(lesson.getStatus()).isEqualTo(DictationStatus.DRAFT);verify(repository,never()).save(any());
        InOrder order=inOrder(repository,quality);order.verify(repository).findForUpdate(7L);order.verify(quality).requirePublishable(lesson);
    }
    @Test void acceptedQualityIsCheckedAfterLockBeforePublicationWrite() {
        var lesson=draft();service.updateStatus(7L,DictationStatus.PUBLISHED);
        InOrder order=inOrder(repository,quality);order.verify(repository).findForUpdate(7L);order.verify(quality).requirePublishable(lesson);order.verify(repository).save(lesson);
        assertThat(lesson.getStatus()).isEqualTo(DictationStatus.PUBLISHED);
    }
    @Test void unpublishingDoesNotRequireLegacyAudioCertification() {
        var lesson=draft();lesson.setStatus(DictationStatus.PUBLISHED);service.updateStatus(7L,DictationStatus.DRAFT);
        assertThat(lesson.getStatus()).isEqualTo(DictationStatus.DRAFT);verifyNoInteractions(quality);
    }
    @Test void actionableConflictRemains409NotGeneric500() {
        var response=new AdminAudioQualityErrors().status(new ResponseStatusException(HttpStatus.CONFLICT,"needs review"));
        assertThat(response.getStatusCode().value()).isEqualTo(409);assertThat(response.getBody()).isNotNull();
    }
}
