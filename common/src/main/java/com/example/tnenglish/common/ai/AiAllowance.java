package com.example.tnenglish.common.ai;

import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;

/** Resolve product allowances only. Never grants content access or bypasses provider safety caps. */
public final class AiAllowance implements AutoCloseable {
    public record Request(String feature, String userId, int baseline) {}
    public record Decision(int limit, boolean blocked) {}
    private final AiConnectionRegistry registry;
    private final java.util.Map<String,java.util.function.IntSupplier> baselines=new java.util.concurrent.ConcurrentHashMap<>();
    private final java.util.concurrent.ScheduledExecutorService executor=java.util.concurrent.Executors.newSingleThreadScheduledExecutor(r->{var thread=new Thread(r,"ai-allowance-baselines");thread.setDaemon(true);return thread;});
    public AiAllowance(AiConnectionRegistry registry) {
        this(registry, true);
    }
    /** Allow service-level maintenance/startup inspection without publishing baseline writes. */
    public AiAllowance(AiConnectionRegistry registry, boolean publishBaselines) {
        this.registry = registry;
        if (publishBaselines) executor.scheduleWithFixedDelay(()->{
            if(registry.ownerClient()==null) return;
            baselines.forEach((feature,value)->{try{registry.ownerClient().allowanceBaseline(feature,value.getAsInt());}catch(RuntimeException ignored){}});
        },5,30,java.util.concurrent.TimeUnit.SECONDS);
    }
    public void register(String feature,java.util.function.IntSupplier baseline){baselines.put(feature,baseline);}
    @Override public void close(){executor.shutdownNow();}
    public int limit(String feature, String userId, int baseline) {
        if (registry.ownerClient() == null) throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "AI_ALLOWANCE_UNAVAILABLE");
        Decision result = registry.ownerClient().allowance(new Request(feature, userId, baseline));
        return result.blocked() ? 0 : result.limit();
    }
}
