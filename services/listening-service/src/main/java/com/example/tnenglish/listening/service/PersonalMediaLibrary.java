package com.example.tnenglish.listening.service;

import com.example.tnenglish.listening.dto.PersonalMediaModels;
import com.example.tnenglish.listening.repository.PersonalMediaDb;
import com.example.tnenglish.listening.storage.PersonalMediaFiles;

import com.example.tnenglish.mediacore.MediaAudioPipeline;
import com.example.tnenglish.listening.service.ShadowingScoringAccessService;
import com.example.tnenglish.listening.util.ShadowingCurrentUserIdProvider;
import org.springframework.stereotype.Service;
import java.nio.charset.StandardCharsets;
import java.time.*;
import java.util.*;
import static com.example.tnenglish.listening.repository.PersonalMediaDb.*;
import static com.example.tnenglish.listening.dto.PersonalMediaModels.*;

@Service
public class PersonalMediaLibrary {
    public final PersonalMediaDb db;
    public final PersonalMediaFiles files;
    private final PersonalMediaCovers covers;
    private final ShadowingCurrentUserIdProvider current;
    private final ShadowingScoringAccessService access;
    public PersonalMediaLibrary(PersonalMediaDb db,PersonalMediaFiles files,ShadowingCurrentUserIdProvider current,ShadowingScoringAccessService access,PersonalMediaCovers covers) {
        this.db=db;this.files=files;this.current=current;this.access=access;this.covers=covers;
    }
    public String user(){return current.getCurrentUserId();}
    public void premium(){if(!access.hasPremium())throw fail(403,"PERSONAL_PREMIUM_REQUIRED");}
    public static String month(){return YearMonth.now(ZoneOffset.UTC).toString();}
    public Map<String,Object> overview() {
        String user=user();boolean premium=access.hasPremium();
        return db.transaction(()->{db.lock(user);var result=new LinkedHashMap<String,Object>();
            result.put("premium",premium);result.put("maxFileBytes",files.maxBytes);result.put("maxDurationSeconds",files.maxSeconds);
            result.put("storageLimit",files.storageLimit);result.put("storageUsed",storage(user));
            result.put("monthlyAiSeconds",files.monthlySeconds);result.put("usedAiSeconds",usage(user));result.put("monthUtc",month());
            result.put("items",db.jdbc.queryForList("SELECT TOP 200 id,title,source_kind,youtube_id,state,source_type,duration_seconds,version,revision,error_code,created_at,updated_at,cover_name FROM shadowing.personal_media WHERE user_id=? AND state<>'DELETED' ORDER BY created_at DESC",user).stream().map(this::card).toList());return result;});
    }
    public long storage(String user){Long n=db.jdbc.queryForObject("SELECT COALESCE(SUM(storage_bytes),0) FROM shadowing.personal_media WHERE user_id=?",Long.class,user);return n==null?0:n;}
    public long usage(String user){Long n=db.jdbc.queryForObject("SELECT COALESCE(SUM(CAST(seconds AS BIGINT)),0) FROM shadowing.personal_media_usage WHERE user_id=? AND month_utc=? AND state IN ('RESERVED','CONSUMED')",Long.class,user,month());return n==null?0:n;}
    public Map<String,Object> card(Map<String,Object> row){
        var out=new LinkedHashMap<String,Object>();
        out.put("id",text(row,"id"));out.put("title",text(row,"title"));out.put("sourceKind",text(row,"source_kind"));
        out.put("coverUrl",text(row,"cover_name")==null?null:"/shadowing/personal/"+text(row,"id")+"/cover");
        out.put("youtubeId",text(row,"youtube_id"));out.put("state",text(row,"state"));out.put("sourceType",text(row,"source_type"));
        out.put("duration",decimal(row,"duration_seconds"));out.put("version",number(row,"version"));out.put("revision",number(row,"revision"));
        out.put("errorCode",text(row,"error_code"));out.put("createdAt",text(row,"created_at"));out.put("updatedAt",text(row,"updated_at"));return out;
    }
    public Map<String,Object> get(UUID id) {
        String user=user();return db.transaction(()->{db.lock(user);var row=db.owned(user,id);var out=card(row);
            int version=(int)number(row,"version");out.put("sentences",version>0?sentences(id,version):List.of());
            out.put("progress",db.jdbc.queryForList("SELECT mode,sentence_index,completed_json FROM shadowing.personal_media_progress WHERE media_id=? AND version=?",id,version).stream().map(r->Map.of("mode",text(r,"mode"),"sentenceIndex",number(r,"sentence_index"),"completed",db.decode(text(r,"completed_json"),List.class))).toList());
            out.put("history",history(user,id));return out;});
    }
    public List<Map<String,Object>> history(String user,UUID id) {
        return db.jdbc.queryForList("SELECT TOP 100 id,version,sentence_index,mode,state,result_json,created_at FROM shadowing.personal_media_attempts WHERE user_id=? AND media_id=? ORDER BY created_at DESC",user,id).stream().map(r->{var out=new LinkedHashMap<String,Object>();
            out.put("id",text(r,"id"));out.put("version",number(r,"version"));out.put("sentenceIndex",number(r,"sentence_index"));out.put("mode",text(r,"mode"));out.put("state",text(r,"state"));
            out.put("result",r.get("result_json")==null?null:db.decode(text(r,"result_json"),Map.class));out.put("createdAt",text(r,"created_at"));return (Map<String,Object>)out;}).toList();
    }
    public List<Sentence> sentences(UUID id,int version){
        var rows=db.jdbc.queryForList("SELECT sentences_json FROM shadowing.personal_media_versions WHERE media_id=? AND version=?",id,version);
        if(rows.isEmpty())throw fail(404,"PERSONAL_NOT_FOUND");return List.of(db.decode(text(rows.getFirst(),"sentences_json"),Sentence[].class));
    }
    public String cleanTitle(String title){if(title==null || title.isBlank() || title.strip().length()>255)throw fail(400,"PERSONAL_TITLE_REQUIRED");return title.strip();}
    public Map<String,Object> create(String key,PersonalMediaFiles.Staged staged,String rawTitle,String youtube,String subtitles,boolean rights) {
        String user=user();String title=cleanTitle(rawTitle);if(!rights)throw fail(400,"PERSONAL_RIGHTS_REQUIRED");
        String youtubeId=null;
        if(youtube!=null && !youtube.isBlank()) {if(!MediaAudioPipeline.isValidYoutubeUrl(youtube.strip()))throw fail(400,"PERSONAL_YOUTUBE_INVALID");youtubeId=MediaAudioPipeline.extractYoutubeVideoId(youtube.strip());}
        if(staged==null && (youtubeId==null || subtitles==null || subtitles.isBlank()))throw fail(400,"PERSONAL_SOURCE_REQUIRED");
        if(subtitles!=null && subtitles.length()>500000)throw fail(400,"PERSONAL_SUBTITLES_INVALID");
        final String videoId=youtubeId;
        String digest=hash(db.encode(Arrays.asList(title,videoId,subtitles,rights,staged==null?null:staged.hash())));
        return db.transaction(()->{db.lock(user);return db.operation(user,key,"CREATE",digest,()->{
            premium();Integer count=db.jdbc.queryForObject("SELECT COUNT(*) FROM shadowing.personal_media WHERE user_id=? AND state<>'DELETED'",Integer.class,user);
            if(count!=null && count>=200)throw fail(409,"PERSONAL_LIBRARY_FULL");
            UUID id=staged==null?UUID.randomUUID():staged.id();
            double duration=0;String type=null;String name=null;String kind="YOUTUBE";long bytes=0;
            List<Sentence> parsed=null;
            if(staged!=null){var probe=files.probe(files.asset(id,staged.name()));duration=probe.duration();kind=videoId!=null?"YOUTUBE":probe.video()?"VIDEO":"AUDIO";
                type=probe.video()?"video/mp4":staged.type().equals("video/mp4")?"audio/mp4":staged.type();name=staged.name();bytes=staged.bytes();}
            if(subtitles!=null && !subtitles.isBlank()) {parsed=parseSubtitles(subtitles,duration);if(duration==0)duration=parsed.getLast().endTime();}
            long reserve=bytes+(staged==null?0:(long)Math.ceil(duration*12500));
            if(storage(user)+reserve>files.storageLimit)throw fail(409,"PERSONAL_STORAGE_LIMIT");
            String state=staged==null?"REVIEW":"QUEUED";
            db.jdbc.update("INSERT shadowing.personal_media(id,user_id,title,source_kind,youtube_id,state,source_name,source_type,source_bytes,storage_bytes,duration_seconds,version) VALUES(?,?,?,?,?,?,?,?,?,?,?,?)",id,user,title,kind,videoId,state,name,type,bytes,reserve,duration,parsed==null?0:1);
            if(parsed!=null)db.jdbc.update("INSERT shadowing.personal_media_versions(media_id,version,sentences_json,origin) VALUES(?,1,?,'SUBTITLES')",id,db.encode(parsed));
            else {
                int seconds=(int)Math.ceil(duration);if(usage(user)+seconds>files.monthlySeconds)throw fail(429,"PERSONAL_AI_LIMIT");
                db.jdbc.update("INSERT shadowing.personal_media_usage(id,user_id,media_id,month_utc,seconds,state) VALUES(?,?,?,?,?,'RESERVED')",UUID.randomUUID(),user,id,month(),seconds);
            }
            return Map.of("id",id.toString(),"state",state);
        });});
    }
    private List<Sentence> parseSubtitles(String input,double duration) {
        String text=input.replace("\uFEFF","").replace("\r\n","\n").replace('\r','\n');
        var pattern=java.util.regex.Pattern.compile("(?m)^(\\d{1,2}:)?(\\d{2}):(\\d{2})[.,](\\d{3})\\s+-->\\s+(\\d{1,2}:)?(\\d{2}):(\\d{2})[.,](\\d{3})[^\\n]*\\n([^\\n]+(?:\\n(?!\\n)[^\\n]+)*)");
        var matcher=pattern.matcher(text);var result=new ArrayList<Sentence>();
        while(matcher.find()) {
            double start=time(matcher,1),end=time(matcher,5);
            String words=matcher.group(9).replaceAll("<[^>]*>","").replace('\n',' ').strip();
            if(words.isBlank())continue;
            result.add(new Sentence(result.size(),start,end,words,List.of()));
        }
        return validate(result,duration>0?duration:files.maxSeconds);
    }
    private static double time(java.util.regex.Matcher m,int offset){String h=m.group(offset);return (h==null?0:Integer.parseInt(h.replace(":",""))*3600)+Integer.parseInt(m.group(offset+1))*60+Integer.parseInt(m.group(offset+2))+Integer.parseInt(m.group(offset+3))/1000.0;}
    public List<Sentence> validate(List<Sentence> input,double duration) {
        if(input==null || input.isEmpty() || input.size()>1000)throw fail(400,"PERSONAL_SUBTITLES_INVALID");
        var result=new ArrayList<Sentence>();double previous=0;
        for(Sentence s:input){if(s==null || !Double.isFinite(s.startTime()) || !Double.isFinite(s.endTime()) || s.startTime()<previous-0.001 || s.endTime()<=s.startTime() || s.endTime()>duration+0.1 || s.endTime()-s.startTime()>120 || s.transcript()==null || s.transcript().isBlank() || s.transcript().length()>1500)throw fail(400,"PERSONAL_SUBTITLES_INVALID");
            result.add(new Sentence(result.size(),s.startTime(),s.endTime(),s.transcript().strip(),List.of()));previous=s.endTime();}
        return result;
    }
    public Map<String,Object> edit(UUID id,String key,Edit edit) {
        String user=user();premium();db.owned(user,id);byte[] cover=covers.prepare(edit.coverBase64());
        return db.transaction(()->{db.lock(user);return db.operation(user,key,"EDIT",hash(id+db.encode(edit)),id,()->{
            premium();var row=db.owned(user,id);if(number(row,"revision")!=edit.revision())throw fail(409,"PERSONAL_REVISION_CONFLICT");
            if(!Set.of("REVIEW","READY").contains(text(row,"state")))throw fail(409,"PERSONAL_NOT_READY");
            var sentences=validate(edit.sentences(),decimal(row,"duration_seconds"));
            if(cover!=null){String name=covers.save(user,id,cover);
                db.jdbc.update("UPDATE shadowing.personal_media SET cover_name=?,cover_auto_attempted=1,storage_bytes=? WHERE id=?",name,files.size(id),id);
                // Chỉ đổi bìa không tạo version transcript mới hoặc reset tiến độ.
                if("READY".equals(text(row,"state")) && cleanTitle(edit.title()).equals(text(row,"title")) && sentences.equals(validate(sentences(id,(int)number(row,"version")),decimal(row,"duration_seconds")))) {
                    db.jdbc.update("UPDATE shadowing.personal_media SET revision=revision+1,updated_at=SYSUTCDATETIME() WHERE id=?",id);
                    return Map.of("id",id.toString(),"version",number(row,"version"),"revision",edit.revision()+1);
                }
            }
            int version=(int)number(row,"version")+1;
            db.jdbc.update("INSERT shadowing.personal_media_versions(media_id,version,sentences_json,origin) VALUES(?,?,?,'EDITED')",id,version,db.encode(sentences));
            db.jdbc.update("UPDATE shadowing.personal_media SET title=?,version=?,revision=revision+1,state='READY',updated_at=SYSUTCDATETIME() WHERE id=?",cleanTitle(edit.title()),version,id);
            return Map.of("id",id.toString(),"version",version,"revision",edit.revision()+1);
        });});
    }
    public Map<String,Object> retry(UUID id,String key,long revision) {
        String user=user();return db.transaction(()->{db.lock(user);return db.operation(user,key,"RETRY",hash(id+":"+revision),id,()->{
            premium();var row=db.owned(user,id);if(number(row,"revision")!=revision)throw fail(409,"PERSONAL_REVISION_CONFLICT");
            if(!"FAILED".equals(text(row,"state")) || text(row,"source_name")==null)throw fail(409,"PERSONAL_NOT_READY");
            if(number(row,"version")==0){int seconds=(int)Math.ceil(decimal(row,"duration_seconds"));if(usage(user)+seconds>files.monthlySeconds)throw fail(429,"PERSONAL_AI_LIMIT");
                db.jdbc.update("INSERT shadowing.personal_media_usage(id,user_id,media_id,month_utc,seconds,state) VALUES(?,?,?,?,?,'RESERVED')",UUID.randomUUID(),user,id,month(),seconds);}
            db.jdbc.update("UPDATE shadowing.personal_media SET state='QUEUED',revision=revision+1,error_code=NULL,lease_token=NULL,lease_until=NULL,updated_at=SYSUTCDATETIME() WHERE id=?",id);
            return Map.of("id",id.toString());
        });});
    }
    public Map<String,Object> delete(UUID id,String key) {
        String user=user();var receipt=db.transaction(()->{db.lock(user);return db.operation(user,key,"DELETE",hash(id.toString()),id,()->{
            db.owned(user,id);
            db.jdbc.update("UPDATE shadowing.personal_media SET state='DELETED',title=N'',youtube_id=NULL,revision=revision+1,updated_at=SYSUTCDATETIME() WHERE id=?",id);
            db.jdbc.update("DELETE shadowing.personal_media_tickets WHERE media_id=?",id);
            db.jdbc.update("DELETE shadowing.personal_media_progress WHERE media_id=?",id);
            db.jdbc.update("DELETE shadowing.personal_media_attempts WHERE media_id=?",id);
            db.jdbc.update("DELETE shadowing.personal_media_versions WHERE media_id=?",id);
            db.jdbc.update("UPDATE shadowing.personal_media_operations SET receipt_json=? WHERE user_id=? AND media_id=?",db.encode(Map.of("id",id.toString(),"deleted",true)),user,id);
            db.jdbc.update("UPDATE shadowing.personal_media_usage SET state='RELEASED' WHERE media_id=? AND state='RESERVED'",id);
            return Map.of("id",id.toString(),"deleted",true);
        });});return receipt;
    }
    public Map<String,Object> export(UUID id){String user=user();return db.transaction(()->{db.lock(user);var out=get(id);out.put("versions",db.jdbc.queryForList("SELECT version,sentences_json,origin,created_at FROM shadowing.personal_media_versions WHERE media_id=? ORDER BY version",id).stream().map(r->Map.of("version",number(r,"version"),"sentences",db.decode(text(r,"sentences_json"),Sentence[].class),"origin",text(r,"origin"))).toList());return out;});}
}
