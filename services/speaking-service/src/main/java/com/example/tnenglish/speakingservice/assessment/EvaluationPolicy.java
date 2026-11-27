package com.example.tnenglish.speakingservice.assessment;

import com.example.tnenglish.speakingservice.SpeakingProperties;
import com.example.tnenglish.speakingservice.integration.ProviderClients;
import com.example.tnenglish.speakingservice.session.SessionEntity;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ArrayNode;

/** New sessions pin the executable evaluation contract/model. Legacy snapshots stay explicitly legacy. */
public final class EvaluationPolicy {
    private EvaluationPolicy() {}

    public static String rubric(ObjectMapper mapper, SessionEntity session, SpeakingProperties properties) {
        return snapshot(mapper, session).path("rubricVersion").asText(properties.rubricVersion());
    }

    public static boolean numericRubric(ObjectMapper mapper, SessionEntity session) {
        return snapshot(mapper, session).path("evaluationPolicy").path("numericRubric").asBoolean(false);
    }

    public static String instructions(ObjectMapper mapper, SessionEntity session, boolean reply) {
        JsonNode policy = snapshot(mapper, session).path("evaluationPolicy");
        boolean numeric = policy.path("numericRubric").asBoolean(false);
        return policy.path(reply ? "answerInstructions" : "reportInstructions")
                .asText(PracticeEvaluation.instructions(reply, numeric));
    }

    public static String teacherReportInstructions(ObjectMapper mapper, SessionEntity session, boolean numericEnabled) {
        boolean numeric = numericEnabled || numericRubric(mapper, session);
        return PracticeEvaluation.teacherReportInstructions(numeric, session.getLevel());
    }

    public static String model(ObjectMapper mapper, SessionEntity session, SpeakingProperties properties) {
        JsonNode policy = snapshot(mapper, session).path("evaluationPolicy");
        // Empty pinned model is intentional: do not silently switch an existing session to a newly configured provider.
        return policy.isObject() ? policy.path("textModel").asText("") : properties.textModel();
    }

    /** Evaluation & AI Teacher reports always use the configured OpenAI-compatible text model (never Gemini Live). */
    public static String reportModel(ObjectMapper mapper, SessionEntity session, SpeakingProperties properties) {
        return properties.textConfigured() ? properties.textModel().strip() : "";
    }

    public static String reportModel(com.example.tnenglish.speakingservice.operations.RuntimeSettingsService settings) {
        return settings.textConfigured() ? settings.textModel() : "";
    }

    public static String liveObjectiveModel(ObjectMapper mapper, SessionEntity session) {
        return snapshot(mapper, session).path("evaluationPolicy").path("liveEvalModel").asText("");
    }

    public static String liveObjectiveModel(com.example.tnenglish.speakingservice.operations.RuntimeSettingsService settings) {
        return settings.textConfigured() ? settings.textModel() : "";
    }

    public static JsonNode objectives(ObjectMapper mapper, JsonNode snapshotNode) {
        if (snapshotNode == null) return mapper.createArrayNode();
        JsonNode contentObjectives = snapshotNode.path("content").path("objectives");
        if (contentObjectives.isArray() && !contentObjectives.isEmpty()) {
            return contentObjectives;
        }
        JsonNode legacyGoals = snapshotNode.path("goals");
        ArrayNode fallback = mapper.createArrayNode();
        if (legacyGoals.isArray()) {
            int idx = 0;
            for (JsonNode goal : legacyGoals) {
                String title = goal.isTextual() ? goal.asText().strip() : "";
                if (title.isEmpty()) continue;
                idx++;
                fallback.addObject()
                        .put("id", "goal-" + idx)
                        .put("title", title)
                        .put("criteria", title)
                        .put("required", true);
            }
        }
        return fallback;
    }

    private static JsonNode snapshot(ObjectMapper mapper, SessionEntity session) {
        try {
            JsonNode node = mapper.readTree(session.getSnapshotJson());
            return node == null ? mapper.createObjectNode() : node;
        } catch (Exception ignored) { return mapper.createObjectNode(); }
    }
}
