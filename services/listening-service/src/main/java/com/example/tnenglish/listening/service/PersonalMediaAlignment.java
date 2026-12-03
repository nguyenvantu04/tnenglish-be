package com.example.tnenglish.listening.service;

import com.example.tnenglish.listening.repository.PersonalMediaDb;
import com.example.tnenglish.listening.storage.PersonalMediaFiles;

import com.example.tnenglish.mediacore.*;
import com.example.tnenglish.listening.service.ShadowingRuntimeSettingsService;
import org.springframework.stereotype.Service;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.*;
import java.util.concurrent.Semaphore;
import static com.example.tnenglish.listening.repository.PersonalMediaDb.*;

/** Đề xuất căn thời gian bằng model cục bộ như Admin; không gọi STT, không sửa dữ liệu đã lưu. */
@Service
public class PersonalMediaAlignment {
    private final PersonalMediaLibrary library;
    private final PersonalMediaDb db;
    private final PersonalMediaFiles files;
    private final MediaAudioPipeline pipeline;
    private final ShadowingRuntimeSettingsService settings;
    private final Semaphore slot = new Semaphore(1);
    public PersonalMediaAlignment(PersonalMediaLibrary library, PersonalMediaDb db, PersonalMediaFiles files,
            MediaAudioPipeline pipeline, ShadowingRuntimeSettingsService settings) {
        this.library=library;this.db=db;this.files=files;this.pipeline=pipeline;this.settings=settings;
    }
    public record Request(long revision, int version) {}
    public record Preview(long revision, int version, List<MediaSentence> sentences, AudioBoundaryQuality.Report quality) {}
    private record Snapshot(long revision, int version, Path audio, List<MediaSentence> sentences) {}
    private Snapshot snapshot(String user, UUID id, Request request) {
        return db.transaction(()->{db.lock(user);library.premium();var row=db.owned(user,id);
            if(request==null || number(row,"revision")!=request.revision() || number(row,"version")!=request.version())
                throw fail(409,"PERSONAL_REVISION_CONFLICT");
            if(!Set.of("READY","REVIEW").contains(text(row,"state")))throw fail(409,"PERSONAL_NOT_READY");
            Path audio=files.asset(id,"audio.mp3");if(!Files.isRegularFile(audio))throw fail(409,"PERSONAL_NOT_READY");
            var sentences=library.sentences(id,request.version()).stream().map(s->new MediaSentence(s.orderIndex(),s.startTime(),s.endTime(),s.transcript(),s.wordTimings())).toList();
            return new Snapshot(request.revision(),request.version(),audio,sentences);
        });
    }
    public Object preview(UUID id, Request request, Integer sentence) {
        String user=library.user();library.premium();
        if(!slot.tryAcquire())throw fail(429,"PERSONAL_BUSY");
        try {
            Snapshot stored=snapshot(user,id,request);
            if(sentence!=null && (sentence<1 || sentence>stored.sentences().size()))throw fail(400,"PERSONAL_INVALID");
            var config=settings.mediaPipelineConfig();
            if(!config.forcedAlignmentEnabled())throw fail(503,"PERSONAL_ALIGNMENT_UNAVAILABLE");
            float[] pcm=pipeline.safeDecodePcm16k(stored.audio(),config.effectiveFfmpegPath());
            Object result;
            try(var aligner=new Wav2Vec2Aligner(config.forcedAlignmentModelPath(),true,false)) {
                if(sentence!=null) {
                    var aligned=aligner.alignSentenceDetailed(stored.sentences(),sentence-1,pcm);
                    result=SentenceAlignmentPreview.create(stored.sentences(),sentence-1,pcm,stored.audio(),aligned);
                } else {
                    var aligned=aligner.alignDetailed(stored.sentences(),pcm,true);
                    var predicted=AcousticBoundaryRefiner.refine(aligned.sentences(),pcm);
                    result=new Preview(stored.revision(),stored.version(),predicted,AudioBoundaryQuality.inspect(predicted,pcm,stored.audio(),aligned.problems()));
                }
            }
            // Không trả kết quả cũ sau khi chủ sở hữu xóa/sửa hoặc mất Premium trong lúc model chạy.
            snapshot(user,id,request);
            return result;
        } catch(org.springframework.web.server.ResponseStatusException ex){throw ex;}
        catch(Exception ex){throw fail(503,"PERSONAL_ALIGNMENT_UNAVAILABLE");}
        finally {slot.release();}
    }
}
