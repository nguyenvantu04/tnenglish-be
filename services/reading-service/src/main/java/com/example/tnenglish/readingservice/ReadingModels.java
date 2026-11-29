package com.example.tnenglish.readingservice;

import java.util.List;

/** Separate bounded public content from result-only keys; never serialize a persistence row. */
public final class ReadingModels {
    private ReadingModels() {}
    public enum QuestionType { SINGLE_CHOICE, TRUE_FALSE_NOT_GIVEN, GAP_FILL, MATCHING_HEADINGS, SHORT_ANSWER }
    public record Provenance(String sourceName, String author, String sourceUrl, String rightsUrl, String license,
                             String attribution, boolean rightsConfirmed, String levelBasis, String questionAuthor) {}
    public record Metadata(String title, String summaryVi, String summaryEn, String level, Long categoryId,
                           String format, Integer suggestedMinutes, Provenance provenance) {}
    public record Paragraph(String id, String text) {}
    public record Option(String id, String text) {}
    public record Slot(String id, String prompt, String paragraphId, Integer maxWords, String skill) {}
    public record Group(String id, QuestionType type, String instructionVi, String instructionEn, String prompt,
                        List<Option> options, List<Slot> slots, boolean allowReuse, List<String> wordBank) {}
    public record Content(List<Paragraph> paragraphs, List<Group> groups) {}
    public record Key(String slotId, String optionId, String value, List<String> acceptedAnswers,
                      String explanationVi, String explanationEn, List<String> evidenceParagraphIds, String noEvidenceReason) {}
    public record Draft(Metadata metadata, Content content, List<Key> key) {}
    public record SaveDraft(long expectedRevision, Draft document) {}
    public record Mutation(long expectedRevision, String reason) {}
    public record Start(String expectedPublishedVersionId) {}
    public record Restart(String expectedActiveId, long expectedRevision, String expectedPublishedVersionId) {}
    public record Answer(String slotId, QuestionType type, String optionId, String value, String text, boolean reviewFlag) {}
    public record Answers(long expectedRevision, List<Answer> answers) {}
    public record FieldError(String path, String code) {}
    public record Validation(boolean valid, int wordCount, int slotCount, List<FieldError> fieldErrors) {}
    public record Result(String slotId, QuestionType type, String skill, Answer submittedAnswer, boolean correct,
                         String reason, int awardedPoints, Key solution) {}
    public record Preview(Draft document, List<Answer> answers) {}
    public record Page<T>(List<T> items, int page, int size, long totalElements, int totalPages, boolean hasNext, boolean hasPrevious) {}
}
