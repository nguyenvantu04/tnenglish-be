package com.example.tnenglish.listening.service;

import com.example.tnenglish.listening.dto.PersonalMediaModels;
import com.example.tnenglish.listening.repository.PersonalMediaDb;
import com.example.tnenglish.listening.storage.PersonalMediaFiles;

import com.example.tnenglish.mediacore.MediaAudioPipeline;
import com.example.tnenglish.listening.service.ShadowingRuntimeSettingsService;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import java.nio.file.*;
import java.util.*;
import java.util.concurrent.atomic.AtomicBoolean;
import static com.example.tnenglish.listening.repository.PersonalMediaDb.*;
import static com.example.tnenglish.listening.dto.PersonalMediaModels.*;

/** DB queue durable, claim CAS; không tự gọi lại AI nếu kết quả cũ không xác định sau crash. */
@Component
public class PersonalMediaWorker {
    private final PersonalMediaDb db;
    private final PersonalMediaFiles files;
    private final MediaAudioPipeline pipeline;
    private final ShadowingRuntimeSettingsService settings;
    private final AtomicBoolean active=new AtomicBoolean();
    public PersonalMediaWorker(PersonalMediaDb db,PersonalMediaFiles files,MediaAudioPipeline pipeline,ShadowingRuntimeSettingsService settings){this.db=db;this.files=files;this.pipeline=pipeline;this.settings=settings;}
    @Scheduled(fixedDelayString="${app.personal-media.worker-delay-ms:4000}")
    public void tick() {
        if(!active.compareAndSet(false,true))return;
        try {
            // Không tái gửi request có thể đã bị provider tính phí. Chủ sở hữu tự xác nhận retry.
            db.jdbc.update("UPDATE shadowing.personal_media SET state='FAILED',error_code='PERSONAL_PROCESS_INTERRUPTED',revision=revision+1,updated_at=SYSUTCDATETIME() WHERE state IN ('PROCESSING','TRANSCRIBING') AND lease_until<SYSUTCDATETIME()");
            db.jdbc.update("UPDATE u SET state='RELEASED' FROM shadowing.personal_media_usage u JOIN shadowing.personal_media m ON m.id=u.media_id WHERE u.state='RESERVED' AND m.state='FAILED'");
            db.jdbc.update("DELETE shadowing.personal_media_tickets WHERE expires_at<SYSUTCDATETIME()");
            var deleted=db.jdbc.queryForList("SELECT TOP 10 id FROM shadowing.personal_media WHERE state='DELETED' AND storage_bytes>0 AND (lease_until IS NULL OR lease_until<SYSUTCDATETIME()) AND updated_at<DATEADD(MINUTE,-15,SYSUTCDATETIME())");
            for(var row:deleted){UUID id=UUID.fromString(text(row,"id"));files.delete(id);if(!Files.exists(files.dir(id)))db.jdbc.update("UPDATE shadowing.personal_media SET storage_bytes=0,source_name=NULL,source_type=NULL WHERE id=? AND state='DELETED'",id);}
            // Chỉ dọn thư mục staging mồ côi đủ 24 giờ; không đụng thư mục có row DB.
            if(Files.isDirectory(files.root))try(var directories=Files.list(files.root)){
                for(Path directory:directories.filter(Files::isDirectory).limit(1000).toList()){
                    UUID orphan;try{orphan=UUID.fromString(directory.getFileName().toString());}catch(IllegalArgumentException ignored){continue;}
                    if(Files.getLastModifiedTime(directory).toMillis()>System.currentTimeMillis()-86400000L)continue;
                    Integer exists=db.jdbc.queryForObject("SELECT COUNT(*) FROM shadowing.personal_media WHERE id=?",Integer.class,orphan);
                    if(exists!=null && exists==0)files.delete(orphan);
                }
            }
            var jobs=db.jdbc.queryForList("SELECT TOP 1 id,user_id FROM shadowing.personal_media WHERE state='QUEUED' ORDER BY created_at");
            if(jobs.isEmpty())return;
            var job=jobs.getFirst();UUID id=UUID.fromString(text(job,"id")),lease=UUID.randomUUID();String user=text(job,"user_id");
            if(db.jdbc.update("UPDATE shadowing.personal_media SET state='PROCESSING',lease_token=?,lease_until=DATEADD(MINUTE,45,SYSUTCDATETIME()),updated_at=SYSUTCDATETIME() WHERE id=? AND state='QUEUED'",lease,id)!=1)return;
            process(user,id,lease);
        } catch(Exception ignored){/* Schema absent: API reports unavailable; scheduler does not flood logs or expose provider details. */}
        finally {active.set(false);}
    }
    private void process(String user,UUID id,UUID lease) {
        try {
            var rows=db.jdbc.queryForList("SELECT * FROM shadowing.personal_media WHERE id=? AND lease_token=? AND state='PROCESSING'",id,lease);
            if(rows.isEmpty())return;var row=rows.getFirst();
            Path audio=files.asset(id,"audio.mp3");files.audio(files.asset(id,text(row,"source_name")),audio);
            boolean needsAi=number(row,"version")==0;
            if(needsAi) {
                boolean claimed=db.transaction(()->{db.lock(user);
                    if(db.jdbc.update("UPDATE shadowing.personal_media SET state='TRANSCRIBING',updated_at=SYSUTCDATETIME() WHERE id=? AND lease_token=? AND state='PROCESSING'",id,lease)!=1)return false;
                    // Chuyển reserved -> consumed NGAY TRƯỚC gọi; không refund mơ hồ rồi tự retry.
                    db.jdbc.update("UPDATE shadowing.personal_media_usage SET state='CONSUMED' WHERE media_id=? AND state='RESERVED'",id);return true;});
                if(!claimed)return;
                var result=pipeline.transcribeAndAlignChecked(audio,settings.mediaPipelineConfig(),true);
                var sentences=result.sentences().stream().map(s->new Sentence(s.orderIndex(),s.startTime(),s.endTime(),s.transcript(),s.wordTimings())).toList();
                if(sentences.isEmpty() || sentences.size()>1000 || sentences.stream().anyMatch(s->s.transcript()==null || s.transcript().isBlank() || s.transcript().length()>1500 || s.endTime()-s.startTime()>120 || s.startTime()<0 || s.endTime()>decimal(row,"duration_seconds")+0.1))throw new IllegalStateException("Transcript needs replacement");
                db.transaction(()->{db.lock(user);var current=db.jdbc.queryForList("SELECT state FROM shadowing.personal_media WHERE id=? AND lease_token=?",id,lease);
                    if(current.isEmpty() || !"TRANSCRIBING".equals(text(current.getFirst(),"state")))return null;
                    db.jdbc.update("INSERT shadowing.personal_media_versions(media_id,version,sentences_json,origin) VALUES(?,1,?,'AI')",id,db.encode(sentences));
                    complete(id,lease,1);return null;});
            } else db.transaction(()->{db.lock(user);complete(id,lease,(int)number(row,"version"));return null;});
        } catch(Exception ignored) {
            db.transaction(()->{db.lock(user);
                db.jdbc.update("UPDATE shadowing.personal_media_usage SET state='RELEASED' WHERE media_id=? AND state='RESERVED'",id);
                db.jdbc.update("UPDATE shadowing.personal_media SET state='FAILED',error_code='PERSONAL_PROCESS_FAILED',revision=revision+1,lease_until=NULL,storage_bytes=?,updated_at=SYSUTCDATETIME() WHERE id=? AND lease_token=? AND state IN ('PROCESSING','TRANSCRIBING')",files.size(id),id,lease);return null;});
        }
    }
    private void complete(UUID id,UUID lease,int version) {
        db.jdbc.update("UPDATE shadowing.personal_media SET state='REVIEW',version=?,revision=revision+1,storage_bytes=?,lease_until=NULL,error_code=NULL,updated_at=SYSUTCDATETIME() WHERE id=? AND lease_token=? AND state IN ('PROCESSING','TRANSCRIBING')",version,files.size(id),id,lease);
    }
}
