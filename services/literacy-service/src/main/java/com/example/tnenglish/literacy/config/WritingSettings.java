package com.example.tnenglish.literacy.config;
import com.example.tnenglish.aicore.llm.LlmConfig;
import com.example.tnenglish.aicore.core.AiEndpointValidator;
import com.example.tnenglish.literacy.repository.WritingDb;
import com.example.tnenglish.literacy.exception.WritingFailure;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
@Component
public class WritingSettings {
 public final boolean writes,grading,worker;
 public final int daily,attempts,global;
 private final LlmConfig config;
 private com.example.tnenglish.common.ai.AiConnectionRegistry registry;
 @org.springframework.beans.factory.annotation.Autowired
 void useRegistry(@org.springframework.beans.factory.annotation.Qualifier("writingRegistry") com.example.tnenglish.common.ai.AiConnectionRegistry registry){this.registry=registry;}
 public WritingSettings(@Value("${app.writing.writes-enabled:true}") boolean writes,@Value("${app.writing.grading-enabled:false}") boolean grading,@Value("${app.writing.worker-enabled:false}") boolean worker,@Value("${app.writing.base-url:}") String base,@Value("${app.writing.api-key:}") String key,@Value("${app.writing.model:}") String model,@Value("${app.writing.daily-limit:5}") int daily,@Value("${app.writing.attempt-limit:15}") int attempts,@Value("${app.writing.global-limit:200}") int global){this.writes=writes;this.grading=grading;this.worker=worker;this.daily=Math.clamp(daily,1,20);this.attempts=Math.clamp(attempts,1,60);this.global=Math.clamp(global,1,1000);config=new LlmConfig(base,key,model);if(config.isConfigured())AiEndpointValidator.resolveChatUri(base);}
 public boolean available(){return grading&&worker&&config().isConfigured();}
 public LlmConfig config(){return registry==null?config:registry.select("writing.grading",()->config,p->new LlmConfig(p.baseUrl(),p.apiKey(),p.model()));}
 public String connectionVersion(){var provider=registry==null?null:registry.resolve("writing.grading");return provider==null?"":provider.versionId();}
 public void pinVersion(String version){if(registry!=null)registry.pinVersions(java.util.Map.of("writing.grading",version==null?"":version));}
 public String fingerprint(WritingDb db){String id=connectionVersion();String version=id.isEmpty()?"":"|SHARED:"+id;var selected=config();return db.hash(selected.baseUrl()+"|"+selected.model()+"|TN_GENERAL_WRITING_V1|WRITING_PROMPT_V1|WRITING_REPORT_V1|EN_WORDCOUNT_V1|LF_LINES_V1|4000|24000|45|0.2"+version);}
 public void writable(){if(!writes)throw new WritingFailure(503,"WRITING_WRITES_UNAVAILABLE");}
 public void assessable(){writable();if(!available())throw new WritingFailure(503,"WRITING_GRADING_UNAVAILABLE");}
}
