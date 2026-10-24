package com.example.tnenglish.shadowingservice.service;

import com.example.tnenglish.shadowingservice.dto.ShadowingWordDetails;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.List;

/**
 * Chấm so khớp TỪ bằng LCS + F1 — bản sao độc lập của {@code DictationScorer}
 * (api module không share được với microservice này). Giữ NGUYÊN thuật toán
 * (cùng normalizeWords, cùng F1, cùng diff) để điểm shadowing-path whisper
 * nhất quán với điểm dictation trên cùng một câu.
 */
@Component
public class LcsWordScorer {

    public static final String TYPE_CORRECT = "CORRECT";
    public static final String TYPE_MISSING = "MISSING";
    public static final String TYPE_EXTRA = "EXTRA";
    public static final String TYPE_SUBSTITUTED = "SUBSTITUTED";

    /** Chuẩn hoá giống hệt DictationScorer.normalizeWords — nguồn sự thật chia sẻ 2 service. */
    public static List<String> normalizeWords(String text) {
        if (text == null || text.isBlank()) {
            return List.of();
        }
        String normalized = text.toLowerCase()
                .replaceAll("[,.?!;:\"()\\[\\]/\\\\—–-]", " ")
                .replaceAll("[»>]+", " ")
                .replaceAll("['’‘]", "")
                .replaceAll("\\s+", " ")
                .trim();
        if (normalized.isEmpty()) {
            return List.of();
        }
        return List.of(normalized.split(" "));
    }

    /**
     * @param spokenText    transcript Whisper nghe được từ bản ghi người dùng.
     * @param referenceText transcript câu gốc (đề bài).
     */
    public ScoreResult score(String spokenText, String referenceText) {
        List<String> spoken = normalizeWords(spokenText);
        List<String> reference = normalizeWords(referenceText);

        List<int[]> matches = alignMatches(spoken, reference);
        int lcsLen = matches.size();

        double accuracy = computeF1(lcsLen, spoken.size(), reference.size());
        List<WordDiff> diffs = buildDifferences(spoken, reference, matches);

        return new ScoreResult(Math.round(accuracy * 10) / 10.0, diffs);
    }

    /** Map diff LCS sang cấu trúc word_details chung của shadowing (viết thường). */
    public List<ShadowingWordDetails.WordDetail> toWordDetails(List<WordDiff> diffs) {
        List<ShadowingWordDetails.WordDetail> result = new ArrayList<>();
        for (WordDiff diff : diffs) {
            String status = switch (diff.type()) {
                case TYPE_CORRECT -> ShadowingWordDetails.STATUS_CORRECT;
                case TYPE_SUBSTITUTED -> ShadowingWordDetails.STATUS_SUBSTITUTED;
                case TYPE_MISSING -> ShadowingWordDetails.STATUS_MISSING;
                case TYPE_EXTRA -> ShadowingWordDetails.STATUS_EXTRA;
                default -> ShadowingWordDetails.STATUS_SUBSTITUTED;
            };
            result.add(new ShadowingWordDetails.WordDetail(diff.word(), status, null, null));
        }
        return result;
    }

    public record WordDiff(String type, String word, int position) {
    }

    public record ScoreResult(double accuracy, List<WordDiff> diffs) {
    }

    /** F1 thang 0-100 — giống DictationScorer.computeF1. */
    private double computeF1(int lcsLen, int spokenTotal, int referenceTotal) {
        if (referenceTotal == 0) {
            return 100.0;
        }
        if (spokenTotal == 0 || lcsLen == 0) {
            return 0.0;
        }
        double precision = (double) lcsLen / spokenTotal;
        double recall = (double) lcsLen / referenceTotal;
        return (2 * precision * recall) / (precision + recall) * 100.0;
    }

    private List<int[]> alignMatches(List<String> spoken, List<String> reference) {
        int n = spoken.size();
        int m = reference.size();
        List<int[]> matches = new ArrayList<>();
        if (n == 0 || m == 0) {
            return matches;
        }
        int[][] dp = new int[n + 1][m + 1];
        for (int i = n - 1; i >= 0; i--) {
            for (int j = m - 1; j >= 0; j--) {
                dp[i][j] = spoken.get(i).equals(reference.get(j))
                        ? dp[i + 1][j + 1] + 1
                        : Math.max(dp[i + 1][j], dp[i][j + 1]);
            }
        }
        int i = 0;
        int j = 0;
        while (i < n && j < m) {
            if (spoken.get(i).equals(reference.get(j))) {
                matches.add(new int[]{i, j});
                i++;
                j++;
            } else if (dp[i + 1][j] >= dp[i][j + 1]) {
                i++;
            } else {
                j++;
            }
        }
        return matches;
    }

    /** Diff từ đường backtrack LCS — giống DictationScorer.buildDifferences. */
    private List<WordDiff> buildDifferences(List<String> spoken, List<String> reference, List<int[]> matches) {
        List<WordDiff> result = new ArrayList<>();
        int spokenCursor = 0;
        int referenceCursor = 0;

        for (int[] match : matches) {
            int gapSpoken = match[0] - spokenCursor;
            int gapReference = match[1] - referenceCursor;
            int substituted = Math.min(gapSpoken, gapReference);

            for (int k = 0; k < gapSpoken; k++) {
                String word = spoken.get(spokenCursor + k);
                if (k < substituted) {
                    result.add(new WordDiff(TYPE_SUBSTITUTED, word, referenceCursor + k));
                } else {
                    result.add(new WordDiff(TYPE_EXTRA, word, referenceCursor));
                }
            }
            for (int k = 0; k < gapReference; k++) {
                if (k >= substituted) {
                    result.add(new WordDiff(TYPE_MISSING, reference.get(referenceCursor + k), referenceCursor + k));
                }
            }
            result.add(new WordDiff(TYPE_CORRECT, reference.get(match[1]), match[1]));

            spokenCursor = match[0] + 1;
            referenceCursor = match[1] + 1;
        }

        for (int k = spokenCursor; k < spoken.size(); k++) {
            result.add(new WordDiff(TYPE_EXTRA, spoken.get(k), referenceCursor));
        }
        for (int k = referenceCursor; k < reference.size(); k++) {
            result.add(new WordDiff(TYPE_MISSING, reference.get(k), k));
        }
        return result;
    }
}
