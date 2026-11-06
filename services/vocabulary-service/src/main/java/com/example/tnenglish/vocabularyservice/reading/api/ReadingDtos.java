package com.example.tnenglish.vocabularyservice.reading.api;

import java.util.List;
import java.util.Map;

public final class ReadingDtos {

    public record CreateReadingJobRequest(
            Long wordSetId,
            Integer targetCount,
            String cefrLevel) {
    }

    public record BlankDto(
            String id,
            int index,
            long vocabularyId,
            String hint) {
    }

    public record ReadingExerciseResponse(
            String id,
            String title,
            String topic,
            String cefrLevel,
            String passage,
            List<BlankDto> blanks,
            List<String> wordBank,
            String status) {
    }

    public record GradeReadingRequest(
            Map<String, String> answers,
            List<String> revealedBlankIds) {
    }

    public record BlankResultDto(
            String blankId,
            boolean correct,
            boolean revealed,
            String expectedWord,
            String userAnswer) {
    }

    public record GradeReadingResponse(
            String exerciseId,
            int score,
            int total,
            int accuracy,
            List<BlankResultDto> results) {
    }
}
