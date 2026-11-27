package com.example.tnenglish.speakingservice.assessment;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import com.example.tnenglish.speakingservice.session.TurnEntity;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** Bounded, explicitly attributed context. Never silently drops evidence and then claims full evaluation. */
public final class EvaluationContext {
    private EvaluationContext() {}

    public static Map<String, String> evidence(List<TurnEntity> turns) {
        Map<String, String> evidence = new LinkedHashMap<>();
        for (TurnEntity turn : turns) {
            if ("USER".equals(turn.getRole()) && !turn.isTruncated() && !turn.isInterrupted()
                    && turn.getRawText() != null && !turn.getRawText().isBlank()) {
                evidence.put(turn.getId().toString(), turn.getRawText());
            }
        }
        return evidence;
    }

    public static String payload(ObjectMapper mapper, JsonNode objectives, List<TurnEntity> turns) {
        if (turns.size() > 120) throw new AppException(SpeakingErrorCode.PAYLOAD_TOO_LARGE);
        var root = mapper.createObjectNode();
        root.set("objectiveDefinitions", objectives);
        var rows = root.putArray("committedTurns");
        for (TurnEntity turn : turns) {
            String text = turn.getRawText() == null ? "" : turn.getRawText();
            if (text.length() > 2000) throw new AppException(SpeakingErrorCode.PAYLOAD_TOO_LARGE);
            rows.addObject().put("turnId", turn.getId().toString()).put("role", turn.getRole())
                    .put("inputMode", turn.getInputMode()).put("text", text)
                    .put("interrupted", turn.isInterrupted()).put("truncated", turn.isTruncated());
        }
        root.set("learnerEvidence", mapper.valueToTree(evidence(turns)));
        String json = root.toString();
        if (json.length() > 100_000) throw new AppException(SpeakingErrorCode.PAYLOAD_TOO_LARGE);
        return json;
    }

    /** Compact evaluation context omitting redundant false flags and supporting distinct evidence subsets. */
    public static String compactPayload(ObjectMapper mapper, JsonNode objectives, List<TurnEntity> turns, Map<String, String> evidence) {
        if (turns.size() > 120) throw new AppException(SpeakingErrorCode.PAYLOAD_TOO_LARGE);
        var root = mapper.createObjectNode();
        root.set("objectiveDefinitions", objectives);
        var rows = root.putArray("committedTurns");
        for (TurnEntity turn : turns) {
            String text = turn.getRawText() == null ? "" : turn.getRawText();
            if (text.length() > 2000) throw new AppException(SpeakingErrorCode.PAYLOAD_TOO_LARGE);
            var row = rows.addObject()
                    .put("turnId", turn.getId().toString())
                    .put("role", turn.getRole())
                    .put("text", text);
            if ("SYSTEM".equals(turn.getInputMode()) || "TEXT".equals(turn.getInputMode())) {
                row.put("inputMode", turn.getInputMode());
            }
            if (turn.isInterrupted()) row.put("interrupted", true);
            if (turn.isTruncated()) row.put("truncated", true);
        }
        root.set("learnerEvidence", mapper.valueToTree(evidence));
        String json = root.toString();
        if (json.length() > 100_000) throw new AppException(SpeakingErrorCode.PAYLOAD_TOO_LARGE);
        return json;
    }
}
