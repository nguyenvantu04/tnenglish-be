package com.example.tnenglish.ai;

import com.example.tnenglish.common.ai.AiAllowance;
import com.example.tnenglish.client.AuthApiClient;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;
import java.time.*;
import java.util.*;

/** Product allowances, never provider billing. Module ledgers remain authoritative for consumption. */
@Service
public class AiAllowanceService {
    public static final Map<String,String> ZONES=Map.of("speaking.practice","Asia/Ho_Chi_Minh","writing.grading","Asia/Ho_Chi_Minh",
            "reading.explanation","UTC","vocabulary.context-reading","UTC","vocabulary.word-lookup","UTC");
    private final JdbcTemplate jdbc;
    private final TransactionTemplate tx;
    private final AuthApiClient auth;
    public AiAllowanceService(JdbcTemplate source, PlatformTransactionManager manager, AuthApiClient auth) {
        jdbc=new JdbcTemplate(Objects.requireNonNull(source.getDataSource())); jdbc.setQueryTimeout(5);
        tx=new TransactionTemplate(manager); this.auth=auth;
    }
    public record Policy(String feature,String plan,Integer dailyLimit,long revision,Integer baseline,Instant observedAt,String timezone) {}
    public record Usage(String feature,String plan,String timezone,String period,Instant resetsAt,Integer baseline,Integer limit,
                        Long used,Long remaining,int bonus,boolean blocked,long revision,String state) {}
    public record PolicyChange(String feature,String plan,Integer dailyLimit,long expectedRevision,String reason,String requestId) {}
    public record Adjustment(String feature,int bonus,boolean blocked,long expectedRevision,String period,String reason,String requestId) {}
    public List<Policy> policies() {
        return jdbc.query("SELECT p.feature,p.[plan],p.daily_limit,p.revision,b.daily_limit,b.observed_at FROM dbo.ai_allowance_policies p LEFT JOIN dbo.ai_allowance_baselines b ON b.feature=p.feature ORDER BY p.feature,p.[plan]",
                (r,n)->new Policy(r.getString(1),r.getString(2),(Integer)r.getObject(3),r.getLong(4),(Integer)r.getObject(5),
                        r.getTimestamp(6)==null?null:r.getTimestamp(6).toInstant(),ZONES.get(r.getString(1))));
    }
    public void baseline(String module,AiAllowance.Request request) {
        validateFeature(request.feature());
        if(!request.feature().startsWith(module+".") || request.baseline()<1 || request.baseline()>1000000) throw invalid();
        tx.executeWithoutResult(s->{lock("baseline:"+request.feature());
            if(jdbc.update("UPDATE dbo.ai_allowance_baselines SET daily_limit=?,observed_at=SYSUTCDATETIME() WHERE feature=?",request.baseline(),request.feature())==0)
                jdbc.update("INSERT dbo.ai_allowance_baselines(feature,daily_limit) VALUES(?,?)",request.feature(),request.baseline());
        });
    }
    public AiAllowance.Decision decision(String module,AiAllowance.Request request) {
        baseline(module,request);
        String plan=plan(request.userId());
        var policy=policies().stream().filter(p->p.feature().equals(request.feature())&&p.plan().equals(plan)).findFirst().orElseThrow(AiAllowanceService::unavailable);
        LocalDate day=LocalDate.now(ZoneId.of(ZONES.get(request.feature())));
        var rows=jdbc.queryForList("SELECT bonus,blocked FROM dbo.ai_allowance_adjustments WHERE user_id=? AND feature=? AND period_key=?",request.userId(),request.feature(),day);
        int bonus=rows.isEmpty()?0:((Number)rows.getFirst().get("bonus")).intValue();
        boolean blocked=!rows.isEmpty()&&Boolean.TRUE.equals(rows.getFirst().get("blocked"));
        return new AiAllowance.Decision(Math.min(1000000,(policy.dailyLimit()==null?request.baseline():policy.dailyLimit())+bonus),blocked);
    }
    private String plan(String user) {
        uuid(user);
        var account=auth.getAllowanceSummary(user);
        if(account==null || account.deactivated()==null) throw unavailable();
        if(Boolean.TRUE.equals(account.deactivated())) throw new ResponseStatusException(HttpStatus.FORBIDDEN,"AI_ALLOWANCE_BLOCKED");
        return account.hasPremium()?"PREMIUM":"FREE";
    }
    public Map<String,Object> user(String id) {
        var result=new LinkedHashMap<>(self(id));
        result.put("history",history(id));
        return result;
    }
    /** Self-service projection never reads or exposes administrator adjustment audit. */
    public Map<String,Object> self(String id) {
        uuid(id);
        var account=auth.getAllowanceSummary(id);
        if(account==null || account.deactivated()==null) throw unavailable();
        if(Boolean.TRUE.equals(account.deactivated())) throw new ResponseStatusException(HttpStatus.FORBIDDEN,"AI_ALLOWANCE_BLOCKED");
        String plan=account.hasPremium()?"PREMIUM":"FREE";
        List<Usage> rows=new ArrayList<>();
        for(String feature:ZONES.keySet().stream().sorted().toList()) rows.add(usage(id,feature,plan));
        var result=new LinkedHashMap<String,Object>();
        result.put("plan",plan); result.put("premiumExpiresAt",account.premiumExpiresAt());
        result.put("features",rows); result.put("observedAt",Instant.now());
        return result;
    }
    private Usage usage(String user,String feature,String plan) {
        validateFeature(feature);
        ZoneId zone=ZoneId.of(ZONES.get(feature)); LocalDate day=LocalDate.now(zone);
        var policies=policies(); var policy=policies.stream().filter(p->p.feature().equals(feature)&&p.plan().equals(plan)).findFirst().orElseThrow(AiAllowanceService::unavailable);
        var rows=jdbc.queryForList("SELECT bonus,blocked,revision FROM dbo.ai_allowance_adjustments WHERE user_id=? AND feature=? AND period_key=?",user,feature,day);
        int bonus=rows.isEmpty()?0:((Number)rows.getFirst().get("bonus")).intValue();
        boolean blocked=!rows.isEmpty()&&Boolean.TRUE.equals(rows.getFirst().get("blocked"));
        long revision=rows.isEmpty()?0:((Number)rows.getFirst().get("revision")).longValue();
        Integer limit=policy.dailyLimit()!=null?policy.dailyLimit():policy.baseline();
        if(limit!=null) limit=Math.min(1000000,limit+bonus);
        Long used=null; String state="AVAILABLE";
        try { used=consumption(user,feature,day); if(used==null) state="UNTRACKED"; }
        catch(org.springframework.dao.DataAccessException ex) { state="UNAVAILABLE"; }
        if(limit==null) state="BASELINE_UNKNOWN";
        return new Usage(feature,plan,zone.getId(),day.toString(),day.plusDays(1).atStartOfDay(zone).toInstant(),policy.baseline(),limit,
                used,limit==null||used==null?null:blocked?0L:Math.max(0L,limit-used),bonus,blocked,revision,state);
    }
    private Long consumption(String user,String feature,LocalDate day) {
        return switch(feature) {
            case "speaking.practice" -> jdbc.queryForObject("SELECT COALESCE(SUM(CONVERT(bigint,CASE WHEN state='HELD' THEN reserved_seconds ELSE settled_seconds END)),0) FROM tnenglish_speaking.dbo.speaking_reservations WHERE user_id=? AND period_key=? AND state<>'RELEASED'",Long.class,user,day.toString());
            case "writing.grading" -> jdbc.queryForObject("SELECT COUNT_BIG(*) FROM tnenglish_literacy.writing.writing_evaluations WHERE user_id=? AND quota_date=? AND is_retry=0",Long.class,user,day);
            case "reading.explanation" -> jdbc.queryForObject("SELECT COUNT_BIG(*) FROM tnenglish_literacy.reading.reading_ai_usage WHERE user_id=? AND created_at>=?",Long.class,user,day.atStartOfDay());
            case "vocabulary.context-reading" -> jdbc.queryForObject("SELECT COUNT_BIG(*) FROM tnenglish_vocabulary.dbo.vocabulary_context_reading WHERE owner_id=? AND created_at>=?",Long.class,user,day.atStartOfDay());
            case "vocabulary.word-lookup" -> jdbc.queryForObject("SELECT CASE WHEN EXISTS(SELECT 1 FROM tnenglish_vocabulary.dbo.word_lookup_tracking WHERE id=1 AND complete_from<=?) THEN (SELECT COUNT_BIG(*) FROM tnenglish_vocabulary.dbo.word_lookup_usage WHERE user_id=? AND period_key=? AND state<>'RELEASED') ELSE NULL END",Long.class,day,user,day);
            default -> null;
        };
    }
    public List<Map<String,Object>> history(String user) {
        return user==null?jdbc.queryForList("SELECT TOP(50) actor,action,feature,[plan],before_value,after_value,reason,created_at FROM dbo.ai_allowance_audit WHERE user_id IS NULL ORDER BY id DESC"):
                jdbc.queryForList("SELECT TOP(50) actor,action,feature,period_key,before_value,after_value,reason,created_at FROM dbo.ai_allowance_audit WHERE user_id=? ORDER BY id DESC",user);
    }
    public void policy(PolicyChange change,String actor) {
        validateFeature(change.feature());reason(change.reason());uuid(change.requestId());
        if(!Set.of("FREE","PREMIUM").contains(change.plan()) || change.expectedRevision()<0 || (change.dailyLimit()!=null&&(change.dailyLimit()<0||change.dailyLimit()>1000000))) throw invalid();
        tx.executeWithoutResult(s->{lock("policy:"+change.feature()+":"+change.plan());
            String after=Objects.toString(change.dailyLimit(),"INHERIT");
            if(replayed(change.requestId(),actor,"POLICY",null,change.feature(),change.plan(),after,change.reason())) return;
            var before=policies().stream().filter(p->p.feature().equals(change.feature())&&p.plan().equals(change.plan())).findFirst().orElseThrow(AiAllowanceService::unavailable);
            int count=jdbc.update("UPDATE dbo.ai_allowance_policies SET daily_limit=?,revision=revision+1,updated_at=SYSUTCDATETIME() WHERE feature=? AND [plan]=? AND revision=?",change.dailyLimit(),change.feature(),change.plan(),change.expectedRevision());
            if(count!=1) throw conflict();
            audit(change.requestId(),actor,"POLICY",null,change.feature(),change.plan(),null,Objects.toString(before.dailyLimit(),"INHERIT"),after,change.reason());
        });
    }
    public void adjust(String user,Adjustment change,String actor) {
        validateFeature(change.feature());reason(change.reason());uuid(change.requestId());
        String plan=plan(user);
        if(change.bonus()<0||change.bonus()>1000000||change.expectedRevision()<0) throw invalid();
        tx.executeWithoutResult(s->{lock("user:"+user+":"+change.feature());
            LocalDate day=LocalDate.now(ZoneId.of(ZONES.get(change.feature())));
            if(!day.toString().equals(change.period())) throw conflict();
            String after=change.bonus()+":"+change.blocked();
            if(replayed(change.requestId(),actor,"USER",user,change.feature(),null,after,change.reason())) return;
            Usage before=usage(user,change.feature(),plan);
            if(before.revision()!=change.expectedRevision()) throw conflict();
            int count=jdbc.update("UPDATE dbo.ai_allowance_adjustments SET bonus=?,blocked=?,revision=revision+1 WHERE user_id=? AND feature=? AND period_key=? AND revision=?",change.bonus(),change.blocked(),user,change.feature(),day,change.expectedRevision());
            if(count==0) jdbc.update("INSERT dbo.ai_allowance_adjustments(user_id,feature,period_key,bonus,blocked,revision) VALUES(?,?,?,?,?,1)",user,change.feature(),day,change.bonus(),change.blocked());
            audit(change.requestId(),actor,"USER",user,change.feature(),null,day,before.bonus()+":"+before.blocked(),after,change.reason());
        });
    }
    private boolean replayed(String request,String actor,String action,String user,String feature,String plan,String after,String reason) {
        var rows=jdbc.queryForList("SELECT actor,action,user_id,feature,[plan],after_value,reason FROM dbo.ai_allowance_audit WHERE request_id=CONVERT(uniqueidentifier,?)",request);
        if(rows.isEmpty()) return false;
        var row=rows.getFirst();
        if(!Objects.equals(row.get("actor"),actor)||!Objects.equals(row.get("action"),action)||!Objects.equals(row.get("user_id"),user)||!Objects.equals(row.get("feature"),feature)||!Objects.equals(row.get("plan"),plan)||!Objects.equals(row.get("after_value"),after)||!Objects.equals(row.get("reason"),reason)) throw conflict();
        return true;
    }
    private void audit(String request,String actor,String action,String user,String feature,String plan,LocalDate period,String before,String after,String reason) {
        jdbc.update("INSERT dbo.ai_allowance_audit(request_id,actor,action,user_id,feature,[plan],period_key,before_value,after_value,reason) VALUES(CONVERT(uniqueidentifier,?),?,?,?,?,?,?,?,?,?)",request,actor,action,user,feature,plan,period,before,after,reason);
    }
    private void lock(String key) {
        // SQL Server JDBC defers the server transaction after setAutoCommit(false).
        // A zero-row catalog read starts that implicit transaction before the procedure;
        // EXEC alone can return -999 because @LockOwner='Transaction' needs @@TRANCOUNT > 0.
        // Keep the lock, subsequent writes and audit on the same Spring-bound connection.
        Integer result=jdbc.queryForObject("DECLARE @prime int = (SELECT TOP 1 1 FROM sys.objects WHERE 1=0); "
                + "DECLARE @r int; EXEC @r=sys.sp_getapplock @Resource=?,@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=3000; SELECT @r",Integer.class,"ai-allowance:"+key);
        if(result==null||result<0) throw unavailable();
    }
    private static void validateFeature(String feature) { if(!ZONES.containsKey(Objects.toString(feature,""))) throw invalid(); }
    private static void uuid(String value) { try{ UUID.fromString(value); }catch(RuntimeException ex){throw invalid();} }
    private static void reason(String value) { if(value==null||value.strip().length()<5||value.length()>500||value.chars().anyMatch(Character::isISOControl)) throw invalid(); }
    private static ResponseStatusException invalid(){return new ResponseStatusException(HttpStatus.BAD_REQUEST,"AI_ALLOWANCE_INVALID");}
    private static ResponseStatusException conflict(){return new ResponseStatusException(HttpStatus.CONFLICT,"AI_ALLOWANCE_CONFLICT");}
    private static ResponseStatusException unavailable(){return new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,"AI_ALLOWANCE_UNAVAILABLE");}
}
