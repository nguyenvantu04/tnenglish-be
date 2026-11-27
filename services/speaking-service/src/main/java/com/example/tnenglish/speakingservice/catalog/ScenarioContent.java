package com.example.tnenglish.speakingservice.catalog;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;

import java.util.HashSet;
import java.util.List;

/** Versioned content; transport configuration and provider secrets never belong here. */
public record ScenarioContent(String learnerBrief, int estimatedMinutes, List<Objective> objectives,
                              List<String> vocabulary, List<String> samplePhrases, List<String> constraints,
                              String assessmentNotes, List<TopicQuestion> questions) {
    public ScenarioContent(String learnerBrief, int estimatedMinutes, List<Objective> objectives,
                           List<String> vocabulary, List<String> samplePhrases, List<String> constraints,
                           String assessmentNotes) {
        this(learnerBrief, estimatedMinutes, objectives, vocabulary, samplePhrases, constraints, assessmentNotes, List.of());
    }

    public record Objective(String id, String title, String criteria, boolean required) {
        public Objective {
            if (id == null || !id.matches("[a-zA-Z0-9_-]{1,64}")) invalid();
            title = text(title, 160);
            criteria = text(criteria, 1000);
        }
    }

    public record TopicQuestion(String id, String prompt, List<String> followUps, int targetSeconds) {
        public TopicQuestion {
            if (id == null || !id.matches("[a-zA-Z0-9_-]{1,64}")) invalid();
            prompt = text(prompt, 300);
            followUps = lines(followUps, 4, 240);
            targetSeconds = targetSeconds <= 0 ? 60 : targetSeconds;
            if (targetSeconds < 20 || targetSeconds > 300) invalid();
        }
    }

    public ScenarioContent {
        learnerBrief = text(learnerBrief, 2000);
        if (estimatedMinutes < 1 || estimatedMinutes > 30) invalid();
        if (objectives != null && objectives.stream().anyMatch(java.util.Objects::isNull)) invalid();
        objectives = objectives == null ? List.of() : List.copyOf(objectives);
        if (objectives.size() > 10) invalid();
        var ids = new HashSet<String>();
        for (Objective objective : objectives) {
            if (objective == null || objective.id() == null || !objective.id().matches("[a-zA-Z0-9_-]{1,64}")
                    || !ids.add(objective.id())) invalid();
            text(objective.title(), 160);
            text(objective.criteria(), 1000);
        }
        if (questions != null && questions.stream().anyMatch(java.util.Objects::isNull)) invalid();
        questions = questions == null ? List.of() : List.copyOf(questions);
        if (questions.size() > 10) invalid();
        var questionIds = new HashSet<String>();
        for (TopicQuestion question : questions) {
            if (question == null || question.id() == null || !questionIds.add(question.id())) invalid();
        }
        vocabulary = lines(vocabulary, 30, 100);
        samplePhrases = lines(samplePhrases, 20, 300);
        constraints = lines(constraints, 10, 500);
        assessmentNotes = text(assessmentNotes, 2000);
    }

    public void requirePublishable() {
        requirePublishable("ROLEPLAY");
    }

    public void requirePublishable(String lessonMode) {
        if (learnerBrief.isBlank() || objectives.isEmpty()) invalid();
        for (Objective objective : objectives) {
            if (objective.title() == null || objective.title().isBlank()
                    || objective.criteria() == null || objective.criteria().isBlank()) invalid();
        }
        if ("TOPIC".equals(lessonMode)) {
            if (questions.isEmpty()) invalid();
            for (TopicQuestion question : questions) {
                if (question.prompt() == null || question.prompt().isBlank()) invalid();
            }
        }
    }

    public static ScenarioContent empty() {
        return new ScenarioContent("", 5, List.of(), List.of(), List.of(), List.of(), "", List.of());
    }

    public static ScenarioContent read(ObjectMapper mapper, String json) {
        if (json == null || json.isBlank() || "{}".equals(json)) return empty();
        try { return mapper.readValue(json, ScenarioContent.class); }
        catch (Exception ex) { throw new AppException(SpeakingErrorCode.REQUEST_INVALID); }
    }

    public static List<String> legacyGoals(ObjectMapper mapper, String json) {
        try { return mapper.readValue(json, new TypeReference<List<String>>() {}); }
        catch (Exception ex) { return List.of(); }
    }

    public static List<Long> topicIds(ObjectMapper mapper, String json) {
        try { return mapper.readValue(json, new TypeReference<List<Long>>() {}); }
        catch (Exception ex) { throw new AppException(SpeakingErrorCode.REQUEST_INVALID); }
    }

    public static String text(String value, int max) {
        String clean = value == null ? "" : value.strip();
        if (clean.length() > max) invalid();
        return clean;
    }

    private static List<String> lines(List<String> values, int maxItems, int maxLength) {
        if (values == null) return List.of();
        if (values.size() > maxItems || values.stream().anyMatch(java.util.Objects::isNull)) invalid();
        return values.stream().map(value -> text(value, maxLength)).filter(value -> !value.isBlank()).toList();
    }

    private static void invalid() { throw new AppException(SpeakingErrorCode.REQUEST_INVALID); }
}
