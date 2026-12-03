package com.example.tnenglish.literacy.service;

import com.example.tnenglish.literacy.util.WritingText;

import com.example.tnenglish.literacy.service.WritingCatalog;
import com.example.tnenglish.literacy.config.WritingSettings;
import com.example.tnenglish.literacy.repository.WritingDb;
import com.example.tnenglish.literacy.exception.WritingFailure;
import org.springframework.stereotype.Service;
import java.time.*;
import java.util.*;
import static com.example.tnenglish.literacy.repository.WritingDb.*;
import static com.example.tnenglish.literacy.dto.WritingModels.*;

@Service
public class WritingWorkspace {
    public static final String POLICY="WRITING_PRIVACY_V1";
    private final WritingDb db;
    private final WritingCatalog catalog;
    private final WritingSettings settings;
    private com.example.tnenglish.common.ai.AiAllowance allowance;
    @org.springframework.beans.factory.annotation.Autowired
    void useAllowance(@org.springframework.beans.factory.annotation.Qualifier("writingAllowance") com.example.tnenglish.common.ai.AiAllowance allowance){this.allowance=allowance;allowance.register("writing.grading",()->settings.daily);}
    public WritingWorkspace(WritingDb db,WritingCatalog catalog,WritingSettings settings){this.db=db;this.catalog=catalog;this.settings=settings;}
    public Map<String,Object> owned(UUID id,String user){var rows=db.jdbc.queryForList("SELECT * FROM writing.writing_works WHERE id=? AND user_id=?",id.toString(),user);if(rows.isEmpty())throw new WritingFailure(404,"WRITING_NOT_FOUND");return rows.getFirst();}
    public Work get(UUID id,String user){
        var w=owned(id,user);UUID lesson=uuid(w.get("lesson_id")),version=uuid(w.get("version_id"));var l=catalog.lesson(lesson);boolean blocked=Boolean.TRUE.equals(l.get("access_blocked"));
        // Blocked works preserve the learner's own writing, never the withdrawn prompt/report.
        var rows=db.jdbc.queryForList("""
                SELECT s.*,e.id AS evaluation_id,e.sequence AS evaluation_sequence,e.state,e.error_code,e.usage_state,e.practice_score,e.report_json
                FROM (SELECT TOP (50) * FROM writing.writing_submissions WHERE work_id=? ORDER BY sequence DESC) s
                OUTER APPLY(SELECT TOP (1) ev.id,ev.sequence,ev.state,ev.error_code,ev.usage_state,r.practice_score,r.report_json
                    FROM writing.writing_evaluations ev LEFT JOIN writing.writing_evaluation_results r ON r.evaluation_id=ev.id
                    WHERE ev.submission_id=s.id ORDER BY ev.sequence DESC) e ORDER BY s.sequence
                """,id.toString());
        var submissions=rows.stream().map(s->{
            Evaluation evaluation=s.get("evaluation_id")==null?null:new Evaluation(uuid(s.get("evaluation_id")),(int)number(s,"evaluation_sequence"),text(s,"state"),text(s,"error_code"),text(s,"usage_state"),
                    blocked||s.get("report_json")==null?null:db.decode(text(s,"report_json"),com.fasterxml.jackson.databind.JsonNode.class),
                    blocked||s.get("practice_score")==null?null:((Number)s.get("practice_score")).intValue());
            return new Submission(uuid(s.get("id")),(int)number(s,"sequence"),text(s,"submitted_text"),(int)number(s,"word_count"),text(s,"submitted_at"),WritingText.segments(text(s,"submitted_text")),evaluation);
        }).toList();
        return new Work(id,lesson,version,(int)number(catalog.version(version),"version_number"),text(w,"lifecycle"),text(w,"mode"),uuid(w.get("active_edit_ref")),number(w,"row_revision"),text(w,"draft_text"),text(w,"updated_at"),blocked,!version.equals(uuid(l.get("published_version_id"))),blocked?null:catalog.publicDocument(version),submissions);
    }
    public Submission submission(UUID id,UUID sid,String user,boolean blocked){
        owned(id,user);var rows=db.jdbc.queryForList("SELECT * FROM writing.writing_submissions WHERE id=? AND work_id=?",sid.toString(),id.toString());if(rows.isEmpty())throw new WritingFailure(404,"WRITING_NOT_FOUND");var s=rows.getFirst();
        var es=db.jdbc.queryForList("SELECT TOP (1) e.*,r.practice_score,r.report_json FROM writing.writing_evaluations e LEFT JOIN writing.writing_evaluation_results r ON r.evaluation_id=e.id WHERE e.submission_id=? ORDER BY e.sequence DESC",sid.toString());Evaluation evaluation=null;
        if(!es.isEmpty()){var e=es.getFirst();evaluation=new Evaluation(uuid(e.get("id")),(int)number(e,"sequence"),text(e,"state"),text(e,"error_code"),text(e,"usage_state"),blocked||e.get("report_json")==null?null:db.decode(text(e,"report_json"),com.fasterxml.jackson.databind.JsonNode.class),blocked||e.get("practice_score")==null?null:((Number)e.get("practice_score")).intValue());}
        return new Submission(sid,(int)number(s,"sequence"),text(s,"submitted_text"),(int)number(s,"word_count"),text(s,"submitted_at"),WritingText.segments(text(s,"submitted_text")),evaluation);
    }
    public Submission submission(UUID id,UUID sid,String user){var w=owned(id,user);return submission(id,sid,user,Boolean.TRUE.equals(catalog.lesson(uuid(w.get("lesson_id"))).get("access_blocked")));}
    public Page<Map<String,Object>> history(String user,int page,int size,String state){
        page(page,size);String filter=Objects.toString(state,"");
        if(!Set.of("","draft","pending","failed","reviewed","notAssessable","blocked","closed").contains(filter))throw new WritingFailure(400,"WRITING_REQUEST_INVALID");
        String source="""
            SELECT w.id,w.lesson_id AS lessonId,w.lifecycle,w.mode,w.updated_at AS updatedAt,v.title,v.level,v.task_type AS type,
            l.access_blocked AS blocked,(SELECT COUNT(*) FROM writing.writing_submissions s WHERE s.work_id=w.id) AS submissionCount,
            (SELECT TOP (1) e.state FROM writing.writing_submissions s JOIN writing.writing_evaluations e ON e.submission_id=s.id WHERE s.work_id=w.id ORDER BY s.sequence DESC,e.sequence DESC) AS state,
            (SELECT TOP (1) r.practice_score FROM writing.writing_submissions s JOIN writing.writing_evaluations e ON e.submission_id=s.id LEFT JOIN writing.writing_evaluation_results r ON r.evaluation_id=e.id WHERE s.work_id=w.id ORDER BY s.sequence DESC,e.sequence DESC) AS score
            FROM writing.writing_works w JOIN writing.writing_lesson_versions v ON v.id=w.version_id JOIN writing.writing_lessons l ON l.id=w.lesson_id
            WHERE w.user_id=?
            """;
        String where=" FROM ("+source+") h WHERE (?='' OR CASE WHEN h.blocked=1 THEN 'blocked' WHEN h.lifecycle<>'OPEN' THEN 'closed' WHEN h.mode='EDITING' THEN 'draft' WHEN h.state IN('QUEUED','RUNNING') THEN 'pending' WHEN h.state='FAILED' THEN 'failed' WHEN h.state='NOT_ASSESSABLE' THEN 'notAssessable' ELSE 'reviewed' END=?)";
        long total=db.jdbc.queryForObject("SELECT COUNT_BIG(*)"+where,Long.class,user,filter,filter);
        var rows=db.jdbc.queryForList("SELECT h.*"+where+" ORDER BY h.updatedAt DESC,h.id OFFSET ? ROWS FETCH NEXT ? ROWS ONLY",user,filter,filter,(long)page*size,size);
        // Suppress withdrawn metadata while still permitting own-essay export.
        rows.forEach(r->{if(Boolean.TRUE.equals(r.get("blocked"))){r.put("title",null);r.put("score",null);}});
        return new Page<>(rows,page,size,total,(int)((total+size-1)/size));
    }
    public Map<String,Object> progress(String user){return db.jdbc.queryForMap("""
        SELECT (SELECT COUNT(*) FROM writing.writing_works WHERE user_id=? AND lifecycle='OPEN' AND mode='EDITING') AS drafts,
        COUNT(DISTINCT w.lesson_id) AS submittedLessons,COUNT(*) AS submissions,
        COALESCE(SUM(CASE WHEN success.id IS NOT NULL THEN 1 ELSE 0 END),0) AS reviewed
        FROM writing.writing_submissions s JOIN writing.writing_works w ON w.id=s.work_id
        OUTER APPLY(SELECT TOP(1) e.id FROM writing.writing_evaluations e WHERE e.submission_id=s.id AND e.state='SUCCEEDED') success
        WHERE w.user_id=?
        """,user,user);}
    public Map<String,Object> options(String user){
        LocalDate day=LocalDate.now(ZoneId.of("Asia/Ho_Chi_Minh"));int used=db.jdbc.queryForObject("SELECT COUNT(*) FROM writing.writing_evaluations WHERE user_id=? AND quota_date=? AND is_retry=0",Integer.class,user,day);
        int limit=allowance.limit("writing.grading",user,settings.daily);
        return Map.of("gradingAvailable",settings.available(),"writesAvailable",settings.writes,"dailyLimit",limit,"remaining",Math.max(0,limit-used),"maxWords",1000,"maxChars",10000,"minWords",5,"minChars",20,"policyVersion",POLICY);
    }
    private void access(Map<String,Object> w){catalog.available(uuid(w.get("lesson_id")));if(!"OPEN".equals(w.get("lifecycle")))throw new WritingFailure(409,"WRITING_WORK_CLOSED");}
    public Work start(UUID lesson,String user,String key,Start body){
        Receipt receipt=db.transaction(()->{db.lock("domain");catalog.available(lesson);return db.operation(user,"START",lesson.toString(),key,body,()->{
            settings.writable();var l=catalog.lesson(lesson);
            var active=db.jdbc.queryForList("SELECT id FROM writing.writing_works WHERE user_id=? AND lesson_id=? AND lifecycle='OPEN'",String.class,user,lesson.toString());
            if(!active.isEmpty())return new Receipt(UUID.fromString(active.getFirst()),0,"OPEN",null);
            if(!"PUBLISHED".equals(l.get("lifecycle"))||body==null||!Objects.equals(uuid(l.get("published_version_id")),body.expectedPublishedVersionId()))throw new WritingFailure(409,"WRITING_VERSION_CHANGED");
            UUID id=UUID.randomUUID();db.jdbc.update("INSERT writing.writing_works(id,user_id,lesson_id,version_id,active_edit_ref,draft_hash) VALUES(?,?,?,?,?,?)",id.toString(),user,lesson.toString(),body.expectedPublishedVersionId().toString(),UUID.randomUUID().toString(),db.hash(""));return new Receipt(id,0,"OPEN",null);
        });});return get(receipt.id(),user);
    }
    public Work save(UUID id,String user,String key,Draft body){
        db.transaction(()->{db.lock("domain");var w=owned(id,user);access(w);return db.operation(user,"SAVE",id.toString(),key,body,()->{
            settings.writable();revision(number(w,"row_revision"),body.expectedRevision());if(!"EDITING".equals(w.get("mode")))throw new WritingFailure(409,"WRITING_REVIEW_READONLY");String value=WritingText.normalize(body.text());
            if(!value.equals(text(w,"draft_text")))db.jdbc.update("UPDATE writing.writing_works SET draft_text=?,draft_hash=?,row_revision=row_revision+1,updated_at=SYSUTCDATETIME() WHERE id=?",value,db.hash(value),id.toString());return new Receipt(id,number(w,"row_revision")+1,"EDITING",null);
        });});return get(id,user);
    }
    private List<Map<String,Object>> latest(UUID id){return db.jdbc.queryForList("SELECT TOP (1) * FROM writing.writing_submissions WHERE work_id=? ORDER BY sequence DESC",id.toString());}
    private void reserve(UUID submission,String user,boolean retry){
        settings.assessable();LocalDate day=LocalDate.now(ZoneId.of("Asia/Ho_Chi_Minh"));
        int active=db.jdbc.queryForObject("SELECT COUNT(*) FROM writing.writing_evaluations WHERE user_id=? AND state IN('QUEUED','RUNNING')",Integer.class,user);
        if(active>0)throw new WritingFailure(409,"WRITING_SUBMISSION_PENDING");
        int attempts=db.jdbc.queryForObject("SELECT COUNT(*) FROM writing.writing_evaluations WHERE user_id=? AND quota_date=?",Integer.class,user,day);
        int fresh=db.jdbc.queryForObject("SELECT COUNT(*) FROM writing.writing_evaluations WHERE user_id=? AND quota_date=? AND is_retry=0",Integer.class,user,day);
        int global=db.jdbc.queryForObject("SELECT COUNT(*) FROM writing.writing_evaluations WHERE quota_date=?",Integer.class,day);
        int queue=db.jdbc.queryForObject("SELECT COUNT(*) FROM writing.writing_evaluations WHERE state IN('QUEUED','RUNNING')",Integer.class);
        int limit=allowance.limit("writing.grading",user,settings.daily);
        if(limit==0||attempts>=settings.attempts||(!retry&&fresh>=limit)||global>=settings.global)throw new WritingFailure(429,"WRITING_QUOTA_EXCEEDED");
        if(queue>=50)throw new WritingFailure(503,"WRITING_QUEUE_FULL");
        int seq=db.jdbc.queryForObject("SELECT COALESCE(MAX(sequence),0)+1 FROM writing.writing_evaluations WHERE submission_id=?",Integer.class,submission.toString());
        if(retry&&seq>3)throw new WritingFailure(429,"WRITING_RETRY_LIMIT");
        String connection=settings.connectionVersion();
        db.jdbc.update("INSERT writing.writing_evaluations(id,submission_id,user_id,sequence,is_retry,quota_date,config_hash,model,ai_connection_id) VALUES(?,?,?,?,?,?,?,?,CONVERT(uniqueidentifier,?))",UUID.randomUUID().toString(),submission.toString(),user,seq,retry,day,settings.fingerprint(db),settings.config().model(),connection.isEmpty()?null:connection);
    }
    public Work submit(UUID id,String user,String key,Draft body){
        db.transaction(()->{db.lock("domain");var w=owned(id,user);access(w);return db.operation(user,"SUBMIT",id.toString(),key,body,()->{
            revision(number(w,"row_revision"),body.expectedRevision());String value=WritingText.normalize(body.text());WritingText.assessable(value);String hash=db.hash(value);
            var latest=latest(id);
            if(!latest.isEmpty()&&hash.equals(text(latest.getFirst(),"text_hash"))){
                settings.writable();long next=number(w,"row_revision");
                if("EDITING".equals(w.get("mode"))){db.jdbc.update("UPDATE writing.writing_works SET mode='REVIEW',active_edit_ref=NULL,row_revision=row_revision+1,updated_at=SYSUTCDATETIME() WHERE id=?",id.toString());next++;}
                return new Receipt(id,next,"REUSED",uuid(latest.getFirst().get("id")));
            }
            if(!"EDITING".equals(w.get("mode")))throw new WritingFailure(409,"WRITING_REVIEW_READONLY");
            if(!POLICY.equals(body.policyVersion()))throw new WritingFailure(422,"WRITING_PRIVACY_ACK_REQUIRED");settings.assessable();
            UUID sid=UUID.randomUUID();int seq=latest.isEmpty()?1:(int)number(latest.getFirst(),"sequence")+1;
            db.jdbc.update("INSERT writing.writing_submissions(id,work_id,sequence,submitted_text,text_hash,word_count,segments_json,policy_version) VALUES(?,?,?,?,?,?,?,?)",sid.toString(),id.toString(),seq,value,hash,WritingText.count(value),db.encode(WritingText.segments(value)),POLICY);
            reserve(sid,user,false);
            db.jdbc.update("UPDATE writing.writing_works SET draft_text=?,draft_hash=?,mode='REVIEW',active_edit_ref=NULL,row_revision=row_revision+1,updated_at=SYSUTCDATETIME() WHERE id=?",value,hash,id.toString());
            return new Receipt(id,number(w,"row_revision")+1,"REVIEW",sid);
        });});return get(id,user);
    }
    public Work revise(UUID id,String user,String key,Mutation body){
        db.transaction(()->{db.lock("domain");var w=owned(id,user);access(w);return db.operation(user,"REVISE",id.toString(),key,body,()->{
            settings.writable();revision(number(w,"row_revision"),body.expectedRevision());
            if("EDITING".equals(w.get("mode")))return new Receipt(id,number(w,"row_revision"),"EDITING",null);
            var latest=latest(id);if(latest.isEmpty()||!Objects.equals(uuid(latest.getFirst().get("id")),body.sourceSubmissionId()))throw new WritingFailure(409,"WRITING_LATEST_REQUIRED");
            int active=db.jdbc.queryForObject("SELECT COUNT(*) FROM writing.writing_evaluations WHERE submission_id=? AND state IN('QUEUED','RUNNING')",Integer.class,body.sourceSubmissionId().toString());if(active>0)throw new WritingFailure(409,"WRITING_SUBMISSION_PENDING");
            db.jdbc.update("UPDATE writing.writing_works SET mode='EDITING',active_edit_ref=?,row_revision=row_revision+1,updated_at=SYSUTCDATETIME() WHERE id=?",UUID.randomUUID().toString(),id.toString());return new Receipt(id,number(w,"row_revision")+1,"EDITING",body.sourceSubmissionId());
        });});return get(id,user);
    }
    public Work retry(UUID id,UUID sid,String user,String key,Mutation body){
        db.transaction(()->{db.lock("domain");var w=owned(id,user);access(w);return db.operation(user,"RETRY",id+":"+sid,key,body,()->{
            revision(number(w,"row_revision"),body.expectedRevision());var latest=latest(id);if(latest.isEmpty()||!sid.equals(uuid(latest.getFirst().get("id")))||!text(w,"draft_hash").equals(text(latest.getFirst(),"text_hash")))throw new WritingFailure(409,"WRITING_LATEST_REQUIRED");
            var e=db.jdbc.queryForList("SELECT TOP (1) * FROM writing.writing_evaluations WHERE submission_id=? ORDER BY sequence DESC",sid.toString());
            if(e.isEmpty()||!"FAILED".equals(e.getFirst().get("state"))||!Objects.equals(uuid(e.getFirst().get("id")),body.expectedEvaluationId()))throw new WritingFailure(409,"WRITING_RETRY_UNAVAILABLE");
            reserve(sid,user,true);db.jdbc.update("UPDATE writing.writing_works SET mode='REVIEW',active_edit_ref=NULL,row_revision=row_revision+1,updated_at=SYSUTCDATETIME() WHERE id=?",id.toString());return new Receipt(id,number(w,"row_revision")+1,"REVIEW",sid);
        });});return get(id,user);
    }
    /** Explicit restart preserves every old draft/submission and pins the current published version. */
    public Work restart(UUID lesson,String user,String key,Restart body){
        Receipt receipt=db.transaction(()->{db.lock("domain");catalog.available(lesson);return db.operation(user,"RESTART",lesson.toString(),key,body,()->{
            settings.writable();var l=catalog.lesson(lesson);var w=owned(body.expectedWorkId(),user);
            if(!lesson.equals(uuid(w.get("lesson_id")))||!"OPEN".equals(w.get("lifecycle")))throw new WritingFailure(409,"WRITING_WORK_CLOSED");
            revision(number(w,"row_revision"),body.expectedRevision());
            if(!"PUBLISHED".equals(l.get("lifecycle"))||!Objects.equals(uuid(l.get("published_version_id")),body.expectedPublishedVersionId()))throw new WritingFailure(409,"WRITING_VERSION_CHANGED");
            int pending=db.jdbc.queryForObject("SELECT COUNT(*) FROM writing.writing_evaluations e JOIN writing.writing_submissions s ON s.id=e.submission_id WHERE s.work_id=? AND e.state IN('QUEUED','RUNNING')",Integer.class,body.expectedWorkId().toString());
            if(pending>0)throw new WritingFailure(409,"WRITING_SUBMISSION_PENDING");
            db.jdbc.update("UPDATE writing.writing_works SET lifecycle='CLOSED',active_edit_ref=NULL,row_revision=row_revision+1,updated_at=SYSUTCDATETIME() WHERE id=?",body.expectedWorkId().toString());
            UUID id=UUID.randomUUID();db.jdbc.update("INSERT writing.writing_works(id,user_id,lesson_id,version_id,active_edit_ref,draft_hash) VALUES(?,?,?,?,?,?)",id.toString(),user,lesson.toString(),body.expectedPublishedVersionId().toString(),UUID.randomUUID().toString(),db.hash(""));return new Receipt(id,0,"OPEN",null);
        });});return get(receipt.id(),user);
    }
    public void activity(UUID edit,String user){
        var rows=db.jdbc.queryForList("SELECT w.lesson_id FROM writing.writing_works w WHERE w.active_edit_ref=? AND w.user_id=? AND w.lifecycle='OPEN' AND w.mode='EDITING'",String.class,edit.toString(),user);if(rows.isEmpty())throw new WritingFailure(404,"WRITING_ACTIVITY_UNAVAILABLE");catalog.available(UUID.fromString(rows.getFirst()));
    }
}
