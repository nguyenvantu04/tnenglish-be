package com.example.tnenglish.vocabularyservice.reading.context;

import jakarta.validation.constraints.*;
import java.util.List;
import java.util.Map;

/** V2 riêng biệt: DTO công khai không chứa answer key trước thao tác reveal. */
public final class ContextReadingDtos {
    private ContextReadingDtos() {}

    public record CreateRequest(@NotNull @Positive Long wordSetId,
                                @NotNull @Min(4) @Max(6) Integer targetCount,
                                @NotBlank @Pattern(regexp = "A2|B1") String level) {}
    public record ActionRequest(@Min(0) long revision,
                                @NotBlank @Size(max = 64) String requestId,
                                @Size(max = 6) Map<@NotBlank @Size(max = 16) String,
                                        @NotNull @Size(max = 80) String> answers,
                                @Pattern(regexp = "BANK|HINTS") String assistance) {}
    public record JobView(String id, String status, String failureCode) {}
    public record GapView(String id, int index, String hint) {}
    public record ResultView(String gapId, String userAnswer, String status) {}
    public record ExplanationView(String gapId, String word, String meaning,
                                  String explanationVi, String explanationEn) {}
    public record ExerciseView(String id, long wordSetId, String title, String level,
                               String passage, int wordCount, List<GapView> gaps,
                               long revision, Map<String, String> answers,
                               List<String> wordBank, boolean assisted,
                               Integer firstScore, Boolean firstAssisted, Integer latestScore,
                               List<ResultView> results, boolean revealed,
                               String completePassage, List<ExplanationView> explanations,
                               String expiresAt) {}
}
