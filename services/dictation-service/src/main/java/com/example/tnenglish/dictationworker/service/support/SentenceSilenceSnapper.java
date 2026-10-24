package com.example.tnenglish.dictationworker.service.support;

import java.util.ArrayList;
import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Snap biên câu vào KHOẢNG LẶNG THẬT của audio (VAD bằng ffmpeg {@code silencedetect}).
 *
 * <p><b>Vì sao cần:</b> mốc TỪ của Whisper lệch khỏi biên lời nói thật — đo bằng audio
 * (Daily Dictation 6, quét biên độ từng 50 ms): mốc KẾT THÚC sớm hơn tiếng nói ~0.1–0.40 s.
 * Vì vậy tầng phát phải nới tail tới 0.40 s để không cụt từ, mà nới nhiều thì dễ lấn câu kề.
 *
 * <p><b>Cách xử lý:</b> không cần biết từ kết thúc ở giây nào — chỉ cần biết <b>chỗ nào im lặng</b>.
 * Với mỗi cặp câu kề nhau, tìm khoảng lặng chồng lấn nhiều nhất với vùng giữa hai câu, rồi đặt
 * <b>đuôi câu trước</b> và <b>đầu câu sau</b> vào trong khoảng lặng đó. Nhờ vậy biên luôn nằm
 * trong khoảng lặng ⇒ không cụt từ, không lấn câu kề, và tầng phát chỉ cần khoảng nới nhỏ.
 *
 * <p>An toàn: nếu quanh biên KHÔNG có khoảng lặng nào (nhạc nền xuyên suốt, nói dính liền),
 * giữ nguyên biên cũ — không đoán bừa.
 */
public final class SentenceSilenceSnapper {

    /** Lùi vào trong khoảng lặng bao nhiêu giây (tránh đúng mép sóng âm). */
    public static final double PROBE_INTO_SILENCE_SECONDS = 0.05;

    /** Cho phép khoảng lặng lệch khỏi vùng giữa hai câu bao nhiêu giây. */
    public static final double SEARCH_SLACK_SECONDS = 0.60;

    /**
     * Khoảng lặng DÀI hơn mức này KHÔNG dùng làm biên câu.
     *
     * <p>Review chỉ ra: khoảng lặng phủ CẢ FILE (audio chỉ có nhạc / không có tiếng nói — Silero
     * trả đúng 1 khoảng lặng cho cả file) làm SẬP cửa sổ câu: {@code [(0,5),(26,32)]} +
     * silence {@code [0,32]} ⇒ {@code [(0,0.05),(31.95,32)]}. Nhịp nghỉ thật giữa 2 câu ≤ ~2.5 s
     * nên 4 s là mức chặn an toàn.
     */
    public static final double MAX_BOUNDARY_SILENCE_SECONDS = 4.0;

    /** Dịch chuyển LÙI tối đa của biên so với biên gốc (giây). */
    public static final double MAX_BACK_SHIFT_SECONDS = 0.30;

    /** Dịch chuyển TIẾN tối đa của biên so với biên gốc (giây). */
    public static final double MAX_FWD_SHIFT_SECONDS = 0.60;

    private static final Pattern SILENCE_START = Pattern.compile("silence_start:\\s*(-?[0-9.]+)");
    private static final Pattern SILENCE_END = Pattern.compile("silence_end:\\s*(-?[0-9.]+)");

    private SentenceSilenceSnapper() {
    }

    /** Một khoảng lặng [start, end] (giây). */
    public record Silence(double start, double end) {
    }

    /** Cửa sổ câu [start, end] (giây). */
    public record Bounds(double start, double end) {
    }

    /**
     * Đọc log {@code silencedetect} của ffmpeg thành danh sách khoảng lặng.
     * Log nằm ở stderr, dạng:
     * <pre>
     * [silencedetect @ ...] silence_start: 5.621474
     * [silencedetect @ ...] silence_end: 8.646168 | silence_duration: 3.024694
     * </pre>
     * Khoảng lặng chưa đóng (hết file) được bỏ qua.
     */
    public static List<Silence> parse(String ffmpegLog) {
        List<Silence> result = new ArrayList<>();
        if (ffmpegLog == null || ffmpegLog.isBlank()) {
            return result;
        }
        Double start = null;
        for (String line : ffmpegLog.split("\\R")) {
            Matcher ms = SILENCE_START.matcher(line);
            if (ms.find()) {
                start = parseDouble(ms.group(1));
                continue;
            }
            Matcher me = SILENCE_END.matcher(line);
            if (me.find() && start != null) {
                Double end = parseDouble(me.group(1));
                if (end != null && end > start) {
                    result.add(new Silence(start, end));
                }
                start = null;
            }
        }
        return result;
    }

    /**
     * Snap biên giữa các câu kề nhau vào khoảng lặng thật.
     *
     * @param bounds    cửa sổ câu theo thứ tự (đầu vào không bị sửa)
     * @param silences  khoảng lặng đọc từ audio
     * @param keepIntro {@code true} ⇒ luôn giữ {@code start = 0} cho câu đầu (không cắt intro)
     * @return cửa sổ mới
     */
    public static List<Bounds> snap(List<Bounds> bounds, List<Silence> silences, boolean keepIntro) {
        List<Bounds> out = new ArrayList<>(bounds.size());
        for (Bounds b : bounds) {
            out.add(new Bounds(b.start(), b.end()));
        }
        // keepIntro phải áp NGAY, kể cả khi thoát sớm (review: trước đây bị bỏ qua khi
        // bounds.size() < 2 hoặc không có khoảng lặng).
        if (keepIntro && !out.isEmpty()) {
            out.set(0, new Bounds(0.0, out.get(0).end()));
        }
        if (bounds.size() < 2 || silences == null || silences.isEmpty()) {
            return out;
        }

        for (int i = 0; i + 1 < out.size(); i++) {
            double curEnd = out.get(i).end();
            double nxtStart = out.get(i + 1).start();

            Silence best = null;
            double bestOverlap = 0.0;
            for (Silence s : silences) {
                if (s.end() - s.start() > MAX_BOUNDARY_SILENCE_SECONDS) {
                    continue; // quá dài (cả file / cả đoạn nhạc) — không phải nhịp nghỉ giữa câu
                }
                // NGUYÊN TẮC (bug thật đã đo ở lesson 33): khoảng lặng dùng làm biên phải
                // KẾT THÚC SAU mốc kết thúc câu (tức nằm SAU nội dung câu). Đã đo được mốc
                // KẾT THÚC từ của Whisper SỚM hơn tiếng nói, nên khoảng lặng đúng luôn ở phía sau.
                // Nếu nhận khoảng lặng kết thúc TRƯỚC biên thì sẽ cắt mất chính nội dung câu:
                // lesson 33 câu #1 end 12.400 chọn nhầm lặng 10.016–12.288 ⇒ biên lùi 2.3s 🔴
                if (s.end() < curEnd) {
                    continue;
                }
                if (s.end() < curEnd - SEARCH_SLACK_SECONDS || s.start() > nxtStart + SEARCH_SLACK_SECONDS) {
                    continue;
                }
                // Dùng cửa sổ ĐÃ NỚI SLACK để tính overlap (bug thật đã đo được).
                // Khi Whisper đặt biên SAI thì khe hở giữa hai câu có thể bằng 0/âm, còn khoảng
                // lặng THẬT lại LỆCH khỏi biên ⇒ overlap tính trên khe hở thô ra ÂM nên không
                // bao giờ được chọn, snap bỏ qua cặp đó. Ca thật lesson 35 câu #1→#2:
                // curEnd=12.400, nxtStart=12.400, lặng thật 12.65–12.95 ⇒ thô = −0.25 (bị bỏ),
                // với slack = min(12.95,13.00) − max(12.65,11.80) = +0.30 ⇒ được chọn.
                double overlap = Math.min(s.end(), nxtStart + SEARCH_SLACK_SECONDS)
                        - Math.max(s.start(), curEnd - SEARCH_SLACK_SECONDS);
                if (overlap > bestOverlap) {
                    bestOverlap = overlap;
                    best = s;
                }
            }
            if (best == null) {
                continue; // không có khoảng lặng quanh biên ⇒ giữ nguyên
            }

            double mid = (best.start() + best.end()) / 2.0;
            // Giới hạn dịch chuyển: không lùi quá MAX_BACK và không tiến quá MAX_FWD so với biên gốc,
            // để một khoảng lặng dài/hụt vẫn không thể phá nội dung câu.
            double newEnd = Math.min(best.start() + PROBE_INTO_SILENCE_SECONDS, mid);
            newEnd = Math.max(newEnd, curEnd - MAX_BACK_SHIFT_SECONDS);
            double newStart = Math.max(best.end() - PROBE_INTO_SILENCE_SECONDS, mid);
            newStart = Math.min(newStart, nxtStart + MAX_FWD_SHIFT_SECONDS);
            if (newEnd >= newStart) {
                newEnd = mid;
                newStart = mid;
            }
            if (newEnd <= out.get(i).start() || newStart >= out.get(i + 1).end()) {
                continue; // kết quả vô lý ⇒ giữ nguyên
            }
            out.set(i, new Bounds(out.get(i).start(), round(newEnd)));
            out.set(i + 1, new Bounds(round(newStart), out.get(i + 1).end()));
        }

        if (keepIntro && !out.isEmpty()) {
            out.set(0, new Bounds(0.0, out.get(0).end()));
        }
        enforceOrder(out);
        return out;
    }

    /**
     * Ép thứ tự hợp lệ sau khi làm tròn: {@code start <= end} mỗi câu, và {@code end(i) <= start(i+1)}
     * giữa hai câu kề. Review: hai lần {@code round()} độc lập có thể gây ĐẢO ~1 ms với input
     * không tròn tới mili-giây (start 1.2351 + silence bắt đầu 1.1852 ⇒ end 1.235 < start).
     */
    private static void enforceOrder(List<Bounds> bounds) {
        for (int i = 0; i < bounds.size(); i++) {
            Bounds b = bounds.get(i);
            if (b.end() < b.start()) {
                bounds.set(i, new Bounds(round(b.start()), round(b.start())));
            }
        }
        for (int i = 0; i + 1 < bounds.size(); i++) {
            Bounds current = bounds.get(i);
            Bounds next = bounds.get(i + 1);
            if (current.end() > next.start()) {
                double mid = round((current.end() + next.start()) / 2.0);
                bounds.set(i, new Bounds(Math.min(round(current.start()), mid), mid));
                bounds.set(i + 1, new Bounds(mid, Math.max(round(next.end()), mid)));
            }
        }
    }

    private static Double parseDouble(String raw) {
        try {
            return Double.parseDouble(raw);
        } catch (NumberFormatException e) {
            return null;
        }
    }

    private static double round(double v) {
        return Math.round(v * 1000.0) / 1000.0;
    }
}
