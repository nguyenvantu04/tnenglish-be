package com.example.tnenglish.dictationworker.topics;

import com.example.tnenglish.dictationworker.entity.DictationLesson;
import jakarta.persistence.EntityManager;
import jakarta.persistence.TypedQuery;
import org.junit.jupiter.api.Test;
import org.springframework.web.server.ResponseStatusException;
import java.util.List;
import static org.assertj.core.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

class DictationTopicContractTest {
    @Test void noopRetiredAssignmentAndClearAdvanceTokenWithoutTouchingContent() {
        EntityManager em=mock(EntityManager.class);
        var integration=mock(DictationTopicIntegration.class);
        var projection=mock(DictationTopicProjection.class);
        var lesson=new DictationLesson();
        var row=new DictationLessonTopic(9); row.setTopicId(4L);
        when(em.find(eq(DictationLesson.class),eq(9L),any(jakarta.persistence.LockModeType.class))).thenReturn(lesson);
        when(em.find(DictationLessonTopic.class,9L)).thenReturn(row);
        var query=mock(jakarta.persistence.Query.class);
        when(em.createQuery(startsWith("update DictationLessonTopic"))).thenReturn(query);
        when(query.setParameter(anyString(),any())).thenReturn(query);
        when(query.executeUpdate()).thenReturn(1);
        var controller=new DictationTopicsController(em,integration,projection);
        controller.save(9,new DictationTopicsController.Draft(4L,0L));
        verifyNoInteractions(integration,projection);
        verify(query).executeUpdate();
        verify(em,never()).merge(any());
        controller.save(9,new DictationTopicsController.Draft(null,0L));
        assertThat(row.getTopicId()).isNull();
        verify(integration).validate(List.of());
        verify(projection).resolve(List.of());
        verify(em,never()).remove(any());
    }
    @Test void staleEditorCannotReplaceExistingAssociation() {
        EntityManager em=mock(EntityManager.class);
        var integration=mock(DictationTopicIntegration.class);
        var projection=mock(DictationTopicProjection.class);
        var row=new DictationLessonTopic(9); row.setTopicId(4L);
        when(em.find(eq(DictationLesson.class),eq(9L),any(jakarta.persistence.LockModeType.class))).thenReturn(new DictationLesson());
        when(em.find(DictationLessonTopic.class,9L)).thenReturn(row);
        assertThatThrownBy(()->new DictationTopicsController(em,integration,projection).save(9,new DictationTopicsController.Draft(null,3L)))
            .isInstanceOfSatisfying(ResponseStatusException.class,e->assertThat(e.getStatusCode().value()).isEqualTo(409));
        assertThat(row.getTopicId()).isEqualTo(4L);
        verify(em,never()).flush();
    }
    @Test void invalidPaginationAndIdsNeverQueryTheDatabase() {
        EntityManager em=mock(EntityManager.class);
        var controller=new DictationPublicTopicsController(em);
        assertThatThrownBy(()->controller.topics(-1,20)).isInstanceOf(ResponseStatusException.class);
        assertThatThrownBy(()->controller.topics(0,51)).isInstanceOf(ResponseStatusException.class);
        assertThatThrownBy(()->controller.lessons(0,0,20)).isInstanceOf(ResponseStatusException.class);
        verifyNoInteractions(em);
    }
}
