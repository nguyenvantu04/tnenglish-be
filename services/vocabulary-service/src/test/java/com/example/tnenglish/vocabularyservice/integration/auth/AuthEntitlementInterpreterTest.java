package com.example.tnenglish.vocabularyservice.integration.auth;

import com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZoneOffset;

import static org.assertj.core.api.Assertions.assertThat;

class AuthEntitlementInterpreterTest {
    private final AuthSummaryInterpreter interpreter = new AuthSummaryInterpreter();
    private final ObjectMapper mapper = new ObjectMapper();

    @Test
    void networkAndServerFailuresAreUnavailableNotFree() throws Exception {
        assertThat(interpreter.interpret(0, null, true)).isEqualTo(EntitlementLookup.UNAVAILABLE);
        assertThat(interpreter.interpret(503, mapper.readTree("{}"), false)).isEqualTo(EntitlementLookup.UNAVAILABLE);
        assertThat(interpreter.interpret(200, mapper.readTree("{\"data\":null}"), false))
                .isEqualTo(EntitlementLookup.UNAVAILABLE);
    }

    @Test
    void accountResultsStayDistinctFromOutage() throws Exception {
        assertThat(interpreter.interpret(404, mapper.readTree("{\"message\":\"missing\"}"), false))
                .isEqualTo(EntitlementLookup.ABSENT);
        assertThat(interpreter.interpret(200, mapper.readTree("{\"data\":{\"premiumActive\":true}}"), false))
                .isEqualTo(EntitlementLookup.PREMIUM);
        assertThat(interpreter.interpret(200, mapper.readTree("{\"data\":{\"premiumActive\":false}}"), false))
                .isEqualTo(EntitlementLookup.NOT_PREMIUM);
        assertThat(interpreter.interpret(200, mapper.readTree(
                "{\"data\":{\"premiumActive\":true,\"deactivated\":true}}"), false))
                .isEqualTo(EntitlementLookup.DEACTIVATED);
    }

    @Test
    void cacheKeepsAccountResultButNotOutageAndExpires() {
        MutableClock clock = new MutableClock(Instant.parse("2026-11-01T00:00:00Z"));
        TtlEntitlementCache cache = new TtlEntitlementCache(clock, Duration.ofSeconds(30));
        cache.put("u1", EntitlementLookup.PREMIUM);
        cache.put("u1", EntitlementLookup.UNAVAILABLE);
        assertThat(cache.get("u1")).contains(EntitlementLookup.PREMIUM);
        clock.instant = clock.instant.plusSeconds(31);
        assertThat(cache.get("u1")).isEmpty();
    }

    private static final class MutableClock extends Clock {
        private Instant instant;

        private MutableClock(Instant instant) {
            this.instant = instant;
        }

        @Override
        public ZoneId getZone() {
            return ZoneOffset.UTC;
        }

        @Override
        public Clock withZone(ZoneId zone) {
            return this;
        }

        @Override
        public Instant instant() {
            return instant;
        }
    }
}
