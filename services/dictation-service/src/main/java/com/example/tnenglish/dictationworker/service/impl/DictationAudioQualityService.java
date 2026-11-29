package com.example.tnenglish.dictationworker.service.impl;

import com.example.tnenglish.dictationworker.entity.DictationLesson;
import com.example.tnenglish.dictationworker.rabbitmq.message.DictationSentencePayload;
import com.example.tnenglish.dictationworker.rabbitmq.message.DictationWordTiming;
import com.example.tnenglish.dictationworker.repository.DictationLessonRepository;
import com.example.tnenglish.dictationworker.service.MediaProcessingService;
import com.example.tnenglish.mediacore.AudioBoundaryQuality;
import com.example.tnenglish.mediacore.AudioQualityReview;
import com.example.tnenglish.common.audio.AudioReviewStore;
import org.springframework.jdbc.core.JdbcTemplate;
import com.example.tnenglish.mediacore.MediaSentence;
import com.example.tnenglish.mediacore.MediaWordTiming;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;

/** Admin-only diagnostics. Preview never modifies transcripts/timestamps or invokes paid STT. */
@Service
@RequiredArgsConstructor
public class DictationAudioQualityService {
    private final DictationLessonRepository lessons;
    private final DictationWordTimingExpander timings;
    private final MediaProcessingService worker;
    private final JdbcTemplate jdbc;
    @Value("${app.dictation.upload-dir:./uploads/dictation}")
    private String uploadDir;

    public record Preview(List<MediaSentence> sentences, AudioBoundaryQuality.Report quality) {}

    @Transactional(readOnly=true)
    public AudioBoundaryQuality.Report report(long id) {
        DictationLesson lesson=find(id);
        AudioBoundaryQuality.Report stored=AudioBoundaryQuality.fromJson(lesson.getAudioQualityReport());
        if (stored!=null && !AudioBoundaryQuality.VERSION.equals(stored.algorithm()))
            return new AudioBoundaryQuality.Report(stored.algorithm(),stored.contentHash(),stored.mediaSha256(),stored.checkedAt(),
                    "NEEDS_REVIEW",List.of(new AudioBoundaryQuality.Issue(0,"STALE_ALGORITHM","Phiên bản kiểm định đã cũ; cần kiểm định lại")));
        if (stored!=null && !AudioBoundaryQuality.fingerprint(mediaSentences(lesson)).equals(stored.contentHash())) {
            return new AudioBoundaryQuality.Report(stored.algorithm(),stored.contentHash(),stored.mediaSha256(),stored.checkedAt(),
                    "NEEDS_REVIEW",List.of(new AudioBoundaryQuality.Issue(0,"STALE_CONTENT","Nội dung hoặc mốc câu đã đổi; cần kiểm định lại")));
        }
        if (stored!=null) {
            try {
                if (!AudioBoundaryQuality.mediaHash(resolve(lesson)).equals(stored.mediaSha256())) throw new IllegalStateException();
            } catch (Exception ex) {
                return new AudioBoundaryQuality.Report(stored.algorithm(),stored.contentHash(),stored.mediaSha256(),stored.checkedAt(),
                        "NEEDS_REVIEW",List.of(new AudioBoundaryQuality.Issue(0,"STALE_MEDIA","Audio đã đổi hoặc không đọc được; cần kiểm định lại")));
            }
        }
        return stored;
    }

    @Transactional(readOnly=true)
    public Preview preview(long id) {
        DictationLesson lesson=find(id);
        return worker.previewAlignment(resolve(lesson), payloads(lesson));
    }

    @Transactional(readOnly=true)
    public com.example.tnenglish.mediacore.SentenceAlignmentPreview.Result previewSentence(long id, int number,
            com.example.tnenglish.mediacore.SentenceAlignmentPreview.Request request) {
        DictationLesson lesson = find(id);
        if (request == null || lesson.getUpdatedAt() == null
                || !lesson.getUpdatedAt().toString().equals(request.expectedRevision()))
            throw conflict("Nội dung đã đổi; tải lại trước khi đề xuất");
        var stored = payloads(lesson);
        if (number < 1 || number > stored.size()) throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy câu");
        // Báo cáo toàn bài không đủ để đề xuất trên file audio riêng; không căn nhầm nguồn.
        if (stored.stream().anyMatch(s -> s.audioUrl() != null && !s.audioUrl().isBlank()
                && !s.audioUrl().equals(lesson.getAudioUrl()))) throw conflict("Chưa hỗ trợ đề xuất cho audio riêng từng câu");
        try {
            return worker.previewSentenceAlignment(resolve(lesson), stored, number - 1);
        } catch (IllegalArgumentException | IllegalStateException | java.io.IOException ex) {
            throw conflict(ex.getMessage());
        }
    }

    /** Validate the STORED windows, do not silently apply predicted windows or replace audio. */
    @Transactional
    public AudioBoundaryQuality.Report recheck(long id) {
        DictationLesson lesson=lessons.findForUpdate(id).orElseThrow(()->new ResponseStatusException(HttpStatus.NOT_FOUND));
        if (lesson.getStatus()!=com.example.tnenglish.dictationworker.enums.DictationStatus.DRAFT)
            throw conflict("Chỉ kiểm định lại bản nháp; không chỉnh bài đã xuất bản");
        AudioBoundaryQuality.Report report=worker.inspectStoredAlignment(resolve(lesson),payloads(lesson));
        new AudioReviewStore(jdbc).invalidate(id);
        lesson.setAudioQualityReport(AudioBoundaryQuality.toJson(report));
        return report;
    }

    /** Caller holds the lesson write lock. Keep history, revoke only the active approval. */
    public void invalidateReview(long id) { new AudioReviewStore(jdbc).invalidate(id); }

    /** Excludes editorial metadata: approval certifies speech, cue content and timing only. */
    public String contentFingerprint(DictationLesson lesson) {
        return AudioBoundaryQuality.fingerprint(mediaSentences(lesson));
    }

    @Transactional(readOnly=true)
    public AudioQualityReview.State reviewState(long id) {
        var current = report(id);
        String token = AudioQualityReview.token(current);
        var approved = new AudioReviewStore(jdbc).current(id, token);
        boolean eligible = AudioQualityReview.reviewable(current);
        DictationLesson lesson = find(id);
        if (lesson.getSentences().stream().anyMatch(s -> s.getAudioUrl()!=null && !s.getAudioUrl().isBlank()
                && !s.getAudioUrl().equals(lesson.getAudioUrl()))) eligible = false;
        return new AudioQualityReview.State(current, eligible, token, eligible && approved != null
                ? new AudioQualityReview.Approval(approved.reviewer(), approved.reviewedAt(), approved.note()) : null,
                lesson.getUpdatedAt()==null ? null : lesson.getUpdatedAt().toString());
    }

    @Transactional
    public AudioQualityReview.State approve(long id, AudioQualityReview.Request request, String actor) {
        DictationLesson lesson=lessons.findForUpdate(id).orElseThrow(()->new ResponseStatusException(HttpStatus.NOT_FOUND));
        if (lesson.getStatus()!=com.example.tnenglish.dictationworker.enums.DictationStatus.DRAFT || request==null)
            throw conflict("Chỉ duyệt bản nháp đã lưu");
        if (lesson.getUpdatedAt()==null || !lesson.getUpdatedAt().toString().equals(request.expectedRevision()))
            throw conflict("Nội dung đã đổi; tải lại trước khi duyệt");
        var stored=AudioBoundaryQuality.fromJson(lesson.getAudioQualityReport());
        try {
            AudioQualityReview.requireCurrent(stored,mediaSentences(lesson),resolve(lesson));
            AudioQualityReview.requireConfirmation(stored,request.reportToken(),request.checkedIssues(),request.note());
            if (!reviewState(id).reviewable()) throw new IllegalStateException("Báo cáo không bao phủ audio từng câu");
            new AudioReviewStore(jdbc).approve(id,AudioQualityReview.token(stored),AudioBoundaryQuality.toJson(stored),actor,request.note());
        } catch (IllegalStateException ex) { throw conflict(ex.getMessage()); }
        return reviewState(id);
    }

    public void requirePublishable(DictationLesson lesson) {
        // A full-file report does not certify separate sentence files used by a manual lesson.
        if (lesson.getSentences().stream().anyMatch(s->s.getAudioUrl()!=null && !s.getAudioUrl().isBlank()
                && !s.getAudioUrl().equals(lesson.getAudioUrl())))
            throw conflict("Cần kiểm định riêng audio từng câu; báo cáo audio toàn bài không bao phủ các file này");
        // Legacy/manual content is also unverified, but an existing published lesson is never revoked here.
        try {
            var report=AudioBoundaryQuality.fromJson(lesson.getAudioQualityReport());
            AudioQualityReview.requireCurrent(report,mediaSentences(lesson),resolve(lesson));
            if (!report.passed() && !(AudioQualityReview.reviewable(report)
                    && new AudioReviewStore(jdbc).current(lesson.getId(),AudioQualityReview.token(report))!=null))
                throw new IllegalStateException(report.summary());
        }
        catch (IllegalStateException ex) { throw conflict(ex.getMessage()); }
    }

    private DictationLesson find(long id) {
        return lessons.findByIdWithSentences(id).orElseThrow(()->new ResponseStatusException(HttpStatus.NOT_FOUND,"Không tìm thấy bài nghe"));
    }
    private Path resolve(DictationLesson lesson) {
        Path root=Path.of(uploadDir).toAbsolutePath().normalize();
        String raw=lesson.getAudioUrl();
        // Runtime root is uploads/dictation; stored legacy URL is dictation/{id}/full.mp3.
        String expected="dictation/"+lesson.getId()+"/";
        if (raw==null || !raw.startsWith(expected) || raw.contains("..") || raw.contains("\\"))
            throw conflict("Cần file audio nội bộ để kiểm định trước khi xuất bản");
        Path file=root.resolve(raw.substring("dictation/".length())).normalize();
        try {
            if (!Files.isRegularFile(file) || !file.toRealPath().startsWith(root.toRealPath())) throw conflict("Không tìm thấy audio kiểm định");
        } catch (java.io.IOException ex) { throw conflict("Không đọc được audio kiểm định"); }
        return file;
    }
    private List<DictationSentencePayload> payloads(DictationLesson lesson) {
        return lesson.getSentences().stream().map(s->new DictationSentencePayload(s.getOrderIndex(),s.getStartTime(),s.getEndTime(),
                s.getAudioUrl(),s.getTranscript(),timings.fromJson(s.getWordTimings()))).toList();
    }
    private List<MediaSentence> mediaSentences(DictationLesson lesson) {
        return payloads(lesson).stream().map(s->new MediaSentence(s.orderIndex(),s.startTime(),s.endTime(),s.transcript(),
                s.wordTimings().stream().map(w->new MediaWordTiming(w.text(),w.start(),w.end())).toList())).toList();
    }
    private static ResponseStatusException conflict(String message) { return new ResponseStatusException(HttpStatus.CONFLICT,message); }
}
