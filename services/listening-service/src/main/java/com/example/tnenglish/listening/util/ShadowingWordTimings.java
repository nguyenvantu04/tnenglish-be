package com.example.tnenglish.listening.util;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/** Preserve the existing cue-to-word LCS expansion when the content owner moves to Shadowing. */
public final class ShadowingWordTimings {
    private ShadowingWordTimings() {}
    public record Timing(int index, String word, double start, double end) {}
    private record Expanded(String word, double start, double end) {}
    public static List<String> words(String text) {
        if (text == null || text.isBlank()) return List.of();
        String normalized = text.toLowerCase(Locale.ROOT).replaceAll("[,.?!;:\"()\\[\\]/\\\\—–-]", " ")
                .replaceAll("[»>]+", " ").replaceAll("['’‘]", "").replaceAll("\\s+", " ").trim();
        return normalized.isEmpty() ? List.of() : List.of(normalized.split(" "));
    }
    public static List<Timing> expand(String transcript, String json, ObjectMapper mapper) {
        List<String> targets = words(transcript);
        if (targets.isEmpty() || json == null || json.isBlank()) return List.of();
        try {
            JsonNode cues = mapper.readTree(json);
            if (!cues.isArray() || cues.size() > 4000) return List.of();
            int usable = 0;
            for (JsonNode cue : cues) if (!cue.path("text").asText("").isBlank()) usable++;
            if (usable == 0 || usable < targets.size() * .5) return List.of();
            var expanded = new ArrayList<Expanded>();
            for (JsonNode cue : cues) {
                if (!cue.path("start").isNumber() || !cue.path("end").isNumber()) continue;
                var tokens = words(cue.path("text").asText(""));
                double start = cue.path("start").asDouble(), end = cue.path("end").asDouble();
                if (!Double.isFinite(start) || !Double.isFinite(end) || start < 0 || end < start) continue;
                for (int k = 0; k < tokens.size(); k++) expanded.add(new Expanded(tokens.get(k),
                        start + (end-start)*k/tokens.size(), start + (end-start)*(k+1)/tokens.size()));
            }
            int n = targets.size(), m = expanded.size();
            if ((long)n*m > 2_000_000) return List.of();
            int[][] dp = new int[n+1][m+1];
            for (int i=n-1;i>=0;i--) for (int j=m-1;j>=0;j--)
                dp[i][j] = targets.get(i).equals(expanded.get(j).word()) ? dp[i+1][j+1]+1 : Math.max(dp[i+1][j],dp[i][j+1]);
            var result = new ArrayList<Timing>();
            int i=0,j=0;
            while(i<n && j<m) {
                Expanded value=expanded.get(j);
                if (targets.get(i).equals(value.word())) {
                    result.add(new Timing(i,targets.get(i),Math.round(value.start()*1000d)/1000d,Math.round(value.end()*1000d)/1000d)); i++; j++;
                } else if (dp[i+1][j]>=dp[i][j+1]) i++; else j++;
            }
            return result;
        } catch (com.fasterxml.jackson.core.JsonProcessingException ex) { return List.of(); }
    }
}
