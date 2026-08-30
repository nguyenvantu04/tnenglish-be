package com.example.tnenglish.dto.response;

import java.util.List;

public record DictationSubmitResponse(
        Double accuracy,
        String correctTranscript,
        List<WordDifference> differences
) {
    public record WordDifference(
            String type, // "CORRECT", "MISSING", "EXTRA", "SUBSTITUTED"
            String word,
            Integer position
    ) {
    }
}
