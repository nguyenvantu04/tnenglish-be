package com.example.tnenglish.util;

import org.springframework.stereotype.Component;


@Component
public class Sm2Calculator {

    public static final double MIN_EASE_FACTOR = 1.3;

    public Sm2Result compute(double easeFactor, int intervalDays, int repetitions, int quality) {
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

        double newEaseFactor = easeFactor + (0.1 - (5 - quality) * (0.08 + (5 - quality) * 0.02));
        if (newEaseFactor < MIN_EASE_FACTOR) {
            newEaseFactor = MIN_EASE_FACTOR;
        }

        return new Sm2Result(newEaseFactor, newInterval, newRepetitions);
    }

    public record Sm2Result(double easeFactor, int intervalDays, int repetitions) {
    }
}
