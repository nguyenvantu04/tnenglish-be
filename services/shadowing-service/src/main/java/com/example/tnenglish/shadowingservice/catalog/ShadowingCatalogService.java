package com.example.tnenglish.shadowingservice.catalog;

import com.example.tnenglish.shadowingservice.dto.DictationSentenceClientDto;
import com.example.tnenglish.shadowingservice.topics.ShadowingModuleTopics;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.net.URI;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.util.*;

/** Owns lesson editing, publication and authoritative scoring transcripts in the Shadowing database. */
@Service
public class ShadowingCatalogService {
    private final JdbcTemplate jdbc;
    private final ShadowingModuleTopics topics;
    private final ObjectMapper mapper;
    public ShadowingCatalogService(JdbcTemplate jdbc, ShadowingModuleTopics topics, ObjectMapper mapper) {
        this.jdbc=jdbc; this.topics=topics; this.mapper=mapper;
    }
    public record SentenceDraft(Long id, Double startTime, Double endTime, String transcript) {}
    public record Draft(String title, String description, String youtubeUrl, String audioUrl,
                        String thumbnailUrl, String level, Long topicId, Long expectedVersion, List<SentenceDraft> sentences) {}
    public record Status(String status, Long expectedVersion) {}
    public record Sentence(long id,int orderIndex,double startTime,double endTime,String audioUrl,String transcript,
                           int wordCount,List<ShadowingWordTimings.Timing> wordTimings,Instant createdAt) {}
    public record Lesson(long id,String title,String description,String youtubeUrl,String audioUrl,String thumbnailUrl,
                         String level,String status,Long topicId,long contentVersion,int sentenceCount,List<Sentence> sentences,
                         Instant createdAt,Instant updatedAt) {}
    public record Page<T>(List<T> items,int page,int size,long totalElements,int totalPages,boolean hasNext,boolean hasPrevious) {}

    @Transactional(readOnly=true)
    public Page<Lesson> list(boolean admin,String keyword,Long topicId,int page,int size) {
        bounds(page,size);
        String term=keyword==null?"":keyword.strip();
        if(term.length()>100 || topicId!=null && topicId<=0) throw bad();
        String where=" WHERE (?=1 OR l.status='PUBLISHED') AND (?='' OR CHARINDEX(?,l.title)>0) AND (? IS NULL OR l.topic_id=?)";
        long count=jdbc.queryForObject("SELECT COUNT_BIG(*) FROM shadowing_lessons l"+where,Long.class,admin?1:0,term,term,topicId,topicId);
        var rows=jdbc.query("SELECT l.*,(SELECT COUNT(*) FROM shadowing_sentences s WHERE s.lesson_id=l.id AND s.archived=0) sentence_count FROM shadowing_lessons l"
                +where+" ORDER BY l.updated_at DESC,l.id DESC OFFSET ? ROWS FETCH NEXT ? ROWS ONLY",this::lesson,
                admin?1:0,term,term,topicId,topicId,(long)page*size,size);
        return page(rows,page,size,count);
    }
    @Transactional(readOnly=true)
    public Lesson get(long id,boolean admin) {
        var rows=jdbc.query("SELECT l.*,(SELECT COUNT(*) FROM shadowing_sentences s WHERE s.lesson_id=l.id AND s.archived=0) sentence_count FROM shadowing_lessons l WHERE l.id=?"
                +(admin?"":" AND l.status='PUBLISHED'"),this::lesson,id);
        if(rows.isEmpty()) throw missing();
        Lesson l=rows.getFirst();
        var sentences=jdbc.query("SELECT * FROM shadowing_sentences WHERE lesson_id=? AND archived=0 ORDER BY order_index,id",this::sentence,id);
        return new Lesson(l.id(),l.title(),l.description(),l.youtubeUrl(),l.audioUrl(),l.thumbnailUrl(),l.level(),l.status(),
                l.topicId(),l.contentVersion(),sentences.size(),sentences,l.createdAt(),l.updatedAt());
    }
    @Transactional(readOnly=true)
    public Page<Map<String,Object>> publicTopics(int page,int size) {
        bounds(page,size);
        String from=" FROM module_topics t WHERE EXISTS(SELECT 1 FROM shadowing_lessons l WHERE l.topic_id=t.id AND l.status='PUBLISHED')";
        long count=jdbc.queryForObject("SELECT COUNT_BIG(*)"+from,Long.class);
        var rows=jdbc.query("SELECT t.id,t.name,t.slug,t.is_active"+from+" ORDER BY t.name,t.id OFFSET ? ROWS FETCH NEXT ? ROWS ONLY",
                (rs,i)->{Map<String,Object> value=new LinkedHashMap<>();value.put("id",rs.getLong("id"));value.put("name",rs.getString("name"));value.put("slug",rs.getString("slug"));value.put("active",rs.getBoolean("is_active"));return value;},(long)page*size,size);
        return page(rows,page,size,count);
    }

    @Transactional
    public Lesson save(Long id,Draft draft,String actor) {
        validate(draft);
        boolean mediaUnchanged = true;
        if(id==null) {
            if(draft.topicId()!=null) topics.store().validate(List.of(draft.topicId()));
            id=jdbc.queryForObject("INSERT shadowing_lessons(title,description,youtube_url,audio_url,thumbnail_url,level,status,topic_id,content_version,created_at,updated_at) OUTPUT inserted.id VALUES(?,?,?,?,?,?,'DRAFT',?,0,SYSUTCDATETIME(),SYSUTCDATETIME())",
                    Long.class,draft.title().strip(),clean(draft.description()),clean(draft.youtubeUrl()),clean(draft.audioUrl()),clean(draft.thumbnailUrl()),clean(draft.level()),draft.topicId());
        } else {
            lock(id,draft.expectedVersion());
            Lesson before=get(id,true);
            mediaUnchanged = Objects.equals(before.audioUrl(),clean(draft.audioUrl()))
                    && Objects.equals(before.youtubeUrl(),clean(draft.youtubeUrl()));
            if("ARCHIVED".equals(before.status())) throw conflict();
            if(draft.topicId()!=null && !Objects.equals(draft.topicId(),before.topicId())) topics.store().validate(List.of(draft.topicId()));
            // Published lessons must be taken out of the learner catalog explicitly before content edits.
            if("PUBLISHED".equals(before.status())) throw new ResponseStatusException(HttpStatus.CONFLICT,"Unpublish before editing");
            jdbc.update("UPDATE shadowing_lessons SET title=?,description=?,youtube_url=?,audio_url=?,thumbnail_url=?,level=?,topic_id=?,content_version=content_version+1,updated_at=SYSUTCDATETIME() WHERE id=?",
                    draft.title().strip(),clean(draft.description()),clean(draft.youtubeUrl()),clean(draft.audioUrl()),clean(draft.thumbnailUrl()),clean(draft.level()),draft.topicId(),id);
        }
        Lesson metadata=get(id,true);
        List<StoredSentence> previous=jdbc.query("SELECT id,transcript,start_time,end_time FROM shadowing_sentences WHERE lesson_id=? AND archived=0",
                (rs,i)->new StoredSentence(rs.getLong("id"),rs.getString("transcript"),rs.getDouble("start_time"),rs.getDouble("end_time")),id);
        Map<Long,StoredSentence> byId=new HashMap<>();previous.forEach(s->byId.put(s.id(),s));
        Set<Long> used=new HashSet<>();
        // Never delete a sentence: old attempt IDs/transcripts/timings remain addressable after edits.
        jdbc.update("UPDATE shadowing_sentences SET archived=1 WHERE lesson_id=? AND archived=0",id);
        int order=0;
        for(SentenceDraft s:draft.sentences()) {
            StoredSentence old=s.id()==null?null:byId.get(s.id());
            if(s.id()!=null && (old==null || !used.add(s.id()))) throw bad();
            boolean same=old!=null && old.transcript().equals(s.transcript().strip()) && old.start()==s.startTime() && old.end()==s.endTime();
            // Even unchanged text gets a new ID if media changed, retaining historical meaning of the old ID.
            if(same && mediaUnchanged) jdbc.update("UPDATE shadowing_sentences SET archived=0,order_index=? WHERE id=?",order,old.id());
            else jdbc.update("INSERT shadowing_sentences(lesson_id,order_index,start_time,end_time,audio_url,transcript,archived,created_at) VALUES(?,?,?,?,?,?,0,SYSUTCDATETIME())",
                    id,order,s.startTime(),s.endTime(),metadata.audioUrl(),s.transcript().strip());
            order++;
        }
        audit(id,actor,"SAVE",metadata.contentVersion());
        return get(id,true);
    }

    @Transactional
    public Lesson status(long id,Status request,String actor) {
        if(request==null || request.expectedVersion()==null || !Set.of("DRAFT","PUBLISHED","ARCHIVED").contains(Objects.toString(request.status(),""))) throw bad();
        lock(id,request.expectedVersion());
        Lesson lesson=get(id,true);
        if("PUBLISHED".equals(request.status())) {
            if(lesson.topicId()==null || lesson.sentences().isEmpty() || lesson.audioUrl()==null && lesson.youtubeUrl()==null)
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST,"Category, media and sentences required before publication");
            topics.store().validate(List.of(lesson.topicId()));
        }
        jdbc.update("UPDATE shadowing_lessons SET status=?,content_version=content_version+1,updated_at=SYSUTCDATETIME() WHERE id=?",request.status(),id);
        audit(id,actor,request.status(),lesson.contentVersion()+1);
        return get(id,true);
    }

    /** Scoring uses local, current, published content only; caller cannot substitute lesson IDs or transcripts. */
    @Transactional(readOnly=true)
    public DictationSentenceClientDto scoringSentence(long id) {
        var rows=jdbc.query("SELECT s.*,l.status lesson_status FROM shadowing_sentences s JOIN shadowing_lessons l ON l.id=s.lesson_id WHERE s.id=? AND s.archived=0",
                (rs,i)->new DictationSentenceClientDto(rs.getLong("id"),rs.getLong("lesson_id"),rs.getInt("order_index"),rs.getDouble("start_time"),rs.getDouble("end_time"),rs.getString("transcript"),rs.getString("lesson_status")),id);
        if(rows.isEmpty()) throw missing();
        return rows.getFirst();
    }
    private void lock(long id,Long version) {
        var rows=jdbc.query("SELECT content_version FROM shadowing_lessons WITH(UPDLOCK,HOLDLOCK) WHERE id=?",(rs,i)->rs.getLong(1),id);
        if(rows.isEmpty()) throw missing();
        if(version==null || version<0 || rows.getFirst().longValue()!=version) throw conflict();
    }
    private Lesson lesson(ResultSet rs,int index)throws SQLException {
        return new Lesson(rs.getLong("id"),rs.getString("title"),rs.getString("description"),rs.getString("youtube_url"),rs.getString("audio_url"),rs.getString("thumbnail_url"),rs.getString("level"),rs.getString("status"),rs.getObject("topic_id",Long.class),rs.getLong("content_version"),rs.getInt("sentence_count"),null,instant(rs,"created_at"),instant(rs,"updated_at"));
    }
    private Sentence sentence(ResultSet rs,int index)throws SQLException {
        String transcript=rs.getString("transcript");
        return new Sentence(rs.getLong("id"),rs.getInt("order_index"),rs.getDouble("start_time"),rs.getDouble("end_time"),rs.getString("audio_url"),transcript,ShadowingWordTimings.words(transcript).size(),ShadowingWordTimings.expand(transcript,rs.getString("word_timings"),mapper),instant(rs,"created_at"));
    }
    private void audit(long id,String actor,String action,long version) {
        if(actor==null || actor.isBlank() || actor.length()>200) throw new ResponseStatusException(HttpStatus.FORBIDDEN);
        jdbc.update("INSERT shadowing_catalog_audit(lesson_id,actor,action,content_version,created_at) VALUES(?,?,?,?,SYSUTCDATETIME())",id,actor,action,version);
    }
    private static void validate(Draft d) {
        if(d==null || d.title()==null || d.title().isBlank() || d.title().strip().length()>255
                || d.description()!=null && d.description().length()>1000 || d.expectedVersion()==null || d.expectedVersion()<0
                || d.level()!=null && !d.level().isBlank() && !Set.of("A1","A2","B1","B2","C1","C2").contains(d.level())
                || d.topicId()!=null && d.topicId()<=0 || d.sentences()==null || d.sentences().size()>500) throw bad();
        media(d.audioUrl());media(d.thumbnailUrl());
        if(d.youtubeUrl()!=null && !d.youtubeUrl().isBlank()) {
            if(d.youtubeUrl().length()>500 || d.youtubeUrl().chars().anyMatch(Character::isISOControl)) throw bad();
            try {URI u=URI.create(d.youtubeUrl());if(!"https".equalsIgnoreCase(u.getScheme()) || !Set.of("youtube.com","www.youtube.com","youtu.be","m.youtube.com").contains(u.getHost()) || u.getUserInfo()!=null || u.getPort()!=-1) throw bad();}
            catch(IllegalArgumentException ex){throw bad();}
        }
        for(SentenceDraft s:d.sentences()) if(s==null || s.startTime()==null || s.endTime()==null || !Double.isFinite(s.startTime()) || !Double.isFinite(s.endTime())
                || s.startTime()<0 || s.endTime()<=s.startTime() || s.endTime()>86400 || s.transcript()==null || s.transcript().isBlank() || s.transcript().strip().length()>2000) throw bad();
    }
    static void media(String value) {
        if(value==null || value.isBlank()) return;
        if(value.length()>500 || value.contains("\\") || value.chars().anyMatch(Character::isISOControl)) throw bad();
        if(value.matches("/shadowing/catalog-media/[A-Za-z0-9/_-]+\\.(mp3|wav|m4a|ogg|webm|png|jpg|jpeg|webp)" ) && !value.contains("..")) return;
        try { URI uri=URI.create(value);String host=uri.getHost()==null?null:uri.getHost().toLowerCase(Locale.ROOT);
            if(!"https".equalsIgnoreCase(uri.getScheme()) || uri.getUserInfo()!=null || uri.getPort()!=-1 || host==null || !host.contains(".") || host.matches("[0-9.]+") || host.contains(":") || host.endsWith(".local") || host.endsWith(".internal") || host.equals("localhost") || host.endsWith(".localhost")) throw bad();
        } catch(IllegalArgumentException ex){throw bad();}
    }
    private record StoredSentence(long id,String transcript,double start,double end){}
    private static Instant instant(ResultSet rs,String column)throws SQLException {return rs.getObject(column,java.time.OffsetDateTime.class).toInstant();}
    private static String clean(String value){return value==null || value.isBlank()?null:value.strip();}
    private static void bounds(int page,int size){if(page<0||size<1||size>100||(long)page*size>Integer.MAX_VALUE)throw bad();}
    private static <T> Page<T> page(List<T> rows,int page,int size,long count){int pages=Math.toIntExact((count+size-1)/size);return new Page<>(rows,page,size,count,pages,page+1<pages,page>0);}
    private static ResponseStatusException bad(){return new ResponseStatusException(HttpStatus.BAD_REQUEST,"Invalid lesson content");}
    private static ResponseStatusException missing(){return new ResponseStatusException(HttpStatus.NOT_FOUND,"Lesson or sentence not found");}
    private static ResponseStatusException conflict(){return new ResponseStatusException(HttpStatus.CONFLICT,"Lesson changed; reload before editing");}
}
