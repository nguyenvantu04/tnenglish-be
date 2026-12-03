package com.example.tnenglish.listening.service;

import com.example.tnenglish.listening.dto.PersonalMediaModels;
import com.example.tnenglish.listening.repository.PersonalMediaDb;
import com.example.tnenglish.listening.storage.PersonalMediaFiles;

import com.example.tnenglish.listening.service.LcsWordScorer;
import com.example.tnenglish.listening.service.RecordingAudioInspector;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;
import java.io.*;
import java.nio.file.*;
import java.util.*;
import static com.example.tnenglish.listening.repository.PersonalMediaDb.*;
import static com.example.tnenglish.listening.dto.PersonalMediaModels.*;

@Service
public class PersonalMediaPractice {
    private final PersonalMediaLibrary library;
    private final PersonalMediaDb db;
    private final PersonalMediaFiles files;
    private final LcsWordScorer scorer;
    private final RecordingAudioInspector recordings;
    private com.example.tnenglish.listening.repository.ShadowingUsage usage;
    @org.springframework.beans.factory.annotation.Autowired
    void usageLedger(com.example.tnenglish.listening.repository.ShadowingUsage usage) { this.usage = usage; }
    private static final org.slf4j.Logger log=org.slf4j.LoggerFactory.getLogger(PersonalMediaPractice.class);
    public PersonalMediaPractice(PersonalMediaLibrary library,PersonalMediaDb db,PersonalMediaFiles files,LcsWordScorer scorer,RecordingAudioInspector recordings){this.library=library;this.db=db;this.files=files;this.scorer=scorer;this.recordings=recordings;}
    Sentence sentence(String user,UUID id,int version,int index){
        var row=db.owned(user,id);
        if(!"READY".equals(text(row,"state")))throw fail(409,"PERSONAL_NOT_READY");
        if(number(row,"version")!=version)throw fail(409,"PERSONAL_REVISION_CONFLICT");
        var sentences=library.sentences(id,version);if(index<0 || index>=sentences.size())throw fail(400,"PERSONAL_INVALID");return sentences.get(index);
    }
    public Map<String,Object> answer(UUID id,String key,Answer request){
        String user=library.user();if(request.answer()==null || request.answer().length()>2000)throw fail(400,"PERSONAL_INVALID");
        return db.transaction(()->{db.lock(user);return db.operation(user,key,"DICTATION",hash(id+db.encode(request)),id,()->{
            var sentence=sentence(user,id,request.version(),request.sentenceIndex());var score=scorer.score(request.answer(),sentence.transcript());UUID attempt=UUID.randomUUID();
            var result=Map.of("score",score.accuracy(),"words",scorer.toWordDetails(score.diffs()),"answer",request.answer(),"reference",sentence.transcript());
            db.jdbc.update("INSERT shadowing.personal_media_attempts(id,media_id,user_id,version,sentence_index,mode,state,answer,result_json) VALUES(?,?,?,?,?,'DICTATION','COMPLETED',?,?)",attempt,id,user,request.version(),request.sentenceIndex(),request.answer(),db.encode(result));
            return Map.of("id",attempt.toString(),"result",result);
        });});
    }
    public Map<String,Object> progress(UUID id,Progress request){
        String user=library.user();return db.transaction(()->{db.lock(user);
            sentence(user,id,request.version(),request.sentenceIndex());
            if(!Set.of("DICTATION","SHADOWING").contains(request.mode()) || request.completed()==null || request.completed().size()>1000)throw fail(400,"PERSONAL_INVALID");
            int count=library.sentences(id,request.version()).size();
            if(request.completed().stream().anyMatch(i->i==null || i<0 || i>=count))throw fail(400,"PERSONAL_INVALID");
            var completed=new TreeSet<>(request.completed());
            var rows=db.jdbc.queryForList("SELECT completed_json FROM shadowing.personal_media_progress WHERE media_id=? AND version=? AND mode=?",id,request.version(),request.mode());
            if(!rows.isEmpty())for(Object n:db.decode(text(rows.getFirst(),"completed_json"),List.class))completed.add(((Number)n).intValue());
            if(rows.isEmpty())db.jdbc.update("INSERT shadowing.personal_media_progress(media_id,version,mode,sentence_index,completed_json) VALUES(?,?,?,?,?)",id,request.version(),request.mode(),request.sentenceIndex(),db.encode(completed));
            else db.jdbc.update("UPDATE shadowing.personal_media_progress SET sentence_index=?,completed_json=?,updated_at=SYSUTCDATETIME() WHERE media_id=? AND version=? AND mode=?",request.sentenceIndex(),db.encode(completed),id,request.version(),request.mode());
            return Map.of("saved",true,"completed",completed);
        });
    }
    public Map<String,Object> submit(UUID id,String key,int version,int index,String engine,MultipartFile audio) throws IOException {
        String user=library.user();library.premium();
        if(!Set.of("azure","whisper").contains(engine))throw fail(400,"PERSONAL_INVALID");
        db.transaction(()->{db.lock(user);sentence(user,id,version,index);return null;});
        if(audio==null || audio.isEmpty() || audio.getSize()>RecordingAudioInspector.MAX_BYTES)throw fail(413,"PERSONAL_RECORDING_INVALID");
        String type=Objects.toString(audio.getContentType(),"").split(";")[0].trim().toLowerCase(Locale.ROOT);
        String ext=switch(type){case "audio/webm"->"webm";case "audio/mp4","audio/m4a","audio/x-m4a"->"mp4";case "audio/ogg"->"ogg";case "audio/wav","audio/x-wav"->"wav";case "audio/mpeg"->"mp3";default->throw fail(400,"PERSONAL_RECORDING_INVALID");};
        String name="record-"+UUID.randomUUID()+"."+ext;Path path=files.asset(id,name);Files.createDirectories(path.getParent());
        boolean retained=false;
        try {
            try(var in=audio.getInputStream();var out=Files.newOutputStream(path,StandardOpenOption.CREATE_NEW)){byte[] buffer=new byte[65536];int n;long count=0;while((n=in.read(buffer))!=-1){count+=n;if(count>RecordingAudioInspector.MAX_BYTES)throw fail(413,"PERSONAL_RECORDING_INVALID");out.write(buffer,0,n);}}
            // Bản thu MediaRecorder có thể không chứa duration; đo audio giải mã phía server.
            try {recordings.inspect(path,recordings.maxSeconds(engine));}
            catch(RecordingAudioInspector.InspectionException e){
                log.warn("Personal recording rejected: reason={}",e.reason());
                switch(e.reason()){
                    case BUSY -> throw fail(503,"PERSONAL_BUSY");
                    case UNAVAILABLE -> throw fail(503,"PERSONAL_UNAVAILABLE");
                    default -> throw fail(400,"PERSONAL_RECORDING_INVALID");
                }
            }
            String digest=hash(id+":"+version+":"+index+":"+engine+":"+hash(Files.readAllBytes(path)));
            var result=db.transaction(()->{db.lock(user);return db.operation(user,key,"SHADOWING",digest,id,()->{
                library.premium();sentence(user,id,version,index);
                Long pending=db.jdbc.queryForObject("SELECT COUNT_BIG(*) FROM shadowing.personal_media_attempts WHERE user_id=? AND mode='SHADOWING' AND state IN ('PENDING','RUNNING')",Long.class,user);
                if(pending!=null && pending>=2)throw fail(409,"PERSONAL_BUSY");
                if(library.storage(user)+audio.getSize()+2000000>files.storageLimit)throw fail(409,"PERSONAL_STORAGE_LIMIT");
                UUID attempt=UUID.randomUUID();
                if(usage==null)throw fail(503,"PERSONAL_UNAVAILABLE");
                usage.consume(user,"PERSONAL",attempt.toString(),java.time.LocalDate.now(java.time.ZoneOffset.UTC).atStartOfDay(java.time.ZoneOffset.UTC).toInstant(),100);
                db.jdbc.update("INSERT shadowing.personal_media_attempts(id,media_id,user_id,version,sentence_index,mode,state,scorer,audio_name) VALUES(?,?,?,?,?,'SHADOWING','PENDING',?,?)",attempt,id,user,version,index,engine,name);
                db.jdbc.update("UPDATE shadowing.personal_media SET storage_bytes=storage_bytes+? WHERE id=?",audio.getSize()+2000000,id);
                return Map.of("id",attempt.toString(),"state","PENDING","audioName",name);
            });});
            retained=name.equals(result.get("audioName"));var out=new LinkedHashMap<>(result);out.remove("audioName");return out;
        } finally {if(!retained)Files.deleteIfExists(path);}
    }
    public Map<String,Object> resetDictation(UUID id,int version){
        String user=library.user();return db.transaction(()->{db.lock(user);sentence(user,id,version,0);
            db.jdbc.update("DELETE shadowing.personal_media_progress WHERE media_id=? AND version=? AND mode='DICTATION'",id,version);
            return Map.of("saved",true);
        });
    }
    public Map<String,Object> deleteAttempt(UUID media,UUID attempt){
        String user=library.user();return db.transaction(()->{db.lock(user);db.owned(user,media);
            var rows=db.jdbc.queryForList("SELECT state FROM shadowing.personal_media_attempts WHERE id=? AND media_id=? AND user_id=? AND mode='SHADOWING'",attempt,media,user);
            if(rows.isEmpty())throw fail(404,"PERSONAL_NOT_FOUND");
            if(Set.of("PENDING","RUNNING").contains(text(rows.getFirst(),"state")))throw fail(409,"PERSONAL_BUSY");
            db.jdbc.update("DELETE shadowing.personal_media_attempts WHERE id=? AND media_id=? AND user_id=?",attempt,media,user);
            return Map.of("deleted",true);
        });
    }
    public Map<String,Object> attempt(UUID media,UUID attempt){
        String user=library.user();db.owned(user,media);
        var rows=db.jdbc.queryForList("SELECT id,state,result_json,version,sentence_index,created_at FROM shadowing.personal_media_attempts WHERE id=? AND media_id=? AND user_id=?",attempt,media,user);
        if(rows.isEmpty())throw fail(404,"PERSONAL_NOT_FOUND");var r=rows.getFirst();var result=new LinkedHashMap<String,Object>();
        result.put("id",attempt.toString());result.put("state",text(r,"state"));result.put("version",number(r,"version"));result.put("sentenceIndex",number(r,"sentence_index"));
        result.put("result",r.get("result_json")==null?null:db.decode(text(r,"result_json"),Map.class));return result;
    }
}
