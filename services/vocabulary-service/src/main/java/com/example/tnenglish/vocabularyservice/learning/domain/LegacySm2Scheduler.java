package com.example.tnenglish.vocabularyservice.learning.domain;

import java.time.Instant;
import java.time.temporal.ChronoUnit;

/**
 * Đặc tả thuật toán đang chạy ở api {@code Sm2Calculator} + {@code resolveStatus}.
 * HARD=2 vẫn &lt; 3 nên bị tính như thất bại. Không phải TN_SRS_V2.
 */
public final class LegacySm2Scheduler {
    public static final double MIN_EASE_FACTOR = 1.3;
    public static final int MASTERED_INTERVAL_DAYS = 21;
    public static final String VERSION = "LEGACY_SM2";

    public ScheduleStep apply(double easeFactor, int intervalDays, int repetitions, int quality, Instant acceptedAt) {
        int newRepetitions;
        int newInterval;
        if (quality < 3) {
            newRepetitions = 0;
            newInterval = 1;
        } else {
            if (repetitions == 0) {
                newInterval = 1;
            } else if (repetitions == 1) {
                newInterval = 6;
            } else {
                newInterval = (int) Math.round(intervalDays * easeFactor);
            }
            newRepetitions = repetitions + 1;
        }
        double ease = easeFactor + (0.1 - (5 - quality) * (0.08 + (5 - quality) * 0.02));
        if (ease < MIN_EASE_FACTOR) {
            ease = MIN_EASE_FACTOR;
        }
        String status = resolveStatus(quality, newInterval, newRepetitions);
        return new ScheduleStep(
                ease,
                newInterval,
                newRepetitions,
                status,
                acceptedAt.plus(newInterval, ChronoUnit.DAYS),
                quality >= 3);
    }

    public static String resolveStatus(int quality, int intervalDays, int repetitions) {
        if (quality < 3) {
            return "LEARNING";
        }
        if (intervalDays >= MASTERED_INTERVAL_DAYS) {
            return "MASTERED";
        }
        if (repetitions >= 2) {
            return "REVIEWING";
        }
        return "LEARNING";
    }

    public record ScheduleStep(
            double easeFactor,
            int intervalDays,
            int repetitions,
            String status,
            Instant nextReviewAt,
            boolean correct) {
    }
}
