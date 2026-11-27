package com.example.tnenglish.speakingservice.session;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** Derived from committed, server-validated evaluations; never merges achievements across sessions. */
public final class ObjectiveProgress {
    private ObjectiveProgress() {}

    public static Map<String, Object> view(ObjectMapper mapper, JsonNode definitions, List<TurnEntity> turns) {
        Map<String, String> evidence = new LinkedHashMap<>();
        Map<String, JsonNode> latest = new LinkedHashMap<>();
        boolean suggestEnd = false;
        int evaluatedOrder = 0;
        int learnerOrder = 0;
        for (TurnEntity turn : turns) {
            if ("USER".equals(turn.getRole()) && turn.getRawText() != null && !turn.getRawText().isBlank()) {
                learnerOrder = turn.getTurnOrder();
                if (!turn.isTruncated() && !turn.isInterrupted()) evidence.put(turn.getId().toString(), turn.getRawText());
            }
            if (!"ASSISTANT".equals(turn.getRole()) || turn.getFeedbackJson() == null) continue;
            try {
                JsonNode stored = mapper.readTree(turn.getFeedbackJson());
                if (stored == null || !stored.isObject()) throw new IllegalArgumentException("Invalid stored evaluation");
                var candidate = (com.fasterxml.jackson.databind.node.ObjectNode) stored;
                // Initial structured-feedback records predate corrections/suggestEnd; preserve their objective evidence.
                if (!candidate.has("corrections")) candidate.putArray("corrections");
                if (!candidate.has("suggestEnd")) candidate.put("suggestEnd", false);
                JsonNode evaluation = com.example.tnenglish.speakingservice.assessment.PracticeEvaluation.validate(
                        mapper, candidate.toString(), definitions, evidence, false, candidate.has("rubricScores"));
                latest.clear();
                for (JsonNode result : evaluation.path("objectives")) latest.put(result.path("id").asText(), result);
                suggestEnd = evaluation.path("suggestEnd").asBoolean(false);
                evaluatedOrder = turn.getTurnOrder();
            } catch (Exception ignored) {
                // A later corrupt evaluation invalidates earlier completion suggestions rather than resurrecting them.
                latest.clear(); suggestEnd = false; evaluatedOrder = 0;
            }
        }
        boolean pending = learnerOrder > evaluatedOrder;
        int required = 0;
        int achieved = 0;
        List<Map<String, Object>> results = new ArrayList<>();
        if (definitions.isArray()) for (JsonNode definition : definitions) {
            String id = definition.path("id").asText();
            JsonNode result = latest.get(id);
            boolean isRequired = definition.path("required").asBoolean();
            String status = result == null ? "UNCERTAIN" : result.path("status").asText("UNCERTAIN");
            if (isRequired) {
                required++;
                if ("ACHIEVED".equals(status)) achieved++;
            }
            Map<String, Object> item = new LinkedHashMap<>();
            item.put("id", id); item.put("title", definition.path("title").asText());
            item.put("required", isRequired); item.put("status", status);
            item.put("reason", result == null ? "" : result.path("reason").asText());
            item.put("evidence", result == null ? List.of() : result.path("evidence"));
            results.add(item);
        }
        boolean complete = required > 0 && achieved == required && !pending;
        return Map.of("items", results, "applicable", !results.isEmpty(), "evaluationPending", pending,
                "requiredCount", required, "achievedRequiredCount", achieved,
                "allRequiredAchieved", complete, "suggestEnd", suggestEnd && complete);
    }
}
