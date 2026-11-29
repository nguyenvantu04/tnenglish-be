package com.example.tnenglish.shadowingservice.catalog;

import com.example.tnenglish.shadowingservice.topics.ShadowingModuleTopics;
import com.example.tnenglish.common.topics.ModuleTopicStore;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;
import java.sql.ResultSet;
import java.util.List;
import static org.assertj.core.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

class ShadowingPublicationGateTest {
    final JdbcTemplate jdbc=mock(JdbcTemplate.class);
    final ShadowingModuleTopics topics=mock(ShadowingModuleTopics.class);
    final ModuleTopicStore store=mock(ModuleTopicStore.class);
    final ShadowingAudioQualityService quality=mock(ShadowingAudioQualityService.class);
    final ShadowingCatalogService service=spy(new ShadowingCatalogService(jdbc,topics,new ObjectMapper(),quality));
    @BeforeEach void setup() throws Exception {
        when(topics.store()).thenReturn(store);
        when(jdbc.query(contains("WITH(UPDLOCK,HOLDLOCK)"),org.mockito.ArgumentMatchers.<RowMapper<Long>>any(),eq(7L)))
                .thenAnswer(call->{var rs=mock(ResultSet.class);when(rs.getLong(1)).thenReturn(3L);return List.of(call.<RowMapper<Long>>getArgument(1).mapRow(rs,0));});
        var sentence=new ShadowingCatalogService.Sentence(1,0,0,1,null,"Hello.",1,List.of(),null);
        var lesson=new ShadowingCatalogService.Lesson(7,"Title",null,null,"/shadowing/catalog-media/lesson-7/full.mp3",null,"A1","DRAFT",null,2L,3,1,List.of(sentence),null,null);
        doReturn(lesson).when(service).get(7,true);
    }
    @Test void qualityConflictStopsPublicationBeforeAnyWrite() {
        doThrow(new ResponseStatusException(HttpStatus.CONFLICT,"needs review")).when(quality).requirePublishable(7);
        assertThatThrownBy(()->service.status(7,new ShadowingCatalogService.Status("PUBLISHED",3L),"admin"))
                .isInstanceOfSatisfying(ResponseStatusException.class,e->assertThat(e.getStatusCode().value()).isEqualTo(409));
        verify(jdbc,never()).update(anyString(),any(Object[].class));
        var order=inOrder(jdbc,quality);order.verify(jdbc).query(contains("WITH(UPDLOCK,HOLDLOCK)"),org.mockito.ArgumentMatchers.<RowMapper<Long>>any(),eq(7L));
        order.verify(quality).requirePublishable(7);
    }
    @Test void qualityIsCheckedAfterVersionLockBeforePublicationUpdate() {
        service.status(7,new ShadowingCatalogService.Status("PUBLISHED",3L),"admin");
        var order=inOrder(jdbc,quality);order.verify(jdbc).query(contains("WITH(UPDLOCK,HOLDLOCK)"),org.mockito.ArgumentMatchers.<RowMapper<Long>>any(),eq(7L));
        order.verify(quality).requirePublishable(7);order.verify(jdbc).update(startsWith("UPDATE shadowing_lessons SET status="),eq("PUBLISHED"),eq("PUBLISHED"),eq(7L));
    }
    @Test void unpublishingDoesNotRequireLegacyCertification() {
        service.status(7,new ShadowingCatalogService.Status("DRAFT",3L),"admin");verifyNoInteractions(quality);
    }
    @Test void wrongVersionCannotReachQualityOrPublicationWrite() {
        assertThatThrownBy(()->service.status(7,new ShadowingCatalogService.Status("PUBLISHED",2L),"admin")).isInstanceOf(ResponseStatusException.class);
        verifyNoInteractions(quality);verify(jdbc,never()).update(anyString(),any(Object[].class));
    }
}
