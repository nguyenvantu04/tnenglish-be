package com.example.tnenglish.common.ai;

import org.springframework.jdbc.core.JdbcTemplate;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.*;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicLong;
import java.util.function.Supplier;

/** Bounded, best-effort metadata only. Telemetry failure must never change an AI response. */
public final class AiRuntimeMonitor implements AutoCloseable {
    private final JdbcTemplate jdbc;
    private final AiConnectionRegistry registry;
    private final List<String> tasks;
    private final boolean enabled;
    private final String instance = UUID.randomUUID().toString();
    private final Instant started = Instant.now();
    private final ArrayBlockingQueue<Event> queue = new ArrayBlockingQueue<>(1000);
    private final AtomicLong dropped = new AtomicLong();
    private final ScheduledExecutorService executor;
    private long lastHeartbeat;
    private long lastCleanup;
    private record Event(String task, String connectionId, String outcome, long latency, Instant at) {}

    public AiRuntimeMonitor(JdbcTemplate source, AiConnectionRegistry registry, String application, boolean enabled) {
        this.jdbc = new JdbcTemplate(Objects.requireNonNull(source.getDataSource()));
        this.jdbc.setQueryTimeout(2);
        this.registry = registry;
        this.enabled = enabled;
        this.tasks = AiCapabilities.TEXT_TASKS.stream().filter(task -> {
            String module = task.substring(0, task.indexOf('.'));
            return application.equals(module + "-service") || application.equals("tnenglish-" + module + "-service");
        }).toList();
        executor = Executors.newSingleThreadScheduledExecutor(r -> {
            Thread thread = new Thread(r, "ai-runtime-monitor");
            thread.setDaemon(true);
            return thread;
        });
        if (enabled && !tasks.isEmpty()) executor.scheduleWithFixedDelay(this::flush, 5, 5, TimeUnit.SECONDS);
    }

    /** Logical adapter calls only, not requests served from cache or Admin probes. */
    public <T> T call(String task, Supplier<T> operation, java.util.function.Function<RuntimeException,String> classify) {
        return call(task, registry.pinnedConnectionId(task), operation, classify);
    }
    /** Explicit attribution for existing module inheritance; never derive provider identity from secrets. */
    public <T> T call(String task, String connectionId, Supplier<T> operation,
                      java.util.function.Function<RuntimeException,String> classify) {
        if (!enabled || !tasks.contains(task)) return operation.get();
        long start = System.nanoTime();
        String outcome = "SUCCESS";
        try { return operation.get(); }
        catch (RuntimeException ex) {
            try { outcome = classify.apply(ex); }
            catch (RuntimeException ignored) { outcome = "PROVIDER_ERROR"; }
            throw ex;
        } finally {
            if (!queue.offer(new Event(task, connectionId, outcome,
                    Math.max(0, (System.nanoTime() - start) / 1_000_000), Instant.now()))) dropped.incrementAndGet();
        }
    }

    private void flush() {
        try {
            long now = System.currentTimeMillis();
            if(registry.ownerClient()!=null) {
                List<AiRegistryClient.Heartbeat> heartbeats=new ArrayList<>();
                if(now-lastHeartbeat>=30000) for(String task:tasks) {
                    String id=registry.pinnedConnectionId(task);
                    String source=!registry.enabled()?"MODULE":registry.pinnedKnown(task)?id==null?"MODULE":"SHARED":"UNRESOLVED";
                    heartbeats.add(new AiRegistryClient.Heartbeat(task,registry.enabled(),source,id));
                }
                List<Event> batch=new ArrayList<>(); queue.drainTo(batch,100);
                var calls=batch.stream().map(e->new AiRegistryClient.Call(e.task(),e.connectionId(),e.outcome(),e.latency(),e.at())).toList();
                if(!heartbeats.isEmpty() || !calls.isEmpty()) {
                    try {
                        registry.ownerClient().telemetry(new AiRegistryClient.Telemetry(instance,started,dropped.get(),heartbeats,calls));
                        if(!heartbeats.isEmpty()) lastHeartbeat=now;
                    } catch(RuntimeException ex) { dropped.addAndGet(batch.size()); }
                }
                return;
            }
            if (now - lastHeartbeat >= 30000) {
                for (String task : tasks) {
                    String source = !registry.enabled() ? "MODULE"
                            : registry.pinnedKnown(task) ? registry.pinnedConnectionId(task) == null ? "MODULE" : "SHARED" : "UNRESOLVED";
                    String id = registry.pinnedConnectionId(task);
                    // Một instance chỉ có một writer; UPDATE rồi INSERT không cần MERGE.
                    int changed = jdbc.update("UPDATE tnenglish.dbo.ai_runtime_heartbeats SET registry_enabled=?,source=?,connection_id=CONVERT(uniqueidentifier,?),last_seen_at=SYSUTCDATETIME(),dropped_events=? WHERE instance_id=CONVERT(uniqueidentifier,?) AND task=?",
                            registry.enabled(), source, id, dropped.get(), instance, task);
                    if (changed == 0) jdbc.update("INSERT tnenglish.dbo.ai_runtime_heartbeats(instance_id,task,registry_enabled,source,connection_id,started_at,last_seen_at,dropped_events) VALUES(CONVERT(uniqueidentifier,?),?,?,?,CONVERT(uniqueidentifier,?),?,SYSUTCDATETIME(),?)",
                            instance, task, registry.enabled(), source, id, LocalDateTime.ofInstant(started, ZoneOffset.UTC), dropped.get());
                }
                lastHeartbeat = now;
            }
            List<Event> batch = new ArrayList<>();
            queue.drainTo(batch, 100);
            for (Event event : batch) {
                try {
                    jdbc.update("INSERT tnenglish.dbo.ai_call_events(instance_id,task,connection_id,outcome,latency_ms,occurred_at) VALUES(CONVERT(uniqueidentifier,?),?,CONVERT(uniqueidentifier,?),?,?,?)",
                            instance, event.task(), event.connectionId(), event.outcome(), event.latency(), LocalDateTime.ofInstant(event.at(), ZoneOffset.UTC));
                } catch (RuntimeException ignored) { dropped.incrementAndGet(); }
            }
            if (now - lastCleanup >= 3600000) {
                // Giữ tối đa 7 ngày sự kiện, 2 ngày heartbeat; xóa theo lô để không khóa bảng dài.
                jdbc.update("DELETE TOP (1000) FROM tnenglish.dbo.ai_call_events WHERE occurred_at<DATEADD(day,-7,SYSUTCDATETIME())");
                jdbc.update("DELETE TOP (100) FROM tnenglish.dbo.ai_runtime_heartbeats WHERE last_seen_at<DATEADD(day,-2,SYSUTCDATETIME())");
                lastCleanup = now;
            }
        } catch (RuntimeException ignored) {
            // Không log exception: driver/payload lỗi có thể chứa thông tin nhạy cảm.
            // Khi storage lỗi, không tích tụ backlog vô hạn hoặc ảnh hưởng luồng người học.
            List<Event> lost = new ArrayList<>();
            queue.drainTo(lost);
            dropped.addAndGet(lost.size());
        }
    }
    @Override public void close() { executor.shutdownNow(); }
}
