package com.example.tnenglish.listening.service;

import com.example.tnenglish.mediacore.AcousticBoundaryRefiner;
import com.example.tnenglish.mediacore.AudioBoundaryQuality;
import com.example.tnenglish.mediacore.AudioQualityReview;
import com.example.tnenglish.common.audio.AudioReviewStore;
import com.example.tnenglish.mediacore.MediaAudioPipeline;
import com.example.tnenglish.mediacore.MediaSentence;
import com.example.tnenglish.mediacore.MediaWordTiming;
import com.example.tnenglish.mediacore.Wav2Vec2Aligner;
import com.example.tnenglish.listening.service.ShadowingRuntimeSettingsService;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;

/** Admin-only local re-alignment; never transcribes, publishes or replaces lesson media. */
@Service
public class ShadowingAudioQualityService {
    private final JdbcTemplate jdbc;
    private final MediaAudioPipeline pipeline;
    private final ShadowingRuntimeSettingsService runtime;
    private final ObjectMapper mapper;
    private final Path root;

    public ShadowingAudioQualityService(@org.springframework.beans.factory.annotation.Qualifier("shadowingJdbc") JdbcTemplate jdbc, MediaAudioPipeline pipeline, ShadowingRuntimeSettingsService runtime,
            ObjectMapper mapper, @Value("${app.shadowing.catalog-media-dir:./uploads/shadowing/catalog}") String root) {
        this.jdbc=jdbc; this.pipeline=pipeline; this.runtime=runtime; this.mapper=mapper;
        this.root=Path.of(root).toAbsolutePath().normalize();
    }
    public record Preview(List<MediaSentence> sentences, AudioBoundaryQuality.Report quality) {}
    private record Snapshot(String audio, String report, long version, String status, List<MediaSentence> sentences) {}

    @Transactional(transactionManager = "shadowingTransactions", readOnly=true)
    public AudioBoundaryQuality.Report report(long id) {
        Snapshot current=snapshot(id);
        var report=AudioBoundaryQuality.fromJson(current.report());
        if (report!=null && !AudioBoundaryQuality.VERSION.equals(report.algorithm()))
            return new AudioBoundaryQuality.Report(report.algorithm(),report.contentHash(),report.mediaSha256(),report.checkedAt(),
                    "NEEDS_REVIEW",List.of(new AudioBoundaryQuality.Issue(0,"STALE_ALGORITHM","Phiên bản kiểm định đã cũ; cần kiểm định lại")));
        if (report!=null && !AudioBoundaryQuality.fingerprint(current.sentences()).equals(report.contentHash())) {
            return new AudioBoundaryQuality.Report(report.algorithm(),report.contentHash(),report.mediaSha256(),report.checkedAt(),
                    "NEEDS_REVIEW",List.of(new AudioBoundaryQuality.Issue(0,"STALE_CONTENT","Nội dung hoặc mốc câu đã đổi; cần kiểm định lại")));
        }
        if (report!=null) {
            try {
                if (!AudioBoundaryQuality.mediaHash(resolve(current.audio())).equals(report.mediaSha256())) throw new IllegalStateException();
            } catch (Exception ex) {
                return new AudioBoundaryQuality.Report(report.algorithm(),report.contentHash(),report.mediaSha256(),report.checkedAt(),
                        "NEEDS_REVIEW",List.of(new AudioBoundaryQuality.Issue(0,"STALE_MEDIA","Audio đã đổi hoặc không đọc được; cần kiểm định lại")));
            }
        }
        return report;
    }

    @Transactional(transactionManager = "shadowingTransactions", readOnly=true)
    public Preview preview(long id) {
        Snapshot stored=snapshot(id);
        Path media=resolve(stored.audio());
        var config=runtime.mediaPipelineConfig();
        float[] pcm=pipeline.safeDecodePcm16k(media,config.effectiveFfmpegPath());
        try (Wav2Vec2Aligner aligner=new Wav2Vec2Aligner(config.forcedAlignmentModelPath(),config.forcedAlignmentEnabled(),false)) {
            var detail=aligner.alignDetailed(stored.sentences(),pcm,true);
            var predicted=AcousticBoundaryRefiner.refine(detail.sentences(),pcm);
            return new Preview(predicted,AudioBoundaryQuality.inspect(predicted,pcm,media,detail.problems()));
        }
    }

    @Transactional(transactionManager = "shadowingTransactions", readOnly=true)
    public com.example.tnenglish.mediacore.SentenceAlignmentPreview.Result previewSentence(long id, int number,
            com.example.tnenglish.mediacore.SentenceAlignmentPreview.Request request) {
        Snapshot stored = snapshot(id);
        if (request == null || request.expectedVersion() == null || request.expectedVersion() != stored.version())
            throw conflict("Nội dung đã đổi; tải lại trước khi đề xuất");
        if (number < 1 || number > stored.sentences().size())
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy câu");
        var config = runtime.mediaPipelineConfig();
        Path media = resolve(stored.audio());
        float[] pcm = pipeline.safeDecodePcm16k(media, config.effectiveFfmpegPath());
        try (Wav2Vec2Aligner aligner = new Wav2Vec2Aligner(config.forcedAlignmentModelPath(), config.forcedAlignmentEnabled(), false)) {
            var alignment = aligner.alignSentenceDetailed(stored.sentences(), number - 1, pcm);
            return com.example.tnenglish.mediacore.SentenceAlignmentPreview.create(stored.sentences(), number - 1, pcm, media, alignment);
        } catch (IllegalArgumentException | IllegalStateException | java.io.IOException ex) {
            throw conflict(ex.getMessage());
        }
    }

    @Transactional("shadowingTransactions")
    public AudioBoundaryQuality.Report recheck(long id, Long expectedVersion) {
        var locks=jdbc.query("SELECT content_version FROM shadowing.shadowing_lessons WITH(UPDLOCK,HOLDLOCK) WHERE id=?",(rs,i)->rs.getLong(1),id);
        if (locks.isEmpty()) throw new ResponseStatusException(HttpStatus.NOT_FOUND);
        if (expectedVersion==null || locks.getFirst().longValue()!=expectedVersion) throw conflict("Nội dung đã đổi; tải lại trước khi kiểm định");
        Snapshot stored=snapshot(id);
        if (!"DRAFT".equals(stored.status())) throw conflict("Chỉ kiểm định lại bản nháp");
        Path media=resolve(stored.audio());
        var config=runtime.mediaPipelineConfig();
        float[] pcm=pipeline.safeDecodePcm16k(media,config.effectiveFfmpegPath());
        AudioBoundaryQuality.Report report;
        try (Wav2Vec2Aligner aligner=new Wav2Vec2Aligner(config.forcedAlignmentModelPath(),config.forcedAlignmentEnabled(),false)) {
            var detail=aligner.alignDetailed(stored.sentences(),pcm,true);
            report=AudioBoundaryQuality.inspectStored(stored.sentences(),detail,pcm,media);
        }
        new AudioReviewStore(jdbc, "shadowing").invalidate(id);
        jdbc.update("UPDATE shadowing.shadowing_lessons SET audio_quality_report=? WHERE id=? AND content_version=?",
                AudioBoundaryQuality.toJson(report),id,stored.version());
        return report;
    }

    @Transactional(transactionManager = "shadowingTransactions", readOnly=true)
    public AudioQualityReview.State reviewState(long id) {
        var report=report(id);
        String token=AudioQualityReview.token(report);
        boolean eligible=AudioQualityReview.reviewable(report);
        var approved=new AudioReviewStore(jdbc, "shadowing").current(id,token);
        return new AudioQualityReview.State(report,eligible,token,eligible && approved!=null
                ? new AudioQualityReview.Approval(approved.reviewer(),approved.reviewedAt(),approved.note()) : null, null);
    }

    @Transactional("shadowingTransactions")
    public AudioQualityReview.State approve(long id, AudioQualityReview.Request request, String actor) {
        var locks=jdbc.query("SELECT content_version FROM shadowing.shadowing_lessons WITH(UPDLOCK,HOLDLOCK) WHERE id=?",(rs,i)->rs.getLong(1),id);
        if (locks.isEmpty()) throw new ResponseStatusException(HttpStatus.NOT_FOUND);
        if (request==null || request.expectedVersion()==null || locks.getFirst().longValue()!=request.expectedVersion())
            throw conflict("Nội dung đã đổi; tải lại trước khi duyệt");
        Snapshot stored=snapshot(id);
        if (!"DRAFT".equals(stored.status())) throw conflict("Chỉ duyệt bản nháp đã lưu");
        var report=AudioBoundaryQuality.fromJson(stored.report());
        try {
            AudioQualityReview.requireCurrent(report,stored.sentences(),resolve(stored.audio()));
            AudioQualityReview.requireConfirmation(report,request.reportToken(),request.checkedIssues(),request.note());
            new AudioReviewStore(jdbc, "shadowing").approve(id,AudioQualityReview.token(report),AudioBoundaryQuality.toJson(report),actor,request.note());
        } catch (IllegalStateException ex) { throw conflict(ex.getMessage()); }
        return reviewState(id);
    }

    public void requirePublishable(long id) {
        Snapshot stored=snapshot(id);
        try {
            var report=AudioBoundaryQuality.fromJson(stored.report());
            AudioQualityReview.requireCurrent(report,stored.sentences(),resolve(stored.audio()));
            if (!report.passed() && !(AudioQualityReview.reviewable(report)
                    && new AudioReviewStore(jdbc, "shadowing").current(id,AudioQualityReview.token(report))!=null))
                throw new IllegalStateException(report.summary());
        }
        catch (IllegalStateException ex) { throw conflict(ex.getMessage()); }
    }
    /** Called inside the catalog write transaction; metadata does not enter the fingerprint. */
    public String contentFingerprint(long id) {
        return AudioBoundaryQuality.fingerprint(snapshot(id).sentences());
    }

    private Snapshot snapshot(long id) {
        var rows=jdbc.query("SELECT audio_url,audio_quality_report,content_version,status FROM shadowing.shadowing_lessons WHERE id=?",
                (rs,i)->new Snapshot(rs.getString(1),rs.getString(2),rs.getLong(3),rs.getString(4),List.of()),id);
        if (rows.isEmpty()) throw new ResponseStatusException(HttpStatus.NOT_FOUND,"Không tìm thấy bài Shadowing");
        List<MediaSentence> sentences=jdbc.query("SELECT order_index,start_time,end_time,transcript,word_timings FROM shadowing.shadowing_sentences WHERE lesson_id=? AND archived=0 ORDER BY order_index,id",
                (rs,i)->new MediaSentence(rs.getInt(1),rs.getDouble(2),rs.getDouble(3),rs.getString(4),readTimings(rs.getString(5))),id);
        Snapshot s=rows.getFirst(); return new Snapshot(s.audio(),s.report(),s.version(),s.status(),sentences);
    }
    private List<MediaWordTiming> readTimings(String json) {
        if (json==null || json.isBlank()) return List.of();
        try { return mapper.readValue(json,new TypeReference<List<MediaWordTiming>>(){}); }
        catch (Exception ex) { return List.of(); }
    }
    private Path resolve(String raw) {
        String prefix="/shadowing/catalog-media/";
        if (raw==null || !raw.startsWith(prefix) || raw.contains("..") || raw.contains("\\")) throw conflict("Cần audio nội bộ để kiểm định");
        Path media=root.resolve(raw.substring(prefix.length())).normalize();
        try {
            if (!Files.isRegularFile(media) || !media.toRealPath().startsWith(root.toRealPath())) throw conflict("Không tìm thấy audio kiểm định");
        } catch (java.io.IOException ex) { throw conflict("Không đọc được audio kiểm định"); }
        return media;
    }
    private static ResponseStatusException conflict(String message) { return new ResponseStatusException(HttpStatus.CONFLICT,message); }
}
