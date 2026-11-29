package com.example.tnenglish.speakingservice.session;

import com.example.tnenglish.common.ai.AiConnectionRegistry;
import com.example.tnenglish.speakingservice.operations.RuntimeSettingsService;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.aspectj.lang.ProceedingJoinPoint;
import org.aspectj.lang.annotation.Around;
import org.aspectj.lang.annotation.Aspect;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;
import java.util.Set;
import java.util.UUID;

/** Restore immutable shared connection IDs from the existing session before any provider getters run. */
@Aspect
@Component
@Order(org.springframework.core.Ordered.HIGHEST_PRECEDENCE + 30)
public class SpeakingAiSessionScope {
    private final SessionRepository sessions;
    private final RuntimeSettingsService settings;
    private final ObjectMapper mapper;
    private static final Set<String> SESSION_AI=Set.of("start","grant","resume","fallback","returnToRealtime",
            "transcribe","answer","turnAudio","conversation","hint","agentContext","nextQuestion");
    public SpeakingAiSessionScope(SessionRepository sessions,RuntimeSettingsService settings,ObjectMapper mapper) {
        this.sessions=sessions; this.settings=settings; this.mapper=mapper;
    }
    @Around("execution(public * com.example.tnenglish.speakingservice.session.SessionService.*(..))")
    public Object operation(ProceedingJoinPoint invocation) throws Throwable {
        try(var scope=AiConnectionRegistry.openScope()) {
            Object[] args=invocation.getArgs();
            if(SESSION_AI.contains(invocation.getSignature().getName())) {
                // Learner methods receive userId,sessionId; agent methods receive sessionId first.
                UUID id=null;
                if(args.length>1 && args[0] instanceof String && args[1] instanceof UUID) id=(UUID)args[1];
                else if(args.length>0 && args[0] instanceof UUID) id=(UUID)args[0];
                if(id!=null) {
                    var session=args[0] instanceof String user
                            ?sessions.findByIdAndUserIdAndDeletedAtIsNull(id,user):sessions.findById(id);
                    if(session.isPresent()) settings.pinConnections(mapper.readTree(session.get().getSnapshotJson()));
                }
            }
            return invocation.proceed();
        }
    }
}
