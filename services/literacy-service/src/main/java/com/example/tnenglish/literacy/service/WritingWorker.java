package com.example.tnenglish.literacy.service;

import com.example.tnenglish.literacy.service.WritingCatalog;
import com.example.tnenglish.literacy.config.WritingSettings;
import com.example.tnenglish.literacy.service.WritingEvaluationGateway;
import com.example.tnenglish.literacy.repository.WritingDb;
import com.example.tnenglish.literacy.util.WritingText;
import com.example.tnenglish.literacy.exception.WritingFailure;
import org.springframework.stereotype.Component;
import org.springframework.scheduling.annotation.Scheduled;
import jakarta.annotation.PreDestroy;
import java.util.*;
import java.util.concurrent.*;
import static com.example.tnenglish.literacy.repository.WritingDb.*;

/** SQL is authoritative across instances; expired RUNNING jobs are never automatically redispatched. */
@Component
public class WritingWorker {
    private final WritingDb db;private final WritingSettings settings;private final WritingCatalog catalog;
    private final WritingEvaluationGateway gateway;private final WritingReportValidator validator;
    private final ExecutorService executor=Executors.newFixedThreadPool(2);
    private final Set<UUID> local=ConcurrentHashMap.newKeySet();
    private record Job(UUID id,UUID token,UUID version,String text,String connectionId){}
    public WritingWorker(WritingDb db,WritingSettings settings,WritingCatalog catalog,WritingEvaluationGateway gateway,WritingReportValidator validator){this.db=db;this.settings=settings;this.catalog=catalog;this.gateway=gateway;this.validator=validator;}
    @Scheduled(fixedDelay=2000)
    public void dispatch(){
        if(!settings.worker)return;
        try {
            // Recovery is a terminal UNKNOWN, never an automatic provider retry after a crash/timeout.
            db.transaction(()->{db.lock("domain");db.jdbc.update("UPDATE writing.writing_evaluations SET state='FAILED',error_code='WRITING_PROVIDER_OUTCOME_UNKNOWN',reservation_state='UNKNOWN',completed_at=SYSUTCDATETIME(),claim_token=NULL WHERE state='RUNNING' AND (lease_until<SYSUTCDATETIME() OR dispatched_at<DATEADD(second,-110,SYSUTCDATETIME()))");return null;});
            if(!settings.available()||local.size()>=2)return;
            Job job=db.transaction(()->claim());if(job!=null){local.add(job.id());executor.submit(()->run(job));}
        }catch(RuntimeException ignored){/* Health/database errors do not expose essay/SQL/provider payloads in logs. */}
    }
    private Job claim(){
        db.lock("domain");
        int running=db.jdbc.queryForObject("SELECT COUNT(*) FROM writing.writing_evaluations WHERE state='RUNNING'",Integer.class);if(running>=2)return null;
        var rows=db.jdbc.queryForList("""
            SELECT TOP (1) e.id,e.config_hash,e.ai_connection_id,s.submitted_text,w.version_id,l.access_blocked
            FROM writing.writing_evaluations e JOIN writing.writing_submissions s ON s.id=e.submission_id
            JOIN writing.writing_works w ON w.id=s.work_id JOIN writing.writing_lessons l ON l.id=w.lesson_id
            WHERE e.state='QUEUED' ORDER BY e.created_at,e.id
            """);
        if(rows.isEmpty())return null;var row=rows.getFirst();UUID id=uuid(row.get("id"));
        String connection=row.get("ai_connection_id")==null?"":row.get("ai_connection_id").toString();
        settings.pinVersion(connection);
        if(Boolean.TRUE.equals(row.get("access_blocked"))||!settings.fingerprint(db).equals(text(row,"config_hash"))){
            db.jdbc.update("UPDATE writing.writing_evaluations SET state='FAILED',error_code=?,reservation_state='RELEASED',completed_at=SYSUTCDATETIME() WHERE id=? AND state='QUEUED'",Boolean.TRUE.equals(row.get("access_blocked"))?"WRITING_CONTENT_BLOCKED":"WRITING_CONFIG_CHANGED",id.toString());return null;
        }
        UUID token=UUID.randomUUID();
        db.jdbc.update("UPDATE writing.writing_evaluations SET state='RUNNING',claim_token=?,lease_until=DATEADD(second,150,SYSUTCDATETIME()),dispatched_at=SYSUTCDATETIME() WHERE id=? AND state='QUEUED'",token.toString(),id.toString());
        return new Job(id,token,uuid(row.get("version_id")),text(row,"submitted_text"),connection);
    }
    private void run(Job job){
        try(var scope=com.example.tnenglish.common.ai.AiConnectionRegistry.openScope()) {
            settings.pinVersion(job.connectionId());
            var task=catalog.publicDocument(job.version());var segments=WritingText.segments(job.text());
            var response=gateway.evaluate(task,segments);var result=validator.validate(response.text(),task,segments);
            db.transaction(()->{
                db.lock("domain");var row=catalog.version(job.version());catalog.available(uuid(row.get("lesson_id")));
                boolean reported=response.inputTokens()>0&&response.outputTokens()>0;
                int changed=db.jdbc.update("UPDATE writing.writing_evaluations SET state=?,reservation_state='CONSUMED',usage_state=?,input_tokens=?,output_tokens=?,completed_at=SYSUTCDATETIME(),claim_token=NULL WHERE id=? AND claim_token=? AND state='RUNNING' AND lease_until>SYSUTCDATETIME() AND dispatched_at>DATEADD(second,-110,SYSUTCDATETIME())","SCORED".equals(result.outcome())?"SUCCEEDED":"NOT_ASSESSABLE",reported?"REPORTED":"UNKNOWN",reported?response.inputTokens():null,reported?response.outputTokens():null,job.id().toString(),job.token().toString());
                if(changed==1)db.jdbc.update("INSERT writing.writing_evaluation_results(evaluation_id,outcome,task_score,organisation_score,vocabulary_score,grammar_score,practice_score,report_json) VALUES(?,?,?,?,?,?,?,?)",job.id().toString(),result.outcome(),result.task(),result.organisation(),result.vocabulary(),result.grammar(),result.score(),db.encode(result.report()));
                return null;
            });
        }catch(RuntimeException error){
            String code=error instanceof WritingFailure f?f.code:"WRITING_PROVIDER_UNAVAILABLE";
            try{db.transaction(()->{db.lock("domain");db.jdbc.update("UPDATE writing.writing_evaluations SET state='FAILED',error_code=?,reservation_state='UNKNOWN',completed_at=SYSUTCDATETIME(),claim_token=NULL WHERE id=? AND claim_token=? AND state='RUNNING'",code,job.id().toString(),job.token().toString());return null;});}catch(RuntimeException ignored){}
        }finally{local.remove(job.id());}
    }
    @Scheduled(fixedDelay=20000)
    public void heartbeat(){
        if(!settings.worker)return;
        for(UUID id:local)try{db.jdbc.update("UPDATE writing.writing_evaluations SET lease_until=DATEADD(second,150,SYSUTCDATETIME()) WHERE id=? AND state='RUNNING' AND dispatched_at>DATEADD(second,-110,SYSUTCDATETIME())",id.toString());}catch(RuntimeException ignored){}
    }
    @PreDestroy public void stop(){executor.shutdown();}
}
