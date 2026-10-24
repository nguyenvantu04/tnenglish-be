package com.example.tnenglish.dictationworker.service.support;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * Siết cửa sổ thời gian của từng câu dictation về đúng biên LỜI NÓI.
 *
 * <p>Bản này TỰ CHỨA (không phụ thuộc module api / {@code DictationScorer}) để module
 * worker tách rời dùng được nguyên logic.
 *
 * <p><b>Vì sao cần:</b> mốc câu hiện lấy trực tiếp từ {@code segments[]} của Whisper.
 * Đo trên dữ liệu thật của dự án (7 lesson, 93 câu, ground truth = {@code words[]} của
 * Groq Whisper) cho thấy segment không bám sát từ:
 * <ul>
 *   <li>thừa âm đuôi: <b>93/93 câu (100%)</b>, trung vị +0.25…+1.22 s, cực đại +10.62 s;</li>
 *   <li>lẫn đuôi câu trước vào đầu câu sau: <b>13 cặp câu</b>;</li>
 *   <li>cắt mất âm cuối: 8/93 câu, nặng nhất −1.27 s;</li>
 *   <li>mất âm đầu: tới +5.88 s trên các lesson đi đường caption.</li>
 * </ul>
 *
 * <p><b>Cách xử lý:</b> gán mốc TỪ cho từng câu theo <b>THỨ TỰ TOKEN</b> (LCS alignment),
 * KHÔNG theo chồng lấn cửa sổ — vì chính cửa sổ segment là thứ đang sai. Ở ca lỗi thật
 * của lesson 28, cửa sổ câu 1 kết thúc 13.421 s trong khi từ cuối ("tomorrow") kéo tới
 * 14.720 s; gán theo chồng lấn sẽ đẩy từ cuối của câu 1 sang câu 2.
 *
 * <p>Câu đầu tiên giữ {@code start = 0} để <b>không cắt mất intro</b> (nhạc + tiêu đề).
 * Đo thực tế: nhạc intro dài 5.58–5.71 s và rất ổn định giữa các lesson.
 */
public final class SentenceBoundaryRefiner {

    /** Khoảng nới trước tối đa khi phát (giây). Luôn bị co lại theo khoảng trống thật. */
    public static final double MAX_PAD_BEFORE_SECONDS = 0.10;

    /**
     * Khoảng nới sau tối đa khi phát (giây). Luôn bị co lại theo khoảng trống thật.
     *
     * <p><b>ĐO BẰNG AUDIO THẬT</b> (Daily Dictation 6, 13 câu): mốc kết thúc TỪ mà Whisper trả về
     * SỚM hơn tiếng nói thật ~0.1–0.40 s — quét 50 ms cho thấy 2/12 câu còn tiếng nói 0.30–0.40 s
     * NGAY SAU mốc kết thúc. Với tail 0.05 s, từ cuối bị cụt đúng bằng lượng đó.
     *
     * <p>Khoảng trống THẬT giữa các câu đo được 0.44–1.22 s ⇒ nới 0.40 s là đủ che phần hụt mà
     * vẫn không lấn sang câu kề (nhờ luôn bị co xuống {@code gap/2}).
     */
    public static final double MAX_PAD_AFTER_SECONDS = 0.40;

    private SentenceBoundaryRefiner() {
    }

    /** Một mốc thời gian theo từ, đến từ {@code words[]} của nguồn (thường là Groq). */
    public record WordTiming(String text, double start, double end) {
    }

    /** Cửa sổ câu sau khi siết. {@code wordCount == 0} nghĩa là không gán được từ nào. */
    public record Bounds(double start, double end, int wordCount) {
    }

    /** Kết quả siết cho toàn bộ lesson. */
    public record Result(
            List<Bounds> bounds,
            List<List<WordTiming>> wordTimingsPerSentence,
            int assigned,
            int totalWords,
            int overlapPairs
    ) {
        /** Số câu không gán được mốc từ nào (giữ cửa sổ tạm). */
        public int sentencesWithoutWords() {
            int n = 0;
            for (Bounds b : bounds) {
                if (b.wordCount() == 0) {
                    n++;
                }
            }
            return n;
        }
    }

    /**
     * Siết cửa sổ cho toàn bộ lesson.
     *
     * @param transcripts    transcript từng câu, theo đúng thứ tự câu
     * @param words          mốc thời gian theo từ của cả lesson, PHẢI sắp theo thời gian
     * @param fallbackStarts cửa sổ tạm (từ segment) dùng khi một câu không gán được từ nào
     * @param fallbackEnds   cửa sổ tạm (từ segment) dùng khi một câu không gán được từ nào
     * @param keepIntro      {@code true} ⇒ câu đầu tiên giữ {@code start = 0} để không cắt intro
     */
    public static Result refine(
            List<String> transcripts,
            List<WordTiming> words,
            List<Double> fallbackStarts,
            List<Double> fallbackEnds,
            boolean keepIntro
    ) {
        int n = transcripts == null ? 0 : transcripts.size();
        List<List<WordTiming>> assigned = new ArrayList<>(n);
        for (int i = 0; i < n; i++) {
            assigned.add(new ArrayList<>());
        }
        int totalWords = words == null ? 0 : words.size();

        // Token của transcript từng câu, giữ mốc [bắt đầu, kết thúc) của từng câu trong dãy phẳng.
        List<String> targets = new ArrayList<>();
        int[] rangeStart = new int[n];
        int[] rangeEnd = new int[n];
        for (int i = 0; i < n; i++) {
            rangeStart[i] = targets.size();
            targets.addAll(tokenize(transcripts.get(i)));
            rangeEnd[i] = targets.size();
        }

        // Token của mốc từ, kèm chỉ số mốc từ gốc để quy ngược ra thời gian.
        List<String> actual = new ArrayList<>();
        List<Integer> actualOwner = new ArrayList<>();
        if (totalWords > 0) {
            for (int w = 0; w < totalWords; w++) {
                WordTiming timing = words.get(w);
                if (timing == null || !(timing.end() > timing.start())) {
                    continue;
                }
                for (String token : tokenize(timing.text())) {
                    actual.add(token);
                    actualOwner.add(w);
                }
            }
        }

        int assignedCount = 0;
        if (!targets.isEmpty() && !actual.isEmpty()) {
            Map<Integer, Integer> aligned = alignTokenIndexes(targets, actual);
            for (int i = 0; i < n; i++) {
                List<WordTiming> mine = assigned.get(i);
                int lastOwner = -1;
                for (int t = rangeStart[i]; t < rangeEnd[i]; t++) {
                    Integer matched = aligned.get(t);
                    if (matched == null || matched < 0 || matched >= actualOwner.size()) {
                        continue;
                    }
                    int owner = actualOwner.get(matched);
                    if (owner == lastOwner) {
                        continue;
                    }
                    lastOwner = owner;
                    mine.add(words.get(owner));
                }
                assignedCount += mine.size();
            }
        }

        List<Bounds> bounds = new ArrayList<>(n);
        for (int i = 0; i < n; i++) {
            List<WordTiming> mine = assigned.get(i);
            double fallbackStart = fallbackStarts == null ? 0.0 : fallbackStarts.get(i);
            double fallbackEnd = fallbackEnds == null ? fallbackStart : fallbackEnds.get(i);
            if (mine.isEmpty()) {
                // Không gán được mốc từ ⇒ giữ cửa sổ tạm (QA gate sẽ chặn).
                bounds.add(new Bounds(round(fallbackStart), round(fallbackEnd), 0));
                continue;
            }
            double start = Double.MAX_VALUE;
            double end = -Double.MAX_VALUE;
            for (WordTiming timing : mine) {
                start = Math.min(start, timing.start());
                end = Math.max(end, timing.end());
            }
            if (i == 0 && keepIntro) {
                start = 0.0; // giữ nguyên intro (nhạc + tiêu đề) ở đầu bài
            }
            if (start >= end) {
                start = fallbackStart;
                end = fallbackEnd;
            }
            bounds.add(new Bounds(round(start), round(end), mine.size()));
        }

        return new Result(bounds, assigned, assignedCount, totalWords, countOverlaps(bounds));
    }

    /**
     * Đếm số cặp câu kề nhau có cửa sổ chồng lấn.
     *
     * <p>Nguyên nhân duy nhất đo được: Whisper trả mốc TỪ chồng lấn (lesson 25 lệch 0,64 s —
     * bất khả thi với lời nói thật). Đây là <b>nhiễu ở dữ liệu ASR thượng nguồn</b>, không phải
     * lỗi của pipeline, nên QA gate ghi nhận là CẢNH BÁO thay vì chặn publish.
     *
     * <p>Không tự ý cắt bù: cắt vào vùng chồng đó sẽ đồng thời làm cụt từ của cả hai câu.
     */
    public static int countOverlaps(List<Bounds> bounds) {
        int overlaps = 0;
        for (int i = 0; i + 1 < bounds.size(); i++) {
            if (bounds.get(i).end() > bounds.get(i + 1).start() + 1e-9) {
                overlaps++;
            }
        }
        return overlaps;
    }

    /**
     * Khoảng nới trước thực tế: không vượt quá nửa khoảng trống tới câu trước.
     *
     * @param previousEnd mốc kết thúc của câu trước, {@code NaN} nếu là câu đầu
     */
    public static double adaptivePadBefore(double previousEnd, double start, double wanted) {
        if (!Double.isFinite(previousEnd)) {
            return wanted;
        }
        double gap = start - previousEnd;
        if (gap <= 0.0) {
            return 0.0;
        }
        return Math.min(wanted, gap / 2.0);
    }

    /**
     * Khoảng nới sau thực tế: không vượt quá nửa khoảng trống tới câu sau.
     *
     * @param nextStart mốc bắt đầu của câu sau, {@code NaN} nếu là câu cuối
     */
    public static double adaptivePadAfter(double end, double nextStart, double wanted) {
        if (!Double.isFinite(nextStart)) {
            return wanted;
        }
        double gap = nextStart - end;
        if (gap <= 0.0) {
            return 0.0;
        }
        return Math.min(wanted, gap / 2.0);
    }

    /** Tách token giống {@code DictationScorer.normalizeWords}: chữ/số, bỏ dấu câu. */
    static List<String> tokenize(String text) {
        List<String> tokens = new ArrayList<>();
        if (text == null || text.isBlank()) {
            return tokens;
        }
        StringBuilder current = new StringBuilder();
        for (int i = 0; i < text.length(); i++) {
            char c = Character.toLowerCase(text.charAt(i));
            if (Character.isLetterOrDigit(c) || c == '\'') {
                current.append(c);
            } else if (current.length() > 0) {
                tokens.add(current.toString());
                current.setLength(0);
            }
        }
        if (current.length() > 0) {
            tokens.add(current.toString());
        }
        return tokens;
    }

    /** Căn hai dãy token bằng LCS; trả về ánh xạ chỉ số a → chỉ số b cho các token khớp. */
    static Map<Integer, Integer> alignTokenIndexes(List<String> a, List<String> b) {
        Map<Integer, Integer> map = new HashMap<>();
        int n = a.size();
        int m = b.size();
        if (n == 0 || m == 0) {
            return map;
        }
        int[][] lcs = new int[n + 1][m + 1];
        for (int i = n - 1; i >= 0; i--) {
            for (int j = m - 1; j >= 0; j--) {
                lcs[i][j] = a.get(i).equals(b.get(j))
                        ? lcs[i + 1][j + 1] + 1
                        : Math.max(lcs[i + 1][j], lcs[i][j + 1]);
            }
        }
        int i = 0;
        int j = 0;
        while (i < n && j < m) {
            if (a.get(i).equals(b.get(j))) {
                map.put(i, j);
                i++;
                j++;
            } else if (lcs[i + 1][j] >= lcs[i][j + 1]) {
                i++;
            } else {
                j++;
            }
        }
        return map;
    }

    private static double round(double value) {
        return Math.round(value * 1000.0) / 1000.0;
    }
}
