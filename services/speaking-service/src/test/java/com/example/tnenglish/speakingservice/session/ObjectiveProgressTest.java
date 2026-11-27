package com.example.tnenglish.speakingservice.session;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ArrayNode;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;

class ObjectiveProgressTest {
    private final ObjectMapper mapper = new ObjectMapper();

    private ArrayNode definitions() {
        var items = mapper.createArrayNode();
        items.addObject().put("id", "order").put("title", "Order a drink").put("required", true);
        return items;
    }

    private TurnEntity learner(int order) {
        var turn = new TurnEntity();
        turn.setId(UUID.randomUUID()); turn.setRole("USER"); turn.setInputMode("VOICE");
        turn.setTurnOrder(order); turn.setRawText("A tea, please.");
        return turn;
    }

    private TurnEntity assessment(int order, TurnEntity learner, String status) {
        var turn = new TurnEntity();
        turn.setId(UUID.randomUUID()); turn.setRole("ASSISTANT"); turn.setTurnOrder(order);
        var root = mapper.createObjectNode().put("feedback", "Review the request.").put("suggestEnd", true);
        root.putArray("corrections");
        var result = root.putArray("objectives").addObject().put("id", "order").put("status", status).put("reason", "Context reviewed");
        var quotes = result.putArray("evidence");
        if ("ACHIEVED".equals(status)) quotes.addObject().put("turnId", learner.getId().toString()).put("quote", "A tea");
        turn.setFeedbackJson(root.toString());
        return turn;
    }

    private Map<String, Object> progress(TurnEntity... turns) {
        return ObjectiveProgress.view(mapper, definitions(), List.of(turns));
    }

    @Test
    void committedEvaluationAllowsSuggestionButNewLearnerTurnMakesItPending() {
        var user = learner(1);
        var evaluation = assessment(2, user, "ACHIEVED");
        assertThat(progress(user, evaluation)).containsEntry("allRequiredAchieved", true).containsEntry("suggestEnd", true);
        assertThat(progress(user, evaluation, learner(3))).containsEntry("evaluationPending", true)
                .containsEntry("allRequiredAchieved", false).containsEntry("suggestEnd", false);
    }

    @Test
    void laterCumulativeEvaluationReplacesEarlierAchievement() {
        var user = learner(1);
        assertThat(progress(user, assessment(2, user, "ACHIEVED"), assessment(3, user, "NOT_YET")))
                .containsEntry("achievedRequiredCount", 0).containsEntry("allRequiredAchieved", false);
    }

    @Test
    void corruptLatestEvaluationDoesNotResurrectEarlierCompletion() {
        var user = learner(1);
        var corrupt = assessment(3, user, "ACHIEVED");
        corrupt.setFeedbackJson("{broken");
        assertThat(progress(user, assessment(2, user, "ACHIEVED"), corrupt))
                .containsEntry("allRequiredAchieved", false).containsEntry("suggestEnd", false);
    }

    @Test
    void futureOrTruncatedEvidenceCannotCompleteObjective() {
        var user = learner(2);
        assertThat(progress(assessment(1, user, "ACHIEVED"), user)).containsEntry("allRequiredAchieved", false);
        user.setTruncated(true);
        assertThat(progress(user, assessment(3, user, "ACHIEVED"))).containsEntry("allRequiredAchieved", false);
    }
}
