package com.example.tnenglish.speakingservice.assessment;

import com.example.tnenglish.common.exception.AppException;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;
import org.junit.jupiter.api.Test;

import java.util.Map;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class PracticeEvaluationTest {
    private final ObjectMapper mapper = new ObjectMapper();
    private final String turnId = UUID.randomUUID().toString();
    private final Map<String, String> evidence = Map.of(turnId, "I want coffee with milks.");

    private ObjectNode definitions() {
        var root = mapper.createObjectNode();
        root.putArray("items").addObject().put("id", "order").put("title", "Order a drink").put("required", true);
        return root;
    }

    private ObjectNode evaluation() {
        var root = mapper.createObjectNode().put("reply", "Which size?").put("feedback", "A clear request.").put("suggestEnd", true);
        root.putArray("objectives").addObject().put("id", "order").put("status", "ACHIEVED").put("reason", "Requested coffee")
                .putArray("evidence").addObject().put("turnId", turnId).put("quote", "I want coffee");
        root.putArray("corrections").addObject().put("turnId", turnId).put("type", "GRAMMAR")
                .put("original", "with milks").put("correction", "with milk").put("explanation", "Milk is uncountable here.");
        return root;
    }

    private com.fasterxml.jackson.databind.JsonNode validate(ObjectNode root) {
        return PracticeEvaluation.validate(mapper, root.toString(), definitions().path("items"), evidence, true);
    }

    @Test
    void acceptsExactEvidenceAndWhitelistsUnknownFields() {
        var root = evaluation();
        root.put("privateProviderField", "do not return");
        var result = validate(root);
        assertThat(result.path("suggestEnd").asBoolean()).isTrue();
        assertThat(result.path("corrections").get(0).path("original").asText()).isEqualTo("with milks");
        assertThat(result.has("privateProviderField")).isFalse();
    }

    @Test
    void rejectsFabricatedQuoteOrTurnIdentity() {
        var root = evaluation();
        ((ObjectNode) root.path("objectives").get(0).path("evidence").get(0)).put("quote", "I want tea");
        assertThatThrownBy(() -> validate(root)).isInstanceOf(AppException.class);
        var unknown = evaluation();
        ((ObjectNode) unknown.path("objectives").get(0).path("evidence").get(0)).put("turnId", UUID.randomUUID().toString());
        assertThatThrownBy(() -> validate(unknown)).isInstanceOf(AppException.class);
    }

    @Test
    void rejectsInventedCorrectionAndUnsupportedPronunciationScore() {
        var correction = evaluation();
        ((ObjectNode) correction.path("corrections").get(0)).put("original", "I has tea");
        assertThatThrownBy(() -> validate(correction)).isInstanceOf(AppException.class);
        var score = evaluation().put("pronunciationScore", 99);
        assertThatThrownBy(() -> validate(score)).isInstanceOf(AppException.class);
    }

    @Test
    void blocksSuggestionWhenRequiredObjectiveIsNotAchieved() {
        var root = evaluation();
        ((ObjectNode) root.path("objectives").get(0)).put("status", "NOT_YET");
        assertThat(validate(root).path("suggestEnd").asBoolean()).isFalse();
    }

    @Test
    void rejectsUnknownObjectivesAndMissingAchievementEvidence() {
        var unknown = evaluation();
        ((ObjectNode) unknown.path("objectives").get(0)).put("id", "invented");
        assertThatThrownBy(() -> validate(unknown)).isInstanceOf(AppException.class);
        var noEvidence = evaluation();
        ((ObjectNode) noEvidence.path("objectives").get(0)).putArray("evidence");
        assertThatThrownBy(() -> validate(noEvidence)).isInstanceOf(AppException.class);
    }
}
