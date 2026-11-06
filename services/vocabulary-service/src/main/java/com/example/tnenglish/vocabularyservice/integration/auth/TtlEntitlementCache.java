package com.example.tnenglish.vocabularyservice.integration.auth;

import com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;

/** Cache 30s cho kết quả tài khoản. Không cache UNAVAILABLE. */
public final class TtlEntitlementCache {
    private final Clock clock;
    private final Duration ttl;
    private final ConcurrentHashMap<String, Entry> entries = new ConcurrentHashMap<>();

    public TtlEntitlementCache(Clock clock, Duration ttl) {
        this.clock = clock;
        this.ttl = ttl;
    }

    public Optional<EntitlementLookup> get(String userId) {
        Entry entry = entries.get(userId);
        if (entry == null || !entry.expiresAt.isAfter(clock.instant())) {
            entries.remove(userId, entry);
            return Optional.empty();
        }
        return Optional.of(entry.lookup);
    }

    public void put(String userId, EntitlementLookup lookup) {
        if (userId == null || lookup == EntitlementLookup.UNAVAILABLE || lookup == EntitlementLookup.NOT_CONSULTED) {
            return;
        }
        entries.put(userId, new Entry(lookup, clock.instant().plus(ttl)));
    }

    private record Entry(EntitlementLookup lookup, Instant expiresAt) {
    }
}
