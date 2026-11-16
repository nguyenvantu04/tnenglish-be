package com.example.tnenglish.vocabularyservice.learning;

import com.example.tnenglish.vocabularyservice.learning.domain.LegacySm2Scheduler;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;

import static org.assertj.core.api.Assertions.assertThat;

/** Characterization: bảo toàn LEGACY_SM2, không diễn giải đây là lịch tối ưu mới. */
class LegacySchedulerCharacterizationTest {
    @Test
    void reviewDayUsesVietnamMidnightRegardlessOfClockZone() {
        Instant before = Instant.parse("2026-11-13T16:59:59Z");
        Instant midnight = Instant.parse("2026-11-13T17:00:00Z");
        assertThat(SessionEngine.endOfToday(Clock.fixed(before, ZoneOffset.UTC))).isEqualTo(midnight);
        assertThat(SessionEngine.endOfToday(Clock.fixed(midnight, ZoneOffset.ofHours(-5))))
                .isEqualTo(Instant.parse("2026-11-14T17:00:00Z"));
    }

    @Test
    void allFourPreviewRatingsUseTheSameLegacyCalculation() {
        var progress = new SessionEngine.ProgressState(1L, 2.5, 20, 2, "REVIEWING",
                Instant.parse("2026-11-13T00:00:00Z"), 4, 2, 0, true);
        Instant acceptedAt = Instant.parse("2026-11-13T16:59:59Z");
        var scheduler = new LegacySm2Scheduler();
        var previews = SessionEngine.previews(progress, acceptedAt);
        assertThat(previews).hasSize(4);
        for (var preview : previews) {
            var expected = scheduler.apply(progress.easeFactor(), progress.intervalDays(),
                    progress.repetitions(), SessionEngine.quality(preview.rating()), acceptedAt);
            assertThat(preview.intervalDays()).isEqualTo(expected.intervalDays());
            assertThat(preview.nextReviewAt()).isEqualTo(expected.nextReviewAt());
            assertThat(preview.status()).isEqualTo(expected.status());
        }
    }

    @Test
    void hardRemainsAFailureAndEaseNeverFallsBelowLegacyFloor() {
        var scheduler = new LegacySm2Scheduler();
        Instant now = Instant.parse("2026-11-13T03:00:00Z");
        var hard = scheduler.apply(1.3, 21, 3, SessionEngine.quality("HARD"), now);
        assertThat(hard.correct()).isFalse();
        assertThat(hard.intervalDays()).isEqualTo(1);
        assertThat(hard.repetitions()).isZero();
        assertThat(hard.easeFactor()).isEqualTo(1.3);
        assertThat(hard.nextReviewAt()).isEqualTo(now.plusSeconds(86_400));
        assertThat(hard.status()).isEqualTo("LEARNING");
    }
}
