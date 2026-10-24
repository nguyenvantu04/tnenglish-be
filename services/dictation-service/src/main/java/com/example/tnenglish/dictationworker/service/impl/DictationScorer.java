package com.example.tnenglish.dictationworker.service.impl;

import com.example.tnenglish.dictationworker.dto.response.DictationSubmitResponse;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * Chấm điểm bài chép chính tả theo mức độ khớp TỪ (word-level).
 *
 * <h2>Vì sao không dùng "recall thuần"</h2>
 * Phiên bản cũ tính {@code accuracy = LCS / soTuDung}, tức là CHỈ đo recall:
 * từ thừa của người học hoàn toàn miễn phí. Gõ đúng cả câu rồi thêm 20 từ rác
 * vẫn ra 100% — tức là có thể "mua" điểm tuyệt đối bằng rác, và từ đó câu bị
 * mở khoá transcript vĩnh viễn mà học sinh chưa hề nghe đúng một từ nào.
 *
 * <h2>Metric mới: word-level F1</h2>
 * <pre>
 *   P = LCS / |từ người học gõ|      (precision — phạt từ thừa)
 *   R = LCS / |từ đáp án đúng|       (recall    — phạt từ thiếu/sai)
 *   F1 = 2PR / (P + R)
 * </pre>
 * F1 tương đương WER = (S+D+I)/N về mặt "phạt từ thừa" (insertion) nhưng có
 * ưu điểm là luôn nằm trong [0, 100] nên không cần đổi thang hiển thị, và
 * {@code F1 = 100} đúng lúc người học gõ khớp tuyệt đối cả hai chiều.
 *
 * <h2>Diff sinh ra từ CÙNG một phép căn chỉnh</h2>
 * Danh sách khác biệt được dựng từ chính đường backtrack của LCS (tối ưu),
 * nên số chip CORRECT luôn khớp đúng với LCS dùng để tính điểm. Trước đây
 * thuật toán diff tham lam có thể cho ra số CORRECT khác LCS, khiến hiển thị
 * "Khớp N%" mâu thuẫn với danh sách từ đúng/sai.
 */
@Component
public class DictationScorer {

    public static final String TYPE_CORRECT = "CORRECT";
    public static final String TYPE_MISSING = "MISSING";
    public static final String TYPE_EXTRA = "EXTRA";
    public static final String TYPE_SUBSTITUTED = "SUBSTITUTED";

    /**
     * Chuẩn hoá một chuỗi thành danh sách từ để so khớp.
     * <p>Quy tắc: bỏ dấu câu, bỏ dấu nháy đơn/ kép, gộp mọi khoảng trắng thành
     * một dấu cách rồi tách theo dấu cách. Hàm này là NGUỒN SỰ THẬT duy nhất
     * về "một câu có bao nhiêu từ" — FE phải dùng đúng quy tắc này (normalize
     * cả câu rồi mới tách) nếu không số từ hiển thị sẽ lệch với số từ BE tính.
     */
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
     * Số từ của một câu theo đúng quy tắc chấm điểm ({@link #normalizeWords}).
     * Dùng để FE hiển thị "x/N từ" mà không cần lộ transcript.
     */
    public static int countWords(String text) {
        return normalizeWords(text).size();
    }

    /**
     * Độ dài (số ký tự) của từng từ theo đúng quy tắc chấm điểm.
     * <p>Dùng để giao diện vẽ hàng chấm tiến độ theo từng từ NGAY khi transcript
     * còn bị ẩn: mỗi chấm tương ứng một ký tự của từ đích. Chỉ lộ độ dài từ,
     * không lộ nội dung đáp án.
     */
    public static List<Integer> wordLengths(String text) {
        return normalizeWords(text).stream()
                .map(String::length)
                .toList();
    }

    public DictationSubmitResponse score(String userAnswer, String correctTranscript) {
        List<String> userWords = normalizeWords(userAnswer);
        List<String> correctWords = normalizeWords(correctTranscript);

        List<int[]> matches = alignMatches(userWords, correctWords);

        int lcsLen = matches.size();
        int userTotal = userWords.size();
        int correctTotal = correctWords.size();

        double accuracy = computeF1(lcsLen, userTotal, correctTotal);

        List<DictationSubmitResponse.WordDifference> diffs =
                buildDifferences(userWords, correctWords, matches);

        int correct = 0;
        int missing = 0;
        int extra = 0;
        int substituted = 0;
        for (DictationSubmitResponse.WordDifference diff : diffs) {
            switch (diff.type()) {
                case TYPE_CORRECT -> correct++;
                case TYPE_MISSING -> missing++;
                case TYPE_EXTRA -> extra++;
                case TYPE_SUBSTITUTED -> substituted++;
                default -> { /* loại lạ không xảy ra, bỏ qua */ }
            }
        }

        return new DictationSubmitResponse(
                Math.round(accuracy * 10) / 10.0,
                correctTranscript,
                diffs,
                new DictationSubmitResponse.ScoreBreakdown(correct, missing, extra, substituted),
                // Mốc thời gian từng từ do tầng service bổ sung sau (cần câu + DB).
                List.of()
        );
    }

    /**
     * F1 ở thang 0-100.
     * <ul>
     *   <li>Đáp án rỗng → 100 (không có gì để chép, giữ hành vi cũ).</li>
     *   <li>Người học gõ rỗng → 0.</li>
     *   <li>Còn lại: F1 = 2PR/(P+R) với P = lcs/userTotal, R = lcs/correctTotal.</li>
     * </ul>
     */
    private double computeF1(int lcsLen, int userTotal, int correctTotal) {
        if (correctTotal == 0) {
            return 100.0;
        }
        if (userTotal == 0) {
            return 0.0;
        }
        if (lcsLen == 0) {
            return 0.0;
        }
        double precision = (double) lcsLen / userTotal;
        double recall = (double) lcsLen / correctTotal;
        double f1 = (2 * precision * recall) / (precision + recall);
        return f1 * 100.0;
    }

    /**
     * Căn chỉnh tối ưu bằng LCS (Longest Common Subsequence) ở mức TỪ.
     * Trả về danh sách cặp chỉ số (userIndex, correctIndex) của các từ khớp,
     * theo thứ tự tăng dần. Dùng chung cho cả điểm số lẫn danh sách diff.
     */
    private List<int[]> alignMatches(List<String> userWords, List<String> correctWords) {        int n = userWords.size();
        int m = correctWords.size();
        List<int[]> matches = new ArrayList<>();
        if (n == 0 || m == 0) {
            return matches;
        }

        // dp[i][j] = độ dài LCS của userWords[i..] và correctWords[j..]
        int[][] dp = new int[n + 1][m + 1];
        for (int i = n - 1; i >= 0; i--) {
            for (int j = m - 1; j >= 0; j--) {
                dp[i][j] = userWords.get(i).equals(correctWords.get(j))
                        ? dp[i + 1][j + 1] + 1
                        : Math.max(dp[i + 1][j], dp[i][j + 1]);
            }
        }

        int i = 0;
        int j = 0;
        while (i < n && j < m) {
            if (userWords.get(i).equals(correctWords.get(j))) {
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

    /**
     * Căn chỉnh hai danh sách từ bằng LCS và trả về ánh xạ chỉ số.
     *
     * @param a danh sách tham chiếu.
     * @param b danh sách cần căn chỉnh vào.
     * @return Map {@code index của a -> index tương ứng trong b} cho các từ khớp.
     */
    public static Map<Integer, Integer> alignTokenIndexes(List<String> a, List<String> b) {
        Map<Integer, Integer> result = new HashMap<>();
        if (a == null || b == null || a.isEmpty() || b.isEmpty()) {
            return result;
        }

        int n = a.size();
        int m = b.size();
        int[][] dp = new int[n + 1][m + 1];
        for (int i = n - 1; i >= 0; i--) {
            for (int j = m - 1; j >= 0; j--) {
                dp[i][j] = a.get(i).equals(b.get(j))
                        ? dp[i + 1][j + 1] + 1
                        : Math.max(dp[i + 1][j], dp[i][j + 1]);
            }
        }

        int i = 0;
        int j = 0;
        while (i < n && j < m) {
            if (a.get(i).equals(b.get(j))) {
                result.put(i, j);
                i++;
                j++;
            } else if (dp[i + 1][j] >= dp[i][j + 1]) {
                i++;
            } else {
                j++;
            }
        }
        return result;
    }

    /**
     * Dựng danh sách khác biệt từ đường căn chỉnh LCS.
     * <p>Khoảng trống giữa hai cặp khớp: ghép từ thừa của người học với từ
     * đáp án bị bỏ sót thành SUBSTITUTED (sai từ này), phần dư thành EXTRA
     * (gõ thừa) hoặc MISSING (thiếu từ).
     */
    private List<DictationSubmitResponse.WordDifference> buildDifferences(
            List<String> userWords,
            List<String> correctWords,
            List<int[]> matches
    ) {
        List<DictationSubmitResponse.WordDifference> result = new ArrayList<>();

        int userCursor = 0;
        int correctCursor = 0;

        for (int[] match : matches) {
            int gapUser = match[0] - userCursor;
            int gapCorrect = match[1] - correctCursor;
            int substituted = Math.min(gapUser, gapCorrect);

            for (int k = 0; k < gapUser; k++) {
                String word = userWords.get(userCursor + k);
                if (k < substituted) {
                    result.add(new DictationSubmitResponse.WordDifference(
                            TYPE_SUBSTITUTED, word, correctCursor + k));
                } else {
                    result.add(new DictationSubmitResponse.WordDifference(
                            TYPE_EXTRA, word, correctCursor));
                }
            }
            for (int k = 0; k < gapCorrect; k++) {
                if (k >= substituted) {
                    result.add(new DictationSubmitResponse.WordDifference(
                            TYPE_MISSING, correctWords.get(correctCursor + k), correctCursor + k));
                }
            }

            result.add(new DictationSubmitResponse.WordDifference(
                    TYPE_CORRECT, correctWords.get(match[1]), match[1]));

            userCursor = match[0] + 1;
            correctCursor = match[1] + 1;
        }

        // Phần đuôi còn lại sau cặp khớp cuối cùng.
        for (int k = userCursor; k < userWords.size(); k++) {
            result.add(new DictationSubmitResponse.WordDifference(
                    TYPE_EXTRA, userWords.get(k), correctCursor));
        }
        for (int k = correctCursor; k < correctWords.size(); k++) {
            result.add(new DictationSubmitResponse.WordDifference(
                    TYPE_MISSING, correctWords.get(k), k));
        }

        return result;
    }
}
