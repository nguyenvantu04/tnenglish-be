package com.example.tnenglish.literacy.repository;

import com.example.tnenglish.literacy.dto.ReadingModels;
import com.example.tnenglish.literacy.exception.ReadingFailure;
import com.example.tnenglish.literacy.service.ReadingDraftValidator;
import com.example.tnenglish.literacy.service.ReadingScorer;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.*;
import com.example.tnenglish.common.topics.ModuleTopicStore;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.*;
import java.util.function.Supplier;
import static com.example.tnenglish.literacy.dto.ReadingModels.*;

/** SQL Server is the single authority. No cross-service database access or network calls in transactions. */
@Service
public class ReadingStore {
    public final JdbcTemplate jdbc;
    public final ObjectMapper json;
    public final TransactionTemplate tx;
    public final ModuleTopicStore topics;
    private final ReadingDraftValidator validator;
    private final ReadingScorer scorer;
    public ReadingStore(@org.springframework.beans.factory.annotation.Qualifier("readingJdbc") JdbcTemplate jdbc,ObjectMapper json,@org.springframework.beans.factory.annotation.Qualifier("readingTransactions") PlatformTransactionManager manager,ReadingDraftValidator validator,ReadingScorer scorer) {
        this.jdbc=jdbc;this.json=json;this.tx=new TransactionTemplate(manager);this.topics=new ModuleTopicStore(jdbc,manager,"reading");this.validator=validator;this.scorer=scorer;
    }
    public record Lesson(UUID id,String lifecycle,UUID live,boolean blocked,long revision) {}
    public record Version(UUID id,UUID lessonId,int number,String state,Draft document,int words,int slots,long revision,int schema,String normalizer) {}
    public record Attempt(UUID id,String userId,UUID lessonId,UUID versionId,String status,long revision,String startedAt,String updatedAt,String submittedAt,
                          Integer correct,Integer total,Integer percentage,boolean seen,String lastOperationId,int policy) {}
    public record LessonView(UUID id,String lifecycle,long lessonRevision,UUID versionId,int versionNumber,long draftRevision,Metadata metadata,
                             int wordCount,int slotCount,String categoryName,String categoryNameEn,UUID activeAttemptId,UUID activeVersionId,Integer lastPercentage,UUID lastAttemptId,boolean completedCurrent,boolean newVersion) {}
    public record Workspace(LessonView lesson,Draft document,boolean blocked,boolean hasDraft) {}
    public record AttemptView(UUID id,UUID lessonId,UUID versionId,int versionNumber,String status,long attemptRevision,Metadata metadata,Content content,
                              List<Answer> answers,boolean activityEligible,boolean newVersion,boolean seenFeedbackBeforeStart,String lastOperationId,String savedAt) {}
    public record ResultView(AttemptView attempt,int correct,int total,int percentage,List<Result> results,LessonView nextLesson) {}
    public record HistoryItem(UUID id,UUID lessonId,UUID versionId,int versionNumber,String title,String level,String status,Integer correct,Integer total,Integer percentage,String updatedAt,boolean blocked) {}
    public record Receipt(String resourceId,long revision,String status) {}
    public String encode(Object value) {
        try{return json.writeValueAsString(value);}catch(Exception ex){throw new IllegalArgumentException("Invalid document");}
    }
    public <T>T decode(String value,Class<T> type) {
        try{return json.readValue(value,type);}catch(Exception ex){throw new ReadingFailure(503,"READING_SCHEMA_UNSUPPORTED");}
    }
    public <T>T decode(String value,TypeReference<T> type) {
        try{return json.readValue(value,type);}catch(Exception ex){throw new ReadingFailure(503,"READING_SCHEMA_UNSUPPORTED");}
    }
    public static UUID uuid(Object value){return value==null?null:UUID.fromString(value.toString());}
    public static long number(Map<String,Object> row,String key){return ((Number)row.get(key)).longValue();}
    public static Integer integer(Map<String,Object> row,String key){return row.get(key)==null?null:((Number)row.get(key)).intValue();}
    public static String text(Map<String,Object> row,String key){return row.get(key)==null?null:row.get(key).toString();}
    public static String timestamp(Map<String,Object> row,String key){Object value=row.get(key);return value instanceof java.sql.Timestamp t?t.toInstant().toString():Objects.toString(value,null);}
    public Lesson lesson(UUID id) {
        var rows=jdbc.queryForList("SELECT * FROM reading.reading_lessons WHERE id=?",id.toString());
        if(rows.isEmpty())throw new ReadingFailure(404,"READING_NOT_FOUND");var r=rows.getFirst();
        return new Lesson(id,text(r,"lifecycle"),uuid(r.get("published_version_id")),Boolean.TRUE.equals(r.get("access_blocked")),number(r,"row_revision"));
    }
    public Version version(UUID id) {
        var rows=jdbc.queryForList("SELECT * FROM reading.reading_lesson_versions WHERE id=?",id.toString());
        if(rows.isEmpty())throw new ReadingFailure(404,"READING_NOT_FOUND");var r=rows.getFirst();
        if(number(r,"schema_version")!=1 || !ReadingScorer.NORMALIZER.equals(text(r,"normalizer_version")))throw new ReadingFailure(503,"READING_SCHEMA_UNSUPPORTED");
        Draft document=new Draft(decode(text(r,"metadata_json"),Metadata.class),decode(text(r,"public_content_json"),Content.class),decode(text(r,"private_key_json"),new TypeReference<List<Key>>(){}));
        return new Version(id,uuid(r.get("lesson_id")),integer(r,"version_number"),text(r,"state"),document,integer(r,"word_count"),integer(r,"slot_count"),number(r,"row_revision"),1,ReadingScorer.NORMALIZER);
    }
    public Attempt owned(UUID id,String user) {
        var rows=jdbc.queryForList("SELECT * FROM reading.reading_attempts WHERE id=? AND user_id=?",id.toString(),user);
        if(rows.isEmpty())throw new ReadingFailure(404,"READING_NOT_FOUND");return attempt(rows.getFirst());
    }
    private Attempt attempt(Map<String,Object> r) {
        return new Attempt(uuid(r.get("id")),text(r,"user_id"),uuid(r.get("lesson_id")),uuid(r.get("version_id")),text(r,"status"),number(r,"attempt_revision"),
                timestamp(r,"started_at"),timestamp(r,"updated_at"),timestamp(r,"submitted_at"),integer(r,"correct_count"),integer(r,"total"),integer(r,"percentage"),
                Boolean.TRUE.equals(r.get("seen_feedback_before_start")),text(r,"last_operation_id"),integer(r,"scoring_policy_version"));
    }
    public void available(Lesson lesson){if(lesson.blocked())throw new ReadingFailure(403,"READING_CONTENT_BLOCKED");}
    public void lock(String scope) {
        Integer result=jdbc.execute(connection->{
            // SQL Server defers BEGIN until first write: establish it on this bound connection.
            try(var begin=connection.createStatement()){begin.execute("IF @@TRANCOUNT=0 BEGIN TRANSACTION");}
            var statement=connection.prepareCall("{? = call sys.sp_getapplock(?,?,?,?,?)}");
            statement.registerOutParameter(1,java.sql.Types.INTEGER);
            statement.setString(2,"reading:"+scope);statement.setString(3,"Exclusive");
            statement.setString(4,"Transaction");statement.setInt(5,5000);statement.setString(6,"public");
            return statement;
        },(org.springframework.jdbc.core.CallableStatementCallback<Integer>)statement->{statement.execute();return statement.getInt(1);});
        if(result==null || result<0)throw new ReadingFailure(503,"READING_BUSY");
    }
    public <T>T transaction(Supplier<T> operation){return tx.execute(status->operation.get());}
    public String hash(Object body){try{JsonNode tree=json.valueToTree(body);String canonical=encode(sorted(tree));return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(canonical.getBytes(StandardCharsets.UTF_8)));}catch(Exception ex){throw new IllegalArgumentException("Invalid operation");}}
    private JsonNode sorted(JsonNode node){
        if(node.isObject()){var out=json.createObjectNode();TreeSet<String> names=new TreeSet<>();node.fieldNames().forEachRemaining(names::add);for(String name:names)out.set(name,sorted(node.get(name)));return out;}
        if(node.isArray()){var out=json.createArrayNode();node.forEach(child->out.add(sorted(child)));return out;}return node;
    }
    public Receipt operation(String user,String action,String resource,String key,Object body,Supplier<Receipt> mutation) {
        if(key==null || !key.matches("[A-Za-z0-9_-]{8,100}"))throw new ReadingFailure(400,"READING_OPERATION_KEY_REQUIRED");
        // Caller already owns resource and checked its current block fence; mutation and receipt share this transaction.
        String digest=hash(body);
        var rows=jdbc.queryForList("SELECT request_hash,receipt_json FROM reading.reading_operations WHERE user_id=? AND action=? AND resource_id=? AND operation_key=?",user,action,resource,key);
        if(!rows.isEmpty()) {
            if(!digest.equals(text(rows.getFirst(),"request_hash")))throw new ReadingFailure(409,"READING_IDEMPOTENCY_MISMATCH");
            return decode(text(rows.getFirst(),"receipt_json"),Receipt.class);
        }
        Receipt receipt=mutation.get();
        jdbc.update("INSERT reading.reading_operations(user_id,action,resource_id,operation_key,request_hash,receipt_json) VALUES(?,?,?,?,?,?)",user,action,resource,key,digest,encode(receipt));
        return receipt;
    }
    private Version draft(UUID lesson){var ids=jdbc.queryForList("SELECT id FROM reading.reading_lesson_versions WHERE lesson_id=? AND state='DRAFT'",String.class,lesson.toString());return ids.isEmpty()?null:version(UUID.fromString(ids.getFirst()));}
    public Workspace workspace(UUID id){Lesson l=lesson(id);Version d=draft(id);boolean hasDraft=d!=null;if(d==null && l.live()!=null)d=version(l.live());return new Workspace(view(l,d,null),d==null?null:d.document(),l.blocked(),hasDraft);}
    private void audit(String user,String action,UUID lesson,UUID version,long revision,String reason){jdbc.update("INSERT reading.reading_content_audit(actor,action,lesson_id,version_id,revision,reason) VALUES(?,?,?,?,?,?)",user,action,lesson.toString(),version==null?null:version.toString(),revision,reason);}
    public Workspace create(String user,String key,SaveDraft body){
        Receipt receipt=transaction(()->{lock("create:"+user);return operation(user,"CREATE","CREATE",key,body,()->{
            Validation validation=validator.require(body.document(),false);UUID lesson=UUID.randomUUID(),version=UUID.randomUUID();
            if(body.document().metadata().categoryId()!=null)topics.validate(List.of(body.document().metadata().categoryId()));
            jdbc.update("INSERT reading.reading_lessons(id,actor) VALUES(?,?)",lesson.toString(),user);insertVersion(lesson,version,1,body.document(),validation);
            audit(user,"CREATE",lesson,version,0,null);return new Receipt(lesson.toString(),0,"DRAFT");});});
        return workspace(UUID.fromString(receipt.resourceId()));
    }
    private void insertVersion(UUID lesson,UUID version,int number,Draft document,Validation validation){
        bounded(document);
        jdbc.update("INSERT reading.reading_lesson_versions(id,lesson_id,version_number,state,title,level,category_id,metadata_json,public_content_json,private_key_json,word_count,slot_count) VALUES(?,?,?,'DRAFT',?,?,?,?,?,?,?,?)",
                version.toString(),lesson.toString(),number,document.metadata().title(),document.metadata().level(),document.metadata().categoryId(),encode(document.metadata()),encode(document.content()),encode(document.key()),validation.wordCount(),validation.slotCount());
    }
    private void bounded(Draft draft){if(encode(draft.content()).getBytes(StandardCharsets.UTF_8).length>262144 || encode(draft.key()).getBytes(StandardCharsets.UTF_8).length>131072)throw new ReadingFailure(413,"READING_BODY_TOO_LARGE");}
    public Workspace ensureDraft(UUID id,String user,String key,Mutation body){
        transaction(()->{lock("lesson:"+id);Lesson l=lesson(id);return operation(user,"DRAFT",id.toString(),key,body,()->{
            if(l.revision()!=body.expectedRevision())throw new ReadingFailure(409,"READING_REVISION_CONFLICT");
            Version current=draft(id);if(current==null){Version live=version(l.live());int next=jdbc.queryForObject("SELECT MAX(version_number)+1 FROM reading.reading_lesson_versions WHERE lesson_id=?",Integer.class,id.toString());
                UUID nextId=UUID.randomUUID();insertVersion(id,nextId,next,live.document(),validator.require(live.document(),false));}
            return new Receipt(id.toString(),l.revision(),"DRAFT");});});return workspace(id);
    }
    public Workspace saveDraft(UUID id,String user,String key,SaveDraft body){
        transaction(()->{lock("lesson:"+id);Lesson l=lesson(id);return operation(user,"SAVE_DRAFT",id.toString(),key,body,()->{
            Version d=draft(id);if(d==null || d.revision()!=body.expectedRevision())throw new ReadingFailure(409,"READING_REVISION_CONFLICT");
            Validation v=validator.require(body.document(),false);bounded(body.document());Metadata m=body.document().metadata();
            if(m.categoryId()!=null && !Objects.equals(m.categoryId(),d.document().metadata().categoryId()))topics.validate(List.of(m.categoryId()));
            jdbc.update("UPDATE reading.reading_lesson_versions SET title=?,level=?,category_id=?,metadata_json=?,public_content_json=?,private_key_json=?,word_count=?,slot_count=?,row_revision=row_revision+1 WHERE id=? AND state='DRAFT'",
                    m.title(),m.level(),m.categoryId(),encode(m),encode(body.document().content()),encode(body.document().key()),v.wordCount(),v.slotCount(),d.id().toString());
            jdbc.update("UPDATE reading.reading_lessons SET updated_at=SYSUTCDATETIME(),row_revision=row_revision+1,actor=? WHERE id=?",user,id.toString());
            audit(user,"SAVE_DRAFT",id,d.id(),d.revision()+1,null);return new Receipt(id.toString(),d.revision()+1,"DRAFT");});});return workspace(id);
    }
    public Workspace adminMutation(UUID id,String user,String action,String key,Mutation body){
        transaction(()->{lock("lesson:"+id);Lesson l=lesson(id);return operation(user,action,id.toString(),key,body,()->{
            if(l.revision()!=body.expectedRevision())throw new ReadingFailure(409,"READING_REVISION_CONFLICT");
            String lifecycle=l.lifecycle();UUID live=l.live();boolean blocked=l.blocked();
            switch(action){
                case "PUBLISH" -> {
                    available(l);Version d=draft(id);if(d==null)throw new ReadingFailure(409,"READING_DRAFT_REQUIRED");validator.require(d.document(),true);
                    if(!Objects.equals(d.document().metadata().categoryId(),live==null?null:version(live).document().metadata().categoryId()))topics.validate(List.of(d.document().metadata().categoryId()));
                    jdbc.update("UPDATE reading.reading_lesson_versions SET state='SUPERSEDED' WHERE lesson_id=? AND state='PUBLISHED'",id.toString());
                    jdbc.update("UPDATE reading.reading_lesson_versions SET state='PUBLISHED',published_at=SYSUTCDATETIME() WHERE id=?",d.id().toString());live=d.id();lifecycle="PUBLISHED";
                }
                case "ARCHIVE" -> lifecycle="ARCHIVED";
                case "RESTORE" -> {if(live==null)throw new ReadingFailure(409,"READING_LIVE_REQUIRED");lifecycle="PUBLISHED";}
                case "BLOCK" -> {
                    if(body.reason()==null || body.reason().isBlank() || body.reason().length()>500)throw new ReadingFailure(422,"READING_REASON_REQUIRED");blocked=true;
                    jdbc.update("UPDATE reading.reading_attempts SET status='CANCELLED',attempt_revision=attempt_revision+1,closed_reason=?,updated_at=SYSUTCDATETIME() WHERE lesson_id=? AND status='IN_PROGRESS'",body.reason(),id.toString());
                }
                case "UNBLOCK" -> blocked=false;
                default -> throw new ReadingFailure(400,"READING_REQUEST_INVALID");
            }
            jdbc.update("UPDATE reading.reading_lessons SET lifecycle=?,published_version_id=?,access_blocked=?,row_revision=row_revision+1,updated_at=SYSUTCDATETIME(),actor=? WHERE id=?",lifecycle,live==null?null:live.toString(),blocked,user,id.toString());
            audit(user,action,id,live,l.revision()+1,body.reason());return new Receipt(id.toString(),l.revision()+1,lifecycle);
        });});return workspace(id);
    }
    private LessonView view(Lesson l,Version v,String user){
        if(v==null)return new LessonView(l.id(),l.lifecycle(),l.revision(),null,0,0,null,0,0,null,null,null,null,null,null,false,false);
        String name=null,en=null;Long category=v.document().metadata().categoryId();if(category!=null){var topics=jdbc.queryForList("SELECT name,name_en FROM reading.module_topics WHERE id=?",category);if(!topics.isEmpty()){name=text(topics.getFirst(),"name");en=text(topics.getFirst(),"name_en");}}
        UUID active=null,activeVersion=null,lastId=null;Integer last=null;boolean completed=false;
        if(user!=null){var attempts=jdbc.queryForList("SELECT id,version_id,status,percentage FROM reading.reading_attempts WHERE user_id=? AND lesson_id=? AND status IN('IN_PROGRESS','SUBMITTED') ORDER BY updated_at DESC,id DESC",user,l.id().toString());
            for(var a:attempts){if("IN_PROGRESS".equals(text(a,"status"))){active=uuid(a.get("id"));activeVersion=uuid(a.get("version_id"));}
                else {if(lastId==null){lastId=uuid(a.get("id"));last=integer(a,"percentage");}if(v.id().equals(uuid(a.get("version_id"))))completed=true;}}
        }
        return new LessonView(l.id(),l.lifecycle(),l.revision(),v.id(),v.number(),v.revision(),v.document().metadata(),v.words(),v.slots(),name,en,active,activeVersion,last,lastId,completed,activeVersion!=null && !activeVersion.equals(v.id()));
    }
    public LessonView detail(UUID id,String user){Lesson l=lesson(id);available(l);if(l.live()==null || !"PUBLISHED".equals(l.lifecycle()))throw new ReadingFailure(404,"READING_NOT_FOUND");return view(l,version(l.live()),user);}
    public Page<LessonView> catalog(String user,boolean admin,String keyword,String level,Long category,String status,int page,int size){
        page(page,size);String term=Objects.toString(keyword,"").strip();if(term.length()>200)throw new ReadingFailure(400,"READING_REQUEST_INVALID");
        // Filter before pagination; one indexed query, no learner DTO contains passage or private key.
        String select=" FROM reading.reading_lessons l JOIN reading.reading_lesson_versions v ON v.id="+(admin?"COALESCE((SELECT TOP 1 d.id FROM reading.reading_lesson_versions d WHERE d.lesson_id=l.id AND d.state='DRAFT'),l.published_version_id)":"l.published_version_id");
        String where=" WHERE 1=1";List<Object> args=new ArrayList<>();
        if(!admin)where+=" AND l.lifecycle='PUBLISHED' AND l.access_blocked=0";
        if(!term.isEmpty()){where+=" AND CHARINDEX(?,v.title)>0";args.add(term);}
        if(level!=null && !level.isBlank()){where+=" AND v.level=?";args.add(level);}
        if(category!=null){where+=" AND v.category_id=?";args.add(category);}
        if(status!=null && !status.isBlank()){
            if(admin){if("HAS_DRAFT".equals(status))where+=" AND EXISTS(SELECT 1 FROM reading.reading_lesson_versions d WHERE d.lesson_id=l.id AND d.state='DRAFT')";else{where+=" AND l.lifecycle=?";args.add(status);}}
            else if("IN_PROGRESS".equals(status)){where+=" AND EXISTS(SELECT 1 FROM reading.reading_attempts a WHERE a.lesson_id=l.id AND a.user_id=? AND a.status='IN_PROGRESS')";args.add(user);}
            else if("COMPLETED".equals(status)){where+=" AND EXISTS(SELECT 1 FROM reading.reading_attempts a WHERE a.version_id=v.id AND a.user_id=? AND a.status='SUBMITTED')";args.add(user);}
        }
        long total=jdbc.queryForObject("SELECT COUNT_BIG(*)"+select+where,Long.class,args.toArray());
        List<Object> pageArgs=new ArrayList<>(args);pageArgs.add((long)page*size);pageArgs.add(size);
        var rows=jdbc.queryForList("SELECT l.id,l.lifecycle,l.row_revision AS lesson_revision,v.id AS version_id,v.version_number,v.row_revision AS draft_revision,v.metadata_json,v.word_count,v.slot_count,v.schema_version,v.normalizer_version,t.name AS category_name,t.name_en AS category_name_en"
                +select+" LEFT JOIN reading.module_topics t ON t.id=v.category_id"+where+" ORDER BY COALESCE(v.published_at,l.updated_at) DESC,l.id DESC OFFSET ? ROWS FETCH NEXT ? ROWS ONLY",pageArgs.toArray());
        Map<UUID,List<Map<String,Object>>> attemptsByLesson=new HashMap<>();
        if(!admin && user!=null && !rows.isEmpty()){
            var attemptArgs=new ArrayList<Object>();attemptArgs.add(user);
            rows.forEach(r->attemptArgs.add(r.get("id").toString()));
            var attempts=jdbc.queryForList("SELECT id,lesson_id,version_id,status,percentage FROM reading.reading_attempts WHERE user_id=? AND lesson_id IN ("
                    +String.join(",",Collections.nCopies(rows.size(),"?"))+") AND status IN('IN_PROGRESS','SUBMITTED') ORDER BY updated_at DESC,id DESC",attemptArgs.toArray());
            for(var a:attempts)attemptsByLesson.computeIfAbsent(uuid(a.get("lesson_id")),ignored->new ArrayList<>()).add(a);
        }
        List<LessonView> items=rows.stream().map(r->{
            if(number(r,"schema_version")!=1 || !ReadingScorer.NORMALIZER.equals(text(r,"normalizer_version")))throw new ReadingFailure(503,"READING_SCHEMA_UNSUPPORTED");
            UUID id=uuid(r.get("id")),versionId=uuid(r.get("version_id")),active=null,activeVersion=null,lastId=null;
            Integer last=null;boolean completed=false;
            for(var a:attemptsByLesson.getOrDefault(id,List.of())){
                if("IN_PROGRESS".equals(text(a,"status"))){active=uuid(a.get("id"));activeVersion=uuid(a.get("version_id"));}
                else {if(lastId==null){lastId=uuid(a.get("id"));last=integer(a,"percentage");}if(versionId.equals(uuid(a.get("version_id"))))completed=true;}
            }
            return new LessonView(id,text(r,"lifecycle"),number(r,"lesson_revision"),versionId,integer(r,"version_number"),number(r,"draft_revision"),
                    decode(text(r,"metadata_json"),Metadata.class),integer(r,"word_count"),integer(r,"slot_count"),text(r,"category_name"),text(r,"category_name_en"),
                    active,activeVersion,last,lastId,completed,activeVersion!=null && !activeVersion.equals(versionId));
        }).toList();
        return page(items,page,size,total);
    }
    public static void page(int page,int size){if(page<0 || size<1 || size>50 || (long)page*size>Integer.MAX_VALUE)throw new ReadingFailure(400,"READING_PAGE_INVALID");}
    public static <T>Page<T> page(List<T> items,int page,int size,long total){int pages=(int)((total+size-1)/size);return new Page<>(items,page,size,total,pages,page+1<pages,page>0);}
    public List<Map<String,Object>> categories(){return jdbc.queryForList("SELECT t.id,t.name,t.name_en AS nameEn,t.is_active AS active FROM reading.module_topics t WHERE EXISTS(SELECT 1 FROM reading.reading_lessons l JOIN reading.reading_lesson_versions v ON v.id=l.published_version_id WHERE v.category_id=t.id AND l.lifecycle='PUBLISHED' AND l.access_blocked=0) ORDER BY t.name,t.id");}
    public List<Map<String,Object>> versions(UUID id){lesson(id);return jdbc.queryForList("SELECT id,version_number AS versionNumber,state,title,row_revision AS revision,published_at AS publishedAt FROM reading.reading_lesson_versions WHERE lesson_id=? ORDER BY version_number DESC",id.toString());}
    public Validation validate(UUID id){Version draft=draft(id);if(draft==null)throw new ReadingFailure(409,"READING_DRAFT_REQUIRED");return validator.validate(draft.document(),true);}
    public List<Result> preview(Preview body){validator.require(body.document(),true);return scorer.grade(body.document(),body.answers());}

    public AttemptView start(UUID lessonId,String user,String key,Start body){return startOrRestart(lessonId,user,key,body,null);}
    public AttemptView restart(UUID lessonId,String user,String key,Restart body){return startOrRestart(lessonId,user,key,null,body);}
    private AttemptView startOrRestart(UUID lessonId,String user,String key,Start start,Restart restart){
        Receipt receipt=transaction(()->{
            lock("lesson:"+lessonId);Lesson l=lesson(lessonId);available(l);
            return operation(user,restart==null?"START":"RESTART",lessonId.toString(),key,restart==null?start:restart,()->{
                var active=jdbc.queryForList("SELECT * FROM reading.reading_attempts WHERE user_id=? AND lesson_id=? AND status='IN_PROGRESS'",user,lessonId.toString());
                if(restart==null && !active.isEmpty())return new Receipt(text(active.getFirst(),"id"),number(active.getFirst(),"attempt_revision"),"IN_PROGRESS");
                if(!"PUBLISHED".equals(l.lifecycle()) || l.live()==null)throw new ReadingFailure(409,"READING_LESSON_UNAVAILABLE");
                String expected=restart==null?start.expectedPublishedVersionId():restart.expectedPublishedVersionId();
                if(!l.live().equals(uuid(expected)))throw new ReadingFailure(409,"READING_VERSION_CHANGED");
                if(restart!=null){
                    if(active.isEmpty() || !Objects.equals(uuid(active.getFirst().get("id")),uuid(restart.expectedActiveId())) || number(active.getFirst(),"attempt_revision")!=restart.expectedRevision())throw new ReadingFailure(409,"READING_REVISION_CONFLICT");
                    jdbc.update("UPDATE reading.reading_attempts SET status='ABANDONED',attempt_revision=attempt_revision+1,updated_at=SYSUTCDATETIME() WHERE id=?",restart.expectedActiveId());
                }
                UUID id=UUID.randomUUID();boolean seen=jdbc.queryForObject("SELECT COUNT(*) FROM reading.reading_attempts WHERE user_id=? AND lesson_id=? AND status='SUBMITTED'",Integer.class,user,lessonId.toString())>0;
                jdbc.update("INSERT reading.reading_attempts(id,user_id,lesson_id,version_id,seen_feedback_before_start,last_operation_id) VALUES(?,?,?,?,?,?)",id.toString(),user,lessonId.toString(),l.live().toString(),seen,key);
                return new Receipt(id.toString(),0,"IN_PROGRESS");
            });
        });return getAttempt(UUID.fromString(receipt.resourceId()),user);
    }
    public AttemptView getAttempt(UUID id,String user){Attempt a=owned(id,user);Lesson l=lesson(a.lessonId());available(l);return attemptView(a,l);}
    private AttemptView attemptView(Attempt a,Lesson lesson){Version v=version(a.versionId());
        return new AttemptView(a.id(),a.lessonId(),a.versionId(),v.number(),a.status(),a.revision(),v.document().metadata(),v.document().content(),answers(a.id()),
                "IN_PROGRESS".equals(a.status()) && !lesson.blocked(),lesson.live()!=null && !lesson.live().equals(a.versionId()),a.seen(),a.lastOperationId(),a.updatedAt());
    }
    public boolean activity(UUID id,String user){Attempt a=owned(id,user);available(lesson(a.lessonId()));if(!"IN_PROGRESS".equals(a.status()))throw new ReadingFailure(409,"READING_ATTEMPT_CLOSED");return true;}
    public List<Answer> answers(UUID id){return jdbc.queryForList("SELECT answer_json FROM reading.reading_attempt_answers WHERE attempt_id=? ORDER BY slot_id",String.class,id.toString()).stream().map(s->decode(s,Answer.class)).toList();}
    public AttemptView saveAnswers(UUID id,String user,String key,Answers body,boolean submit){
        Attempt initial=owned(id,user);
        transaction(()->{lock("lesson:"+initial.lessonId());Lesson l=lesson(initial.lessonId());available(l);Attempt a=owned(id,user);
            return operation(user,submit?"SUBMIT":"ANSWERS",id.toString(),key,body,()->{
                if(!"IN_PROGRESS".equals(a.status())){
                    if(submit && "SUBMITTED".equals(a.status()))return new Receipt(id.toString(),a.revision(),a.status());
                    throw new ReadingFailure(409,"READING_ATTEMPT_CLOSED");
                }
                if(a.revision()!=body.expectedRevision())throw new ReadingFailure(409,"READING_REVISION_CONFLICT");
                if(a.policy()!=1)throw new ReadingFailure(503,"READING_SCHEMA_UNSUPPORTED");
                Version v=version(a.versionId());List<Answer> canonical=scorer.canonical(v.document().content(),body.answers());
                jdbc.update("DELETE FROM reading.reading_attempt_answers WHERE attempt_id=?",id.toString());
                jdbc.batchUpdate("INSERT reading.reading_attempt_answers(attempt_id,slot_id,answer_json,review_flag,answer_state) VALUES(?,?,?,?,?)",
                        canonical.stream().map(answer->new Object[]{id.toString(),answer.slotId(),encode(answer),answer.reviewFlag(),ReadingScorer.isAnswered(answer)?"ANSWERED":"UNANSWERED"}).toList());
                if(submit){List<Result> results=scorer.grade(v.document(),canonical);int correct=(int)results.stream().filter(Result::correct).count(),total=results.size();
                    jdbc.batchUpdate("INSERT reading.reading_attempt_results(attempt_id,slot_id,result_json) VALUES(?,?,?)",
                            results.stream().map(result->new Object[]{id.toString(),result.slotId(),encode(result)}).toList());
                    jdbc.update("UPDATE reading.reading_attempts SET status='SUBMITTED',correct_count=?,total=?,percentage=?,submitted_at=SYSUTCDATETIME() WHERE id=?",correct,total,(int)Math.round(100d*correct/total),id.toString());}
                jdbc.update("UPDATE reading.reading_attempts SET attempt_revision=attempt_revision+1,updated_at=SYSUTCDATETIME(),last_operation_id=? WHERE id=?",key,id.toString());
                return new Receipt(id.toString(),a.revision()+1,submit?"SUBMITTED":"IN_PROGRESS");
            });
        });return getAttempt(id,user);
    }
    public AttemptView abandon(UUID id,String user,String key,Mutation body){Attempt initial=owned(id,user);
        transaction(()->{lock("lesson:"+initial.lessonId());available(lesson(initial.lessonId()));Attempt a=owned(id,user);return operation(user,"ABANDON",id.toString(),key,body,()->{
            if(!"IN_PROGRESS".equals(a.status()))throw new ReadingFailure(409,"READING_ATTEMPT_CLOSED");if(a.revision()!=body.expectedRevision())throw new ReadingFailure(409,"READING_REVISION_CONFLICT");
            jdbc.update("UPDATE reading.reading_attempts SET status='ABANDONED',attempt_revision=attempt_revision+1,updated_at=SYSUTCDATETIME(),last_operation_id=? WHERE id=?",key,id.toString());
            return new Receipt(id.toString(),a.revision()+1,"ABANDONED");});});return getAttempt(id,user);
    }
    public ResultView result(UUID id,String user){Attempt a=owned(id,user);Lesson l=lesson(a.lessonId());available(l);if(!"SUBMITTED".equals(a.status()))throw new ReadingFailure(409,"READING_ATTEMPT_CLOSED");
        List<Result> results=jdbc.queryForList("SELECT result_json FROM reading.reading_attempt_results WHERE attempt_id=? ORDER BY slot_id",String.class,id.toString()).stream().map(s->decode(s,Result.class)).toList();
        var next=jdbc.queryForList("SELECT TOP 1 l.id FROM reading.reading_lessons l JOIN reading.reading_lesson_versions v ON v.id=l.published_version_id WHERE l.lifecycle='PUBLISHED' AND l.access_blocked=0 AND l.id<>? ORDER BY CASE WHEN v.level=? THEN 0 ELSE 1 END,v.published_at DESC,l.id DESC",String.class,a.lessonId().toString(),version(a.versionId()).document().metadata().level());
        return new ResultView(attemptView(a,l),a.correct(),a.total(),a.percentage(),results,next.isEmpty()?null:detail(UUID.fromString(next.getFirst()),user));
    }
    public Page<HistoryItem> history(String user,String status,String level,String from,String to,int page,int size){
        page(page,size);String where=" WHERE a.user_id=?";List<Object> args=new ArrayList<>(List.of(user));
        if(status!=null && !status.isBlank()){where+=" AND a.status=?";args.add(status);}
        if(level!=null && !level.isBlank()){where+=" AND v.level=?";args.add(level);}
        java.time.ZoneId zone=java.time.ZoneId.of("Asia/Ho_Chi_Minh");
        if(from!=null && !from.isBlank()){where+=" AND a.updated_at>=?";args.add(java.sql.Timestamp.from(java.time.LocalDate.parse(from).atStartOfDay(zone).toInstant()));}
        if(to!=null && !to.isBlank()){where+=" AND a.updated_at<?";args.add(java.sql.Timestamp.from(java.time.LocalDate.parse(to).plusDays(1).atStartOfDay(zone).toInstant()));}
        String join=" FROM reading.reading_attempts a JOIN reading.reading_lesson_versions v ON v.id=a.version_id JOIN reading.reading_lessons l ON l.id=a.lesson_id";
        long total=jdbc.queryForObject("SELECT COUNT_BIG(*)"+join+where,Long.class,args.toArray());args.add((long)page*size);args.add(size);
        var rows=jdbc.queryForList("SELECT a.*,v.version_number,v.title,v.level,l.access_blocked"+join+where+" ORDER BY a.updated_at DESC,a.id DESC OFFSET ? ROWS FETCH NEXT ? ROWS ONLY",args.toArray());
        return page(rows.stream().map(r->new HistoryItem(uuid(r.get("id")),uuid(r.get("lesson_id")),uuid(r.get("version_id")),integer(r,"version_number"),Boolean.TRUE.equals(r.get("access_blocked"))?null:text(r,"title"),text(r,"level"),text(r,"status"),integer(r,"correct_count"),integer(r,"total"),integer(r,"percentage"),timestamp(r,"updated_at"),Boolean.TRUE.equals(r.get("access_blocked")))).toList(),page,size,total);
    }
    public Map<String,Object> progress(String user){
        Long completed=jdbc.queryForObject("SELECT COUNT_BIG(DISTINCT l.id) FROM reading.reading_lessons l JOIN reading.reading_attempts a ON a.version_id=l.published_version_id WHERE l.lifecycle='PUBLISHED' AND l.access_blocked=0 AND a.user_id=? AND a.status='SUBMITTED'",Long.class,user);
        Long active=jdbc.queryForObject("SELECT COUNT_BIG(*) FROM reading.reading_attempts a JOIN reading.reading_lessons l ON l.id=a.lesson_id WHERE a.user_id=? AND a.status='IN_PROGRESS' AND l.access_blocked=0",Long.class,user);
        return Map.of("completedCurrent",completed,"active",active);
    }
}
