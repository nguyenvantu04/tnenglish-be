package com.example.tnenglish.service.impl;

import com.example.tnenglish.dto.response.DictationSubmitResponse;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

@Component
public class DictationScorer {


    public DictationSubmitResponse score(String userAnswer, String correctTranscript) {
        String normUser = normalize(userAnswer);
        String normCorrect = normalize(correctTranscript);

        List<String> userWords = normUser.isBlank() ? List.of() : Arrays.asList(normUser.split(" "));
        List<String> correctWords = normCorrect.isBlank() ? List.of() : Arrays.asList(normCorrect.split(" "));

        int lcsLen = longestCommonSubsequenceLength(userWords, correctWords);
        double accuracy = correctWords.isEmpty() ? 100.0 : (lcsLen * 100.0 / correctWords.size());

        List<DictationSubmitResponse.WordDifference> diffs = computeDifferences(userWords, correctWords);

        return new DictationSubmitResponse(
                Math.round(accuracy * 10) / 10.0,
                correctTranscript,
                diffs
        );
    }

    private String normalize(String s) {
        if (s == null) return "";
        return s.toLowerCase()
                .replaceAll("[,.?!;:\"()\\[\\]/\\\\—–-]", " ")
                .replaceAll("['’‘]", "")
                .replaceAll("\\s+", " ")
                .trim();
    }

    private int longestCommonSubsequenceLength(List<String> a, List<String> b) {
        int m = a.size();
        int n = b.size();
        int[][] dp = new int[m + 1][n + 1];

        for (int i = 1; i <= m; i++) {
            for (int j = 1; j <= n; j++) {
                if (a.get(i - 1).equals(b.get(j - 1))) {
                    dp[i][j] = dp[i - 1][j - 1] + 1;
                } else {
                    dp[i][j] = Math.max(dp[i - 1][j], dp[i][j - 1]);
                }
            }
        }
        return dp[m][n];
    }

    private List<DictationSubmitResponse.WordDifference> computeDifferences(
            List<String> userWords, List<String> correctWords) {

        List<DictationSubmitResponse.WordDifference> result = new ArrayList<>();

        int i = 0, j = 0;
        while (i < userWords.size() && j < correctWords.size()) {
            String uw = userWords.get(i);
            String cw = correctWords.get(j);

            if (uw.equals(cw)) {
                result.add(new DictationSubmitResponse.WordDifference("CORRECT", cw, j));
                i++;
                j++;
            } else {
                int futureIdx = userWords.subList(i, userWords.size()).indexOf(cw);
                int futureCwIdx = correctWords.subList(j, correctWords.size()).indexOf(uw);

                if (futureIdx >= 0 && (futureCwIdx < 0 || futureIdx <= futureCwIdx)) {
                    result.add(new DictationSubmitResponse.WordDifference("EXTRA", uw, j));
                    i++;
                } else if (futureCwIdx >= 0) {
                    result.add(new DictationSubmitResponse.WordDifference("MISSING", cw, j));
                    j++;
                } else {
                    result.add(new DictationSubmitResponse.WordDifference("SUBSTITUTED", uw, j));
                    i++;
                    j++;
                }
            }
        }

        while (j < correctWords.size()) {
            result.add(new DictationSubmitResponse.WordDifference("MISSING", correctWords.get(j), j));
            j++;
        }

        while (i < userWords.size()) {
            result.add(new DictationSubmitResponse.WordDifference("EXTRA", userWords.get(i), j));
            i++;
        }

        return result;
    }
}
