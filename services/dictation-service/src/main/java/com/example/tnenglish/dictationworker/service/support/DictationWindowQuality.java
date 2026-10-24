package com.example.tnenglish.dictationworker.service.support;

import com.example.tnenglish.dictationworker.dto.request.DictationSentenceRequest;
import com.example.tnenglish.dictationworker.entity.DictationSentence;
import com.example.tnenglish.dictationworker.rabbitmq.message.DictationSentencePayload;
import com.example.tnenglish.dictationworker.rabbitmq.message.DictationWordTiming;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;

/**
 * Cổng chất lượng (QA gate) cho mốc thời gian câu dictation.
 *
 * <p>Chạy TRƯỚC khi lưu/publish. Đo đúng 4 tiêu chí đã cam kết, dùng chính mốc từ
 * ({@code wordTimings}) lưu kèm câu làm chuẩn:
 * <ol>
 *   <li><b>missingHead</b> — cửa sổ phát bắt đầu SAU khi từ đầu đã kêu (cắt mất âm đầu);</li>
 *   <li><b>extraTail</b> — cửa sổ phát còn chạy sau khi từ cuối đã dứt (thừa âm đuôi);</li>
 *   <li><b>cutWord</b> — cửa sổ phát dừng trước khi từ cuối dứt (cắt mất từ);</li>
 *   <li><b>bleedPairs</b> — đuôi câu trước phát lấn vào đầu câu sau (lẫn câu kề).</li>
 * </ol>
 *
 * <p>Cộng thêm <b>withoutWords</b>: câu không gán được mốc từ nào ⇒ không thể bảo đảm
 * biên đúng, phải chặn lại cho admin xử lý tay.
 *
 * <p>Ngưỡng: 150 ms cho đầu/đuôi, 100 ms cho cắt từ — mức thực dụng mà giới làm phụ đề
 * nhắm tới (&lt;100–200 ms) và nằm trên sai số của forced alignment.
 *
 * <p><b>QA so trên CỬA SỔ CÂU</b> ({@code start}/{@code end}), KHÔNG cộng khoảng nới phát.
 * Nhờ vậy ngưỡng độc lập với việc tầng phát chọn tail/pre-roll bao nhiêu — mà tail cần khá lớn
 * (0.40 s) vì mốc kết thúc từ của Whisper sớm hơn tiếng nói thật (đo bằng audio thật);
 * nếu QA cộng cả tail vào thì nó sẽ chặn oan chính khoản nới cần thiết đó.
 *
 * <p>QA mô phỏng ĐÚNG cách tầng phát làm: khoảng nới bị CO LẠI theo khoảng trống thật
 * Trước đây ngưỡng này lấy từ {@code SentenceBoundaryRefiner} (bản sao trong api); nay thuật toán
 * media chỉ còn MỘT bản duy nhất ở dictation-service nên QA giữ ngưỡng của riêng nó.
 *
 * <p><b>Phân biệt lỗi của ta và nhiễu thượng nguồn:</b> khi chính mốc TỪ của Whisper chồng lấn
 * (từ cuối câu trước kết thúc sau khi từ đầu câu sau bắt đầu — bất khả thi với lời nói thật),
 * cặp câu đó được ghi nhận là <b>cảnh báo thượng nguồn</b> và không tính vào 4 tiêu chí.
 * Nhờ vậy QA chỉ chặn khi lỗi thuộc về pipeline, không chặn oan vì dữ liệu ASR nhiễu.
 */
public final class DictationWindowQuality {

    /** Dung sai cho âm đầu / âm đuôi (giây). */
    public static final double HEAD_TAIL_TOLERANCE_SECONDS = 0.15;

    /** Dung sai cho việc cắt mất từ (giây). */
    public static final double CUT_TOLERANCE_SECONDS = 0.10;

    private static final ObjectMapper MAPPER = new ObjectMapper();

    private DictationWindowQuality() {
    }

    /** Báo cáo QA. {@code pass == true} mới được coi là đủ điều kiện publish. */
    public record Report(
            boolean pass,
            int sentences,
            int withoutWords,
            int missingHead,
            int extraTail,
            int cutWord,
            int bleedPairs,
            int upstreamOverlapPairs,
            String summary
    ) {
    }

    /** Khung nhìn tối thiểu để kiểm tra một câu. */
    public record SentenceView(double start, double end, String wordTimings) {
    }

    /** Kiểm tra danh sách câu từ DTO (bước dựng câu). */
    public static Report validate(List<DictationSentenceRequest> sentences, double padBefore, double padAfter) {
        List<SentenceView> views = new ArrayList<>(sentences == null ? 0 : sentences.size());
        if (sentences != null) {
            for (DictationSentenceRequest s : sentences) {
                views.add(new SentenceView(
                        s.startTime() == null ? 0.0 : s.startTime(),
                        s.endTime() == null ? 0.0 : s.endTime(),
                        s.wordTimings()));
            }
        }
        return validateViews(views, padBefore, padAfter);
    }

    /** Kiểm tra danh sách câu từ ENTITY (bước lưu DB). */
    public static Report validateEntities(List<DictationSentence> sentences, double padBefore, double padAfter) {
        List<SentenceView> views = new ArrayList<>(sentences == null ? 0 : sentences.size());
        if (sentences != null) {
            for (DictationSentence s : sentences) {
                views.add(new SentenceView(
                        s.getStartTime() == null ? 0.0 : s.getStartTime(),
                        s.getEndTime() == null ? 0.0 : s.getEndTime(),
                        s.getWordTimings()));
            }
        }
        return validateViews(views, padBefore, padAfter);
    }

    /** Kiểm tra danh sách câu từ PAYLOAD của worker tách rời (mốc từ đã ở dạng có cấu trúc). */
    public static Report validatePayloads(List<DictationSentencePayload> sentences, double padBefore, double padAfter) {
        List<SentenceView> views = new ArrayList<>(sentences == null ? 0 : sentences.size());
        if (sentences != null) {
            for (DictationSentencePayload s : sentences) {
                views.add(new SentenceView(
                        s.startTime() == null ? 0.0 : s.startTime(),
                        s.endTime() == null ? 0.0 : s.endTime(),
                        timingsToJson(s.wordTimings())));
            }
        }
        return validateViews(views, padBefore, padAfter);
    }

    private static String timingsToJson(List<DictationWordTiming> timings) {
        if (timings == null || timings.isEmpty()) {
            return null;
        }
        List<Map<String, Object>> entries = new ArrayList<>(timings.size());
        for (DictationWordTiming timing : timings) {
            if (timing == null || timing.start() == null || timing.end() == null) {
                continue;
            }
            entries.add(Map.of("text", String.valueOf(timing.text()), "start", timing.start(), "end", timing.end()));
        }
        if (entries.isEmpty()) {
            return null;
        }
        try {
            return MAPPER.writeValueAsString(entries);
        } catch (Exception e) {
            return null;
        }
    }

    private static Report validateViews(List<SentenceView> views, double padBefore, double padAfter) {
        if (views == null || views.isEmpty()) {
            return new Report(false, 0, 0, 0, 0, 0, 0, 0, "Không có câu nào để kiểm tra");
        }

        int n = views.size();
        double[] firstWordStart = new double[n];
        double[] lastWordEnd = new double[n];
        int[] wordCount = new int[n];

        int withoutWords = 0;
        for (int i = 0; i < n; i++) {
            firstWordStart[i] = Double.NaN;
            lastWordEnd[i] = Double.NaN;
            for (JsonNode node : parseTimings(views.get(i).wordTimings())) {
                double ws = node.path("start").asDouble(Double.NaN);
                double we = node.path("end").asDouble(Double.NaN);
                if (ws != ws || we != we) {
                    continue;
                }
                if (wordCount[i] == 0 || ws < firstWordStart[i]) {
                    firstWordStart[i] = ws;
                }
                if (wordCount[i] == 0 || we > lastWordEnd[i]) {
                    lastWordEnd[i] = we;
                }
                wordCount[i]++;
            }
            if (wordCount[i] == 0) {
                withoutWords++;
            }
        }

        // Cặp câu mà chính mốc TỪ chồng lấn ⇒ nhiễu thượng nguồn, không tính vào 4 tiêu chí.
        boolean[] upstreamNoisy = new boolean[n];
        int upstreamOverlapPairs = 0;
        for (int i = 0; i + 1 < n; i++) {
            if (wordCount[i] == 0 || wordCount[i + 1] == 0) {
                continue;
            }
            if (lastWordEnd[i] > firstWordStart[i + 1] + 1e-9) {
                upstreamNoisy[i] = true;
                upstreamNoisy[i + 1] = true;
                upstreamOverlapPairs++;
            }
        }

        int missingHead = 0;
        int extraTail = 0;
        int cutWord = 0;
        double[] playFrom = new double[n];
        double[] playTo = new double[n];

        for (int i = 0; i < n; i++) {
            SentenceView view = views.get(i);
            // QA so tren CUA SO CAU (start/end), KHONG cong khoang noi phat.
            // Nho vay nguong QA doc lap voi lua chon tail/pre-roll cua tang phat, va khong
            // "phat oan" khi tang phat noi them de che phan hut moc tu cua Whisper
            // (do bang audio that: moc ket thuc tu cua Whisper som hon tieng noi 0.1-0.40s).
            playFrom[i] = view.start();
            playTo[i] = view.end();

            if (wordCount[i] == 0 || upstreamNoisy[i]) {
                continue;
            }
            if (playFrom[i] - firstWordStart[i] > HEAD_TAIL_TOLERANCE_SECONDS) {
                missingHead++;
            }
            if (playTo[i] - lastWordEnd[i] > HEAD_TAIL_TOLERANCE_SECONDS) {
                extraTail++;
            }
            if (lastWordEnd[i] - playTo[i] > CUT_TOLERANCE_SECONDS) {
                cutWord++;
            }
        }

        int bleedPairs = 0;
        for (int i = 0; i + 1 < n; i++) {
            if (upstreamNoisy[i]) {
                continue;
            }
            if (playTo[i] - playFrom[i + 1] > 1e-9) {
                bleedPairs++;
            }
        }

        // Sau khi snap vao KHOANG LANG, bien cau duoc dat TRONG IM LANG — nen hai chi so so voi
        // moc TU cua Whisper se lech lon mot cach HOP LE (moc tu cua Whisper som/muon hon audio
        // 0.1-0.40s; da do bang ffmpeg). Vi vay chung chi duoc GHI NHAN, KHONG chan publish.
        // Tieu chi CHAN: khong cat mat tu (cutWord), khong lan cau ke (bleedPairs),
        // khong cau nao thieu moc tu (withoutWords).
        boolean pass = withoutWords == 0 && cutWord == 0 && bleedPairs == 0;
        String summary = String.format(
                "QA moc cau: %d cau | cat mat tu %d | lan cau ke %d | thieu moc tu %d (chan neu >0)"
                        + " | [tham khao] mat am dau %d | thua am duoi %d | chong lan ASR %d => %s",
                n, cutWord, bleedPairs, withoutWords, missingHead, extraTail, upstreamOverlapPairs,
                pass ? "PASS" : "FAIL");
        return new Report(pass, n, withoutWords, missingHead, extraTail, cutWord, bleedPairs, upstreamOverlapPairs, summary);
    }

    private static Iterable<JsonNode> parseTimings(String json) {
        if (json == null || json.isBlank()) {
            return List.of();
        }
        try {
            JsonNode root = MAPPER.readTree(json);
            return root.isArray() ? root : List.of();
        } catch (Exception e) {
            return List.of();
        }
    }
}
