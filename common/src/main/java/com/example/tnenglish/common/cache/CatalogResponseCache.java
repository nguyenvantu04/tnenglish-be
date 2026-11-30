package com.example.tnenglish.common.cache;

import com.fasterxml.jackson.databind.JavaType;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.script.DefaultRedisScript;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Duration;
import java.util.HexFormat;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicLong;

/** Best-effort, typed JSON catalog cache. No L1: every hit observes the shared Redis generation.
 * SQL remains authoritative. Old generations expire naturally; never use KEYS/FLUSHDB.
 */
public final class CatalogResponseCache {
    private static final Logger log = LoggerFactory.getLogger(CatalogResponseCache.class);
    private static final int MAX_BYTES = 256 * 1024;
    private static final DefaultRedisScript<String> READ = new DefaultRedisScript<>("""
            local generation = redis.call('GET', KEYS[1])
            if not generation then
                generation = ARGV[3]
                redis.call('SET', KEYS[1], generation)
            end
            local value = redis.call('GET', ARGV[1] .. generation .. ':' .. ARGV[2]) or ''
            return generation .. '|' .. value
            """, String.class);
    private static final DefaultRedisScript<Long> WRITE = new DefaultRedisScript<>("""
            local generation = redis.call('GET', KEYS[1]) or '0'
            if generation ~= ARGV[1] then return 0 end
            redis.call('SET', ARGV[2] .. generation .. ':' .. ARGV[3], ARGV[4], 'EX', ARGV[5])
            return 1
            """, Long.class);
    public record Lookup(String generation, String digest, Object value, long startedAt) {}
    private final StringRedisTemplate redis;
    private final ObjectMapper json;
    private final String prefix;
    private final AtomicLong unavailableUntil = new AtomicLong(System.nanoTime());

    public CatalogResponseCache(StringRedisTemplate redis, ObjectMapper json, String service) {
        this.redis = redis;
        // Explicit DTO JavaType only; never activate polymorphic/default typing for Redis data.
        this.json = json.copy().deactivateDefaultTyping();
        this.prefix = "tnenglish:catalog:v1:{" + service + "}:";
    }

    public Lookup lookup(String operation, Object arguments, JavaType type) {
        if (System.nanoTime() < unavailableUntil.get()) return null;
        try {
            long startedAt = System.nanoTime();
            String digest = HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                    .digest(json.writeValueAsBytes(List.of(operation, arguments))));
            String packed = redis.execute(READ, List.of(prefix + "generation"), prefix, digest, UUID.randomUUID().toString());
            if (packed == null) return null;
            int separator = packed.indexOf('|');
            if (separator < 0) return null;
            String generation = packed.substring(0, separator);
            String value = packed.substring(separator + 1);
            return new Lookup(generation, digest, value.isEmpty() ? null : json.readValue(value, type), startedAt);
        } catch (Exception ex) {
            unavailable();
            return null;
        }
    }

    public void store(Lookup lookup, Object value, int seconds) {
        if (lookup == null || value == null || System.nanoTime() < unavailableUntil.get()) return;
        try {
            String encoded = json.writeValueAsString(value);
            if (encoded.getBytes(StandardCharsets.UTF_8).length > MAX_BYTES) return;
            long remaining = Math.clamp(seconds, 1, 300)
                    - Duration.ofNanos(System.nanoTime() - lookup.startedAt()).toSeconds() - 1;
            if (remaining < 1) return; // A slow SQL read must not extend the stale-data bound.
            redis.execute(WRITE, List.of(prefix + "generation"), lookup.generation(), prefix,
                    lookup.digest(), encoded, Long.toString(remaining));
        } catch (Exception ex) { unavailable(); }
    }

    public void invalidateAfterCommit() {
        if (TransactionSynchronizationManager.isActualTransactionActive()
                && TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override public void afterCommit() { invalidate(); }
            });
        } else {
            invalidate();
        }
    }

    private void invalidate() {
        // Always attempt invalidation, even during the read cooldown. Never fail an already committed write.
        try { redis.opsForValue().set(prefix + "generation", UUID.randomUUID().toString()); }
        catch (Exception ex) { unavailable(); }
    }

    private void unavailable() {
        long now = System.nanoTime();
        long previous = unavailableUntil.getAndSet(now + Duration.ofSeconds(10).toNanos());
        if (previous <= now) log.warn("Catalog cache unavailable; bypassing Redis for 10 seconds. SQL reads remain enabled.");
    }
}
