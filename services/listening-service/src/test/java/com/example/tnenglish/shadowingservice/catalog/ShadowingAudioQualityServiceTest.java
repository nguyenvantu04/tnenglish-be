package com.example.tnenglish.shadowingservice.catalog;

import com.example.tnenglish.listening.service.ShadowingAudioQualityService;
import com.example.tnenglish.mediacore.*;
import com.example.tnenglish.shadowingservice.operations.ShadowingRuntimeSettingsService;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.web.server.ResponseStatusException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.ResultSet;
import java.util.List;
import static org.assertj.core.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

/** Real row mappers, local media and mocked JDBC only; does not claim a SQL Server race test. */
class ShadowingAudioQualityServiceTest {
    @TempDir Path root;
    final JdbcTemplate jdbc=mock(JdbcTemplate.class);
    final MediaAudioPipeline pipeline=mock(MediaAudioPipeline.class);
    final ShadowingRuntimeSettingsService runtime=mock(ShadowingRuntimeSettingsService.class);
    final ObjectMapper json=new ObjectMapper();
    ShadowingAudioQualityService service;
    String report;
    String status="DRAFT";
    String audio="/shadowing/catalog-media/lesson-7/full.mp3";
    Path media;
    List<MediaSentence> content=List.of(new MediaSentence(0,0,1.7,"Hello.",List.of(new MediaWordTiming("Hello.",.5,1.5))));

    @BeforeEach void setup() throws Exception {
        media=root.resolve("lesson-7/full.mp3");Files.createDirectories(media.getParent());Files.write(media,new byte[]{1,2,3});
        service=new ShadowingAudioQualityService(jdbc,pipeline,runtime,json,root.toString());
        when(jdbc.query(anyString(),org.mockito.ArgumentMatchers.<RowMapper<Object>>any(),any(Object[].class))).thenAnswer(call->{
            String sql=call.getArgument(0);RowMapper<Object> mapper=call.getArgument(1);ResultSet rs=mock(ResultSet.class);
            if(sql.contains("WITH(UPDLOCK,HOLDLOCK)")) {when(rs.getLong(1)).thenReturn(3L);}
            else if(sql.startsWith("SELECT audio_url")) {
                when(rs.getString(1)).thenReturn(audio);when(rs.getString(2)).thenReturn(report);
                when(rs.getLong(3)).thenReturn(3L);when(rs.getString(4)).thenReturn(status);
            } else if(sql.startsWith("SELECT order_index")) {
                var s=content.getFirst();when(rs.getInt(1)).thenReturn(s.orderIndex());when(rs.getDouble(2)).thenReturn(s.startTime());
                when(rs.getDouble(3)).thenReturn(s.endTime());when(rs.getString(4)).thenReturn(s.transcript());
                when(rs.getString(5)).thenReturn(json.writeValueAsString(s.wordTimings()));
            } else throw new AssertionError("Unexpected read: "+sql);
            return List.of(mapper.mapRow(rs,0));
        });
    }
    private void passingReport() throws Exception {
        report=AudioBoundaryQuality.toJson(new AudioBoundaryQuality.Report(AudioBoundaryQuality.VERSION,
                AudioBoundaryQuality.fingerprint(content),AudioBoundaryQuality.mediaHash(media),"2026-11-28T00:00:00Z","PASS",List.of()));
    }
    private void conflict(org.assertj.core.api.ThrowableAssert.ThrowingCallable call) {
        assertThatThrownBy(call).isInstanceOfSatisfying(ResponseStatusException.class,e->assertThat(e.getStatusCode().value()).isEqualTo(409));
    }
    @Test void missingReportCannotPublish() {conflict(()->service.requirePublishable(7));verifyNoInteractions(pipeline);}
    @Test void validReportDoesNotWriteOrPublishAnything() throws Exception {
        passingReport();assertThatCode(()->service.requirePublishable(7)).doesNotThrowAnyException();
        assertThat(service.report(7).passed()).isTrue();verify(jdbc,never()).update(anyString(),any(Object[].class));
    }
    @Test void changedContentIsVisibleAndCannotPublish() throws Exception {
        passingReport();content=List.of(new MediaSentence(0,0,1.8,"Hello.",content.getFirst().wordTimings()));
        assertThat(service.report(7).issues()).extracting(AudioBoundaryQuality.Issue::code).contains("STALE_CONTENT");
        conflict(()->service.requirePublishable(7));
    }
    @Test void oldAlgorithmIsVisibleAsReviewNotStalePass() throws Exception {
        passingReport();report=report.replace(AudioBoundaryQuality.VERSION,"old-algorithm");
        assertThat(service.report(7).status()).isEqualTo("NEEDS_REVIEW");
        assertThat(service.report(7).issues()).extracting(AudioBoundaryQuality.Issue::code).contains("STALE_ALGORITHM");
        conflict(()->service.requirePublishable(7));
    }
    @Test void changedMediaAtSamePathCannotPublish() throws Exception {
        passingReport();Files.write(media,new byte[]{8,9});conflict(()->service.requirePublishable(7));
        assertThat(service.report(7).issues()).extracting(AudioBoundaryQuality.Issue::code).contains("STALE_MEDIA");
    }
    @Test void staleOrMissingExpectedVersionCannotRunInferenceOrWrite() {
        conflict(()->service.recheck(7,null));conflict(()->service.recheck(7,2L));
        verifyNoInteractions(pipeline,runtime);verify(jdbc,never()).update(anyString(),any(Object[].class));
        verify(jdbc,times(2)).query(contains("WITH(UPDLOCK,HOLDLOCK)"),org.mockito.ArgumentMatchers.<RowMapper<Object>>any(),eq(7L));
    }
    @Test void publishedRecheckIsRejectedBeforeInference() {
        status="PUBLISHED";conflict(()->service.recheck(7,3L));verifyNoInteractions(pipeline,runtime);
        verify(jdbc,never()).update(anyString(),any(Object[].class));
    }
    @Test void externalOrEscapingPathCannotBeCertified() throws Exception {
        passingReport();audio="https://example.com/full.mp3";conflict(()->service.requirePublishable(7));
        audio="/shadowing/catalog-media/../secret.mp3";conflict(()->service.requirePublishable(7));
    }
}
