package com.example.tnenglish.ai;

import com.example.tnenglish.common.ai.*;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.server.ResponseStatusException;
import java.util.*;
import java.util.concurrent.Semaphore;

/** API-owned policy. No policy row means legacy behavior, never an implicit migration. */
@Service
public class AiVoicePolicyService {
    private static final Set<String> TASKS=Set.of("speaking.realtime","speaking.voice-preview","speaking.tts");
    private final JdbcTemplate jdbc;
    private final AiConnectionRegistry registry;
    private final ObjectMapper mapper;
    private final TransactionTemplate tx;
    private final AiVoiceSampleGenerator generator;
    private final AiConnectionVerificationService validation;
    private final Semaphore slots=new Semaphore(2);
    private final Set<String> generating=java.util.concurrent.ConcurrentHashMap.newKeySet();
    public record Editor(AiVoicePolicy policy,String assignedConnectionId,String connectionName,String model,boolean stale,List<String> verifiedVoices) {}
    public record Save(String connectionId,long expectedRevision,String defaultVoice,List<AiVoicePolicy.Voice> voices) {}
    public AiVoicePolicyService(JdbcTemplate jdbc,AiConnectionRegistry registry,ObjectMapper mapper,
                                PlatformTransactionManager manager,AiConnectionVerificationService validation) {
        this.jdbc=jdbc;this.registry=registry;this.mapper=mapper;tx=new TransactionTemplate(manager);
        generator=new AiVoiceSampleGenerator(mapper);this.validation=validation;
    }
    public Editor editor(String task) {
        task(task);
        AiVoicePolicy policy=read(task);
        String id=assigned(task);
        var verified=id.isEmpty()?List.<String>of():jdbc.query("SELECT voice_id FROM tnenglish.dbo.ai_voice_samples WHERE connection_id=CONVERT(uniqueidentifier,?)",(r,n)->r.getString(1),id);
        var connection=registry.connections().stream().filter(c->c.id().equalsIgnoreCase(id)).findFirst();
        return new Editor(policy,id,connection.map(AiConnectionRegistry.View::name).orElse(""),connection.map(AiConnectionRegistry.View::model).orElse(""),policy.managed()&&!policy.connectionId().equalsIgnoreCase(id),verified);
    }
    /** Consumer reads are fail-closed on a changed assignment; no policy remains fully backwards compatible. */
    public AiVoicePolicy effective(String task) {
        task(task);
        AiVoicePolicy p=read(task);
        if(p.managed() && (!registry.enabled() || !p.connectionId().equalsIgnoreCase(assigned(task)))) throw unavailable();
        return p;
    }
    private AiVoicePolicy read(String task) {
        try {
            var rows=jdbc.query("SELECT connection_id,revision,default_voice,voices_json FROM tnenglish.dbo.ai_voice_policies WHERE task=?",
                    (r,n)->new AiVoicePolicy(true,r.getString(1),r.getLong(2),r.getString(3),decode(r.getString(4))),task);
            return rows.isEmpty()?AiVoicePolicy.legacy():rows.getFirst();
        } catch(ResponseStatusException ex){throw ex;} catch(RuntimeException ex){throw unavailable();}
    }
    private List<AiVoicePolicy.Voice> decode(String json) {
        try{return mapper.readValue(json,new TypeReference<List<AiVoicePolicy.Voice>>(){});}
        catch(Exception ex){throw unavailable();}
    }
    public AiVoicePolicy save(String task,Save request,String actor) {
        task(task);
        if(request==null || request.expectedRevision()<0 || request.voices()==null || request.voices().isEmpty() || request.voices().size()>24) throw invalid();
        uuid(request.connectionId());
        var ids=new HashSet<String>();
        for(var v:request.voices()) {
            if(v==null || !voice(v.id()) || !ids.add(v.id()) || !label(v.name(),100) || v.name().isBlank() || !label(v.language(),80)) throw invalid();
        }
        if(!ids.contains(request.defaultVoice())) throw invalid();
        return tx.execute(status->{
            jdbc.queryForObject("SELECT id FROM tnenglish.dbo.ai_registry_mutex WITH(UPDLOCK,HOLDLOCK) WHERE id=1",Integer.class);
            if(!registry.enabled() || !request.connectionId().equalsIgnoreCase(assigned(task))) throw conflict();
            AiVoicePolicy old=read(task);
            if(old.revision()!=request.expectedRevision()) throw conflict();
            var sampleArgs=new java.util.ArrayList<Object>();sampleArgs.add(request.connectionId());sampleArgs.addAll(ids);
            var verified=jdbc.queryForList("SELECT voice_id FROM tnenglish.dbo.ai_voice_samples WHERE connection_id=CONVERT(uniqueidentifier,?) AND voice_id COLLATE Latin1_General_100_BIN2 IN ("
                    +String.join(",",java.util.Collections.nCopies(ids.size(),"?"))+")",String.class,sampleArgs.toArray());
            if(verified.size()!=ids.size() || !new HashSet<>(verified).equals(ids))
                throw new ResponseStatusException(HttpStatus.PRECONDITION_FAILED,"VOICE_VERIFICATION_REQUIRED");
            String json=encode(request.voices());
            if(old.managed()) jdbc.update("UPDATE tnenglish.dbo.ai_voice_policies SET connection_id=CONVERT(uniqueidentifier,?),revision=revision+1,default_voice=?,voices_json=?,updated_by=?,updated_at=SYSUTCDATETIME() WHERE task=?",request.connectionId(),request.defaultVoice(),json,actor,task);
            else jdbc.update("INSERT tnenglish.dbo.ai_voice_policies(task,connection_id,revision,default_voice,voices_json,updated_by) VALUES(?,CONVERT(uniqueidentifier,?),1,?,?,?)",task,request.connectionId(),request.defaultVoice(),json,actor);
            AiVoicePolicy next=read(task);
            jdbc.update("INSERT tnenglish.dbo.ai_voice_policy_audit(task,actor,previous_json,next_json) VALUES(?,?,?,?)",task,actor,encode(old),encode(next));
            return next;
        });
    }
    public AiVoiceCatalog.Page catalog(String task,String connectionId,String pageToken) {
        task(task);uuid(connectionId);
        var candidate=candidate(task,connectionId,"");
        if("speaking.realtime".equals(task)) {
            // Live and TTS catalogs are NOT interchangeable. These are candidates, not verified claims.
            var names=List.of("Zephyr","Puck","Charon","Kore","Fenrir","Leda","Orus","Aoede","Callirrhoe","Autonoe","Enceladus","Iapetus","Umbriel","Algieba","Despina","Erinome","Algenib","Rasalgethi","Laomedeia","Achernar","Alnilam","Schedar","Gacrux","Pulcherrima","Achird","Zubenelgenubi","Vindemiatrix","Sadachbia","Sadaltager","Sulafat");
            return new AiVoiceCatalog.Page(true,names.stream().map(id->new AiVoiceCatalog.Voice(id,id,"","")).toList(),"","");
        }
        return validation.voices(new AiConnectionVerificationService.VoiceRequest(candidate,pageToken));
    }
    public AiVoiceSampleGenerator.Sample preview(String task,String connectionId,String voice,boolean generate) {
        task(task);uuid(connectionId);if(!voice(voice)) throw invalid();
        var c=candidate(task,connectionId,voice);
        var cached=sample(connectionId,voice);
        if(cached!=null) return cached;
        if(!generate) throw new ResponseStatusException(HttpStatus.NOT_FOUND,"VOICE_SAMPLE_MISSING");
        String key=connectionId.toLowerCase(Locale.ROOT)+":"+voice;
        if(!generating.add(key)) throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS,"VOICE_BUSY");
        if(!slots.tryAcquire()) {generating.remove(key);throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS,"VOICE_BUSY");}
        try {
            var sample=generator.generate(c);
            if(sample.audio().length<=44 || sample.audio().length>2097152) throw unavailable();
            tx.executeWithoutResult(status->{
                jdbc.queryForObject("SELECT id FROM tnenglish.dbo.ai_registry_mutex WITH(UPDLOCK,HOLDLOCK) WHERE id=1",Integer.class);
                if(!connectionId.equalsIgnoreCase(assigned(task))) throw conflict();
                if(sample(connectionId,voice)==null) jdbc.update("INSERT tnenglish.dbo.ai_voice_samples(connection_id,voice_id,mime,audio) VALUES(CONVERT(uniqueidentifier,?),?,?,?)",connectionId,voice,sample.mime(),sample.audio());
            });
            return sample;
        } catch(InterruptedException ex){Thread.currentThread().interrupt();throw unavailable();}
        catch(AiVoiceSampleGenerator.Failure ex){
            // Only a fixed internal code, never provider payload/key/URL or exception message.
            org.slf4j.LoggerFactory.getLogger(AiVoicePolicyService.class).warn("Voice sample generation failed: task={}, code={}",task,ex.code());
            throw new ResponseStatusException("VOICE_RATE_LIMITED".equals(ex.code())?HttpStatus.TOO_MANY_REQUESTS:
                    "VOICE_TIMEOUT".equals(ex.code())?HttpStatus.GATEWAY_TIMEOUT:HttpStatus.BAD_GATEWAY,ex.code());
        }
        catch(ResponseStatusException ex){throw ex;} catch(Exception ex){throw unavailable();}
        finally{slots.release();generating.remove(key);}
    }
    public AiVoiceSampleGenerator.Sample learnerSample(String task,String voice) {
        var policy=effective(task);
        if(!policy.managed() || policy.voices().stream().noneMatch(v->v.id().equals(voice))) throw invalid();
        var sample=sample(policy.connectionId(),voice);
        if(sample==null) throw unavailable();
        return sample;
    }
    private AiVoiceSampleGenerator.Sample sample(String id,String voice) {
        var rows=jdbc.query("SELECT mime,audio FROM tnenglish.dbo.ai_voice_samples WHERE connection_id=CONVERT(uniqueidentifier,?) AND voice_id COLLATE Latin1_General_100_BIN2=?",(r,n)->new AiVoiceSampleGenerator.Sample(r.getString(1),r.getBytes(2)),id,voice);
        return rows.isEmpty()?null:rows.getFirst();
    }
    private AiConnectionVerificationService.Candidate candidate(String task,String id,String voice) {
        if(!registry.enabled() || !id.equalsIgnoreCase(assigned(task))) throw conflict();
        var p=registry.version(task,id);
        return new AiConnectionVerificationService.Candidate(p.baseUrl(),p.apiKey(),p.model(),p.capability(),p.region(),voice,"","");
    }
    private String assigned(String task){return registry.bindings().stream().filter(b->b.task().equals(task)).map(b->b.connectionId()==null?"":b.connectionId()).findFirst().orElse("");}
    private String encode(Object value){try{return mapper.writeValueAsString(value);}catch(Exception ex){throw unavailable();}}
    private static boolean label(String s,int max){return s!=null&&s.length()<=max&&s.chars().noneMatch(Character::isISOControl);}
    private static boolean voice(String s){return s!=null&&s.matches("[A-Za-z0-9_-]{1,160}");}
    private static void uuid(String id){try{UUID.fromString(id);}catch(Exception ex){throw invalid();}}
    private static void task(String task){if(task==null || !TASKS.contains(task))throw invalid();}
    private static ResponseStatusException invalid(){return new ResponseStatusException(HttpStatus.BAD_REQUEST,"VOICE_INVALID");}
    private static ResponseStatusException unavailable(){return new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,"VOICE_UNAVAILABLE");}
    private static ResponseStatusException conflict(){return new ResponseStatusException(HttpStatus.CONFLICT,"VOICE_POLICY_CONFLICT");}
}
