package com.example.tnenglish.listening.service;

import com.example.tnenglish.listening.repository.PersonalMediaDb;
import com.example.tnenglish.listening.storage.PersonalMediaFiles;

import com.example.tnenglish.listening.entity.ShadowingAttempt;
import com.example.tnenglish.listening.dto.ShadowingScoringMessage;
import com.example.tnenglish.listening.service.scoring.PronunciationScorer;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import java.nio.file.*;
import java.util.*;
import java.util.concurrent.atomic.AtomicBoolean;
import static com.example.tnenglish.listening.repository.PersonalMediaDb.*;

/** Hàng đợi chấm riêng: snapshot transcript cá nhân, không mượn ID/FK bài công khai. */
@Component
public class PersonalMediaScoringWorker {
    private final PersonalMediaDb db;
    private final PersonalMediaFiles files;
    private final PersonalMediaLibrary library;
    private final Map<String,PronunciationScorer> scorers;
    private final AtomicBoolean active=new AtomicBoolean();
    public PersonalMediaScoringWorker(PersonalMediaDb db,PersonalMediaFiles files,PersonalMediaLibrary library,List<PronunciationScorer> scorers){
        this.db=db;this.files=files;this.library=library;var map=new HashMap<String,PronunciationScorer>();scorers.forEach(s->map.put(s.engineKey(),s));this.scorers=Map.copyOf(map);
    }
    @Scheduled(fixedDelayString="${app.personal-media.scoring-delay-ms:3000}")
    public void tick(){
        if(!active.compareAndSet(false,true))return;
        try {
            db.jdbc.update("UPDATE shadowing.personal_media_attempts SET state='FAILED',updated_at=SYSUTCDATETIME() WHERE mode='SHADOWING' AND state='RUNNING' AND updated_at<DATEADD(MINUTE,-15,SYSUTCDATETIME())");
            // Bản ghi FAILED sau crash được dọn sau lease 15 phút + khoảng đệm 15 phút.
            var stale=db.jdbc.queryForList("SELECT TOP 20 id,media_id,user_id,audio_name FROM shadowing.personal_media_attempts WHERE mode='SHADOWING' AND state='FAILED' AND audio_name IS NOT NULL AND updated_at<DATEADD(MINUTE,-15,SYSUTCDATETIME())");
            for(var row:stale){UUID media=UUID.fromString(text(row,"media_id")),attempt=UUID.fromString(text(row,"id"));
                Files.deleteIfExists(files.asset(media,text(row,"audio_name")));Files.deleteIfExists(files.asset(media,"score-"+attempt+".mp3"));
                db.transaction(()->{db.lock(text(row,"user_id"));db.jdbc.update("UPDATE shadowing.personal_media_attempts SET audio_name=NULL WHERE id=? AND state='FAILED'",attempt);db.jdbc.update("UPDATE shadowing.personal_media SET storage_bytes=? WHERE id=? AND state NOT IN ('DELETED','QUEUED','PROCESSING','TRANSCRIBING')",files.size(media),media);return null;});
            }
            var rows=db.jdbc.queryForList("SELECT TOP 1 a.* FROM shadowing.personal_media_attempts a JOIN shadowing.personal_media m ON m.id=a.media_id WHERE a.mode='SHADOWING' AND a.state='PENDING' AND m.state<>'DELETED' ORDER BY a.created_at");
            if(rows.isEmpty())return;var row=rows.getFirst();UUID id=UUID.fromString(text(row,"id"));
            if(db.jdbc.update("UPDATE shadowing.personal_media_attempts SET state='RUNNING',updated_at=SYSUTCDATETIME() WHERE id=? AND state='PENDING'",id)!=1)return;
            process(row);
        }catch(Exception ignored){/* Không in transcript, recording hay credential vào log. */}
        finally{active.set(false);}
    }
    private void process(Map<String,Object> row){
        UUID attemptId=UUID.fromString(text(row,"id")),mediaId=UUID.fromString(text(row,"media_id"));String user=text(row,"user_id");
        Path original=files.asset(mediaId,text(row,"audio_name")),playable=files.asset(mediaId,"score-"+attemptId+".mp3");
        String state="FAILED";Map<String,Object> result=null;
        try {
            // Phiên bản cũ vẫn tồn tại sau chỉnh sửa; không đọc transcript mới thay đề bài cũ.
            var reference=library.sentences(mediaId,(int)number(row,"version")).get((int)number(row,"sentence_index"));
            var scorer=scorers.get(text(row,"scorer"));if(scorer==null || !scorer.isAvailable())throw new IllegalStateException("Scorer unavailable");
            files.audio(original,playable);
            var attempt=new ShadowingAttempt();
            var message=new ShadowingScoringMessage(0L,user,0L,0L,reference.transcript(),original.getFileName().toString(),"audio/mpeg",scorer.engineKey(),true);
            var details=scorer.score(attempt,message,original,playable);
            result=new LinkedHashMap<>();result.put("accuracyScore",attempt.getAccuracyScore());result.put("fluencyScore",attempt.getFluencyScore());result.put("completenessScore",attempt.getCompletenessScore());
            result.put("prosodyScore",attempt.getProsodyScore());result.put("transcribedText",attempt.getTranscribedText());result.put("wordDetails",details);result.put("scorer",scorer.engineKey());result.put("reference",reference.transcript());state="COMPLETED";
        }catch(Exception ignored){/* Không tự fallback sang engine khác gây thêm chi phí. */}
        finally{try{Files.deleteIfExists(original);Files.deleteIfExists(playable);}catch(Exception ignored){}}
        final String finalState=state;final Map<String,Object> finalResult=result;
        db.transaction(()->{db.lock(user);
            db.jdbc.update("UPDATE shadowing.personal_media_attempts SET state=?,result_json=?,audio_name=NULL,updated_at=SYSUTCDATETIME() WHERE id=? AND state='RUNNING'",finalState,finalResult==null?null:db.encode(finalResult),attemptId);
            db.jdbc.update("UPDATE shadowing.personal_media SET storage_bytes=? WHERE id=? AND state NOT IN ('DELETED','QUEUED','PROCESSING','TRANSCRIBING')",files.size(mediaId),mediaId);return null;});
    }
}
