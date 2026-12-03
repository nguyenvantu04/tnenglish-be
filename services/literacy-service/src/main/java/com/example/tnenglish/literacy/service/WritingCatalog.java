package com.example.tnenglish.literacy.service;

import com.example.tnenglish.common.topics.ModuleTopicStore;
import com.example.tnenglish.literacy.repository.WritingDb;
import com.example.tnenglish.literacy.exception.WritingFailure;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import java.util.*;
import static com.example.tnenglish.literacy.repository.WritingDb.*;
import static com.example.tnenglish.literacy.dto.WritingModels.*;

/** Published documents never change. All domain writes share a short database lock, never a network call. */
@Service
public class WritingCatalog {
    public static final String RUBRIC = "TN_GENERAL_WRITING_V1";
    public final ModuleTopicStore topics;
    private final WritingDb db;
    private final WritingTaskTypes types;
    public WritingCatalog(WritingDb db, @org.springframework.beans.factory.annotation.Qualifier("writingTransactions") PlatformTransactionManager manager, WritingTaskTypes types) {
        this.db=db; this.types=types; topics=new ModuleTopicStore(db.jdbc,manager,"writing");
    }
    public Map<String,Object> lesson(UUID id) {
        var rows=db.jdbc.queryForList("SELECT * FROM writing.writing_lessons WHERE id=?",id.toString());
        if(rows.isEmpty())throw new WritingFailure(404,"WRITING_NOT_FOUND");return rows.getFirst();
    }
    public Map<String,Object> version(UUID id) {
        var rows=db.jdbc.queryForList("SELECT * FROM writing.writing_lesson_versions WHERE id=?",id.toString());
        if(rows.isEmpty())throw new WritingFailure(404,"WRITING_NOT_FOUND");return rows.getFirst();
    }
    public Document document(UUID id){return db.decode(text(version(id),"document_json"),Document.class);}
    public Document publicDocument(UUID id) {
        return publicDocument(document(id));
    }
    private Document publicDocument(Document d) {
        return new Document(d.title(),d.level(),d.type(),d.categoryId(),d.summary(),d.prompt(),d.recipient(),d.purpose(),d.points(),d.min(),d.max(),d.minutes(),d.checklist(),d.rights(),null,d.rubricVersion());
    }
    public void available(UUID id){if(Boolean.TRUE.equals(lesson(id).get("access_blocked")))throw new WritingFailure(403,"WRITING_CONTENT_BLOCKED");}
    public PublicTask detail(UUID id,String user) {
        var l=lesson(id);available(id);
        if(!"PUBLISHED".equals(l.get("lifecycle"))||l.get("published_version_id")==null)throw new WritingFailure(404,"WRITING_NOT_FOUND");
        UUID v=uuid(l.get("published_version_id"));
        var active=db.jdbc.queryForList("SELECT id FROM writing.writing_works WHERE user_id=? AND lesson_id=? AND lifecycle='OPEN'",String.class,user,id.toString());
        return new PublicTask(id,v,(int)number(version(v),"version_number"),text(l,"lifecycle"),false,publicDocument(v),active.isEmpty()?null:UUID.fromString(active.getFirst()),number(l,"row_revision"));
    }
    public Page<PublicTask> catalog(String user,String q,String level,String type,Long category,int page,int size) {
        page(page,size);String term=Objects.toString(q,"").strip();if(term.length()>100)throw new WritingFailure(400,"WRITING_REQUEST_INVALID");
        String where=" FROM writing.writing_lessons l JOIN writing.writing_lesson_versions v ON v.id=l.published_version_id WHERE l.lifecycle='PUBLISHED' AND l.access_blocked=0 AND (?='' OR CHARINDEX(?,v.title)>0) AND (?='' OR v.level=?) AND (?='' OR v.task_type=?) AND (? IS NULL OR v.category_id=?)";
        Object[] args={term,term,Objects.toString(level,""),Objects.toString(level,""),Objects.toString(type,""),Objects.toString(type,""),category,category};
        long total=db.jdbc.queryForObject("SELECT COUNT_BIG(*)"+where,Long.class,args);
        var values=new ArrayList<Object>(Arrays.asList(args));values.add((long)page*size);values.add(size);
        var rows=db.jdbc.queryForList("SELECT l.id,l.lifecycle,l.row_revision,v.id AS version_id,v.version_number,v.document_json"+where+" ORDER BY v.published_at DESC,l.id OFFSET ? ROWS FETCH NEXT ? ROWS ONLY",values.toArray());
        Map<UUID,UUID> active=new HashMap<>();
        if(!rows.isEmpty()){
            var workArgs=new ArrayList<Object>();workArgs.add(user);rows.forEach(r->workArgs.add(r.get("id").toString()));
            for(var w:db.jdbc.queryForList("SELECT id,lesson_id FROM writing.writing_works WHERE user_id=? AND lifecycle='OPEN' AND lesson_id IN ("
                    +String.join(",",Collections.nCopies(rows.size(),"?"))+")",workArgs.toArray()))active.putIfAbsent(uuid(w.get("lesson_id")),uuid(w.get("id")));
        }
        var items=rows.stream().map(r->new PublicTask(uuid(r.get("id")),uuid(r.get("version_id")),(int)number(r,"version_number"),text(r,"lifecycle"),false,
                publicDocument(db.decode(text(r,"document_json"),Document.class)),active.get(uuid(r.get("id"))),number(r,"row_revision"))).toList();
        return new Page<>(items,page,size,total,(int)((total+size-1)/size));
    }
    public Page<AdminTask> adminList(String q,int page,int size,String level,String type,String state){
        page(page,size);String term=Objects.toString(q,"").strip();if(term.length()>100)throw new WritingFailure(400,"WRITING_REQUEST_INVALID");
        String filter=Objects.toString(state,"");if(!Set.of("","DRAFT","PUBLISHED","ARCHIVED","blocked").contains(filter))throw new WritingFailure(400,"WRITING_REQUEST_INVALID");
        String where=" FROM writing.writing_lessons l OUTER APPLY(SELECT TOP(1) v.id,v.state,v.row_revision AS draft_revision,v.document_json,v.level,v.task_type,v.title FROM writing.writing_lesson_versions v WHERE v.lesson_id=l.id AND (v.state='DRAFT' OR v.id=l.published_version_id) ORDER BY CASE WHEN v.state='DRAFT' THEN 0 ELSE 1 END) v WHERE (?='' OR CHARINDEX(?,v.title)>0) AND (?='' OR v.level=?) AND (?='' OR v.task_type=?) AND (?='' OR CASE WHEN l.access_blocked=1 THEN 'blocked' ELSE l.lifecycle END=?)";
        Object[] args={term,term,Objects.toString(level,""),Objects.toString(level,""),Objects.toString(type,""),Objects.toString(type,""),filter,filter};
        long total=db.jdbc.queryForObject("SELECT COUNT_BIG(*)"+where,Long.class,args);
        var values=new ArrayList<Object>(Arrays.asList(args));values.add((long)page*size);values.add(size);
        var rows=db.jdbc.queryForList("SELECT l.id,l.lifecycle,l.access_blocked,l.row_revision,v.id AS version_id,v.state,v.draft_revision,v.document_json"+where+" ORDER BY l.updated_at DESC,l.id OFFSET ? ROWS FETCH NEXT ? ROWS ONLY",values.toArray());
        var items=rows.stream().map(r->new AdminTask(uuid(r.get("id")),text(r,"lifecycle"),Boolean.TRUE.equals(r.get("access_blocked")),number(r,"row_revision"),
                uuid(r.get("version_id")),r.get("version_id")==null?0:number(r,"draft_revision"),"DRAFT".equals(text(r,"state")),
                r.get("version_id")==null?null:db.decode(text(r,"document_json"),Document.class))).toList();
        return new Page<>(items,page,size,total,(int)((total+size-1)/size));
    }
    private UUID draftId(UUID id){var rows=db.jdbc.queryForList("SELECT id FROM writing.writing_lesson_versions WHERE lesson_id=? AND state='DRAFT'",String.class,id.toString());return rows.isEmpty()?null:UUID.fromString(rows.getFirst());}
    public AdminTask workspace(UUID id){var l=lesson(id);UUID v=draftId(id);boolean draft=v!=null;if(v==null)v=uuid(l.get("published_version_id"));return new AdminTask(id,text(l,"lifecycle"),Boolean.TRUE.equals(l.get("access_blocked")),number(l,"row_revision"),v,v==null?0:number(version(v),"row_revision"),draft,v==null?null:document(v));}
    public void validate(Document d,boolean publishing){ validate(d,publishing,null); }
    private void validate(Document d,boolean publishing,String previousType){
        if(d==null)throw new WritingFailure(422,"WRITING_CONTENT_INVALID");
        required(d.title(),1,200);required(d.level(),2,2);required(d.type(),1,16);
        if(!Set.of("A1","A2","B1","B2","C1","C2").contains(d.level()))throw new WritingFailure(422,"WRITING_CONTENT_INVALID");
        types.validateSelection(d.type(),previousType,publishing);
        if(db.encode(d).length()>24000)throw new WritingFailure(422,"WRITING_CONTENT_INVALID");
        if(d.categoryId()!=null)topics.validate(List.of(d.categoryId()));
        if(!publishing)return;
        required(d.prompt(),30,4000);required(d.recipient(),3,200);required(d.purpose(),3,300);required(d.rights(),10,1000);
        copy(d.summary(),10,600);
        if(!RUBRIC.equals(d.rubricVersion())||d.min()<20||d.max()<d.min()||d.max()>1000||d.minutes()<1||d.minutes()>120)throw new WritingFailure(422,"WRITING_CONTENT_INVALID");
        if(d.points()==null||d.points().size()<2||d.points().size()>4||d.checklist()==null||d.checklist().size()<2||d.checklist().size()>5)throw new WritingFailure(422,"WRITING_CONTENT_INVALID");
        var ids=new HashSet<String>();for(Point p:d.points()){if(p==null||p.id()==null||!p.id().matches("[A-Za-z0-9_-]{1,40}")||!ids.add(p.id()))throw new WritingFailure(422,"WRITING_CONTENT_INVALID");required(p.text(),5,500);}
        d.checklist().forEach(c->copy(c,5,400));
        // C1/C2 remain hidden until descriptors/content receive a dedicated review.
        if(!Set.of("A1","A2","B1","B2").contains(d.level()))throw new WritingFailure(422,"WRITING_LEVEL_NOT_RELEASED");
    }
    private static void required(String value,int min,int max){if(value==null||value.strip().length()<min||value.length()>max)throw new WritingFailure(422,"WRITING_CONTENT_INVALID");}
    private static void copy(Copy c,int min,int max){if(c==null)throw new WritingFailure(422,"WRITING_CONTENT_INVALID");required(c.vi(),min,max);required(c.en(),min,max);}
    private void insert(UUID lesson,UUID version,int number,Document d){db.jdbc.update("INSERT writing.writing_lesson_versions(id,lesson_id,version_number,title,level,task_type,category_id,document_json) VALUES(?,?,?,?,?,?,?,?)",version.toString(),lesson.toString(),number,d.title(),d.level(),d.type(),d.categoryId(),db.encode(d));}
    private void audit(UUID id,String user,String action,long revision,String reason){db.jdbc.update("INSERT writing.writing_content_audit(actor,lesson_id,action,revision,reason) VALUES(?,?,?,?,?)",user,id.toString(),action,revision,reason);}
    public AdminTask create(String user,String key,SaveDocument body){
        Receipt receipt=db.transaction(()->{db.lock("domain");return db.operation(user,"CREATE","CREATE",key,body,()->{validate(body.document(),false);UUID id=UUID.randomUUID();db.jdbc.update("INSERT writing.writing_lessons(id) VALUES(?)",id.toString());insert(id,UUID.randomUUID(),1,body.document());audit(id,user,"CREATE",0,null);return new Receipt(id,0,"DRAFT",null);});});return workspace(receipt.id());
    }
    public AdminTask save(UUID id,String user,String key,SaveDocument body){
        db.transaction(()->{db.lock("domain");lesson(id);return db.operation(user,"SAVE",id.toString(),key,body,()->{
            var l=lesson(id);revision(number(l,"row_revision"),body.expectedRevision());UUID v=draftId(id);
            UUID previous=v!=null?v:uuid(l.get("published_version_id"));
            validate(body.document(),false,previous==null?null:document(previous).type());
            if(v==null){int n=db.jdbc.queryForObject("SELECT COALESCE(MAX(version_number),0)+1 FROM writing.writing_lesson_versions WHERE lesson_id=?",Integer.class,id.toString());insert(id,UUID.randomUUID(),n,body.document());}
            else{revision(number(version(v),"row_revision"),body.expectedDraftRevision());db.jdbc.update("UPDATE writing.writing_lesson_versions SET title=?,level=?,task_type=?,category_id=?,document_json=?,row_revision=row_revision+1 WHERE id=?",body.document().title(),body.document().level(),body.document().type(),body.document().categoryId(),db.encode(body.document()),v.toString());}
            db.jdbc.update("UPDATE writing.writing_lessons SET row_revision=row_revision+1,updated_at=SYSUTCDATETIME() WHERE id=?",id.toString());audit(id,user,"SAVE",body.expectedRevision()+1,null);return new Receipt(id,body.expectedRevision()+1,"DRAFT",null);
        });});return workspace(id);
    }
    public AdminTask mutate(UUID id,String user,String key,String action,Mutation body){
        db.transaction(()->{db.lock("domain");lesson(id);return db.operation(user,action,id.toString(),key,body,()->{
            var l=lesson(id);revision(number(l,"row_revision"),body.expectedRevision());
            switch(action){
                case "publish" -> {UUID v=draftId(id);if(v==null)throw new WritingFailure(409,"WRITING_DRAFT_REQUIRED");validate(document(v),true);db.jdbc.update("UPDATE writing.writing_lesson_versions SET state='SUPERSEDED' WHERE lesson_id=? AND state='PUBLISHED'",id.toString());db.jdbc.update("UPDATE writing.writing_lesson_versions SET state='PUBLISHED',published_at=SYSUTCDATETIME() WHERE id=?",v.toString());db.jdbc.update("UPDATE writing.writing_lessons SET lifecycle='PUBLISHED',published_version_id=? WHERE id=?",v.toString(),id.toString());}
                case "archive" -> db.jdbc.update("UPDATE writing.writing_lessons SET lifecycle='ARCHIVED' WHERE id=?",id.toString());
                case "restore" -> {if(l.get("published_version_id")==null)throw new WritingFailure(409,"WRITING_DRAFT_REQUIRED");db.jdbc.update("UPDATE writing.writing_lessons SET lifecycle='PUBLISHED' WHERE id=?",id.toString());}
                case "block-access","unblock-access" -> {required(body.reason(),5,500);boolean blocked="block-access".equals(action);db.jdbc.update("UPDATE writing.writing_lessons SET access_blocked=? WHERE id=?",blocked,id.toString());if(blocked){db.jdbc.update("UPDATE e SET state='FAILED',error_code='WRITING_CONTENT_BLOCKED',reservation_state=CASE WHEN dispatched_at IS NULL THEN 'RELEASED' ELSE 'UNKNOWN' END,completed_at=SYSUTCDATETIME(),claim_token=NULL FROM writing.writing_evaluations e JOIN writing.writing_submissions s ON s.id=e.submission_id JOIN writing.writing_works w ON w.id=s.work_id WHERE w.lesson_id=? AND e.state IN('QUEUED','RUNNING')",id.toString());}}
                default -> throw new WritingFailure(400,"WRITING_REQUEST_INVALID");
            }
            db.jdbc.update("UPDATE writing.writing_lessons SET row_revision=row_revision+1,updated_at=SYSUTCDATETIME() WHERE id=?",id.toString());audit(id,user,action,body.expectedRevision()+1,body.reason());return new Receipt(id,body.expectedRevision()+1,action,null);
        });});return workspace(id);
    }
    public List<Map<String,Object>> versions(UUID id){lesson(id);return db.jdbc.queryForList("SELECT id,version_number,state,published_at FROM writing.writing_lesson_versions WHERE lesson_id=? ORDER BY version_number DESC",id.toString());}
}
