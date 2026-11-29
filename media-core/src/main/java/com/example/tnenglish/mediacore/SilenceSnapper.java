package com.example.tnenglish.mediacore;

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
public final class SilenceSnapper {

    /** Lùi vào trong khoảng lặng tối đa bao nhiêu giây (giữ trọn âm bật đầu /p,t,k/ và âm gió cuối). */
    public static final double PROBE_INTO_SILENCE_SECONDS = 0.12;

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

    /**
     * Dịch chuyển LÙI tối đa của biên so với biên gốc (giây).
     * Giữ ở mức 40 ms dưới ngưỡng cắt từ 100 ms để bước snap không bao giờ làm cụt phụ âm cuối.
     */
    public static final double MAX_BACK_SHIFT_SECONDS = 0.04;

    /** Dịch chuyển LÙI tối đa của điểm bắt đầu câu sau (tránh kéo nhạc dạo/khoảng nghỉ dài vào đầu câu). */
    public static final double MAX_START_BACK_SHIFT_SECONDS = 0.30;

    /** Dịch chuyển TIẾN tối đa của biên so với biên gốc (giây). */
    public static final double MAX_FWD_SHIFT_SECONDS = 0.60;

    /** Thông số tìm đáy năng lượng RMS (16 kHz) khi không có khoảng lặng VAD rõ ràng. */
    private static final int PCM_SAMPLE_RATE = 16000;
    private static final int RMS_WINDOW_SAMPLES = 320; // 20 ms
    private static final int RMS_HOP_SAMPLES = 160;    // 10 ms
    private static final double RMS_VALLEY_RATIO_THRESHOLD = 0.45;
    private static final double RMS_SEARCH_FWD_SECONDS = 0.30;

    private static final Pattern SILENCE_START = Pattern.compile("silence_start:\\s*(-?[0-9.]+)");
    private static final Pattern SILENCE_END = Pattern.compile("silence_end:\\s*(-?[0-9.]+)");

    private SilenceSnapper() {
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
        return snap(bounds, silences, null, keepIntro);
    }

    /**
     * Snap biên giữa các câu kề nhau vào khoảng lặng thật (Silero VAD).
     * Khi một cặp câu nói dính liền không có khoảng lặng VAD rõ ràng, fallback sang tìm
     * <b>đáy năng lượng RMS</b> trên mẫu PCM 16 kHz (nếu được cung cấp) để cắt đúng điểm
     * trầm nhất giữa hai câu, giảm tối đa việc âm đuôi câu trước lọt sang đầu câu sau.
     *
     * @param bounds    cửa sổ câu theo thứ tự (đầu vào không bị sửa)
     * @param silences  khoảng lặng đọc từ audio
     * @param pcm16k    mẫu PCM 16 kHz mono trong [-1, 1] (có thể null)
     * @param keepIntro {@code true} ⇒ luôn giữ {@code start = 0} cho câu đầu (không cắt intro)
     * @return cửa sổ mới
     */
    public static List<Bounds> snap(
            List<Bounds> bounds,
            List<Silence> silences,
            float[] pcm16k,
            boolean keepIntro
    ) {
        List<Bounds> out = new ArrayList<>(bounds.size());
        for (Bounds b : bounds) {
            out.add(new Bounds(b.start(), b.end()));
        }
        // keepIntro phải áp NGAY, kể cả khi thoát sớm (review: trước đây bị bỏ qua khi
        // bounds.size() < 2 hoặc không có khoảng lặng).
        if (keepIntro && !out.isEmpty()) {
            out.set(0, new Bounds(0.0, out.get(0).end()));
        }
        boolean hasSilences = silences != null && !silences.isEmpty();
        boolean hasPcm = pcm16k != null && pcm16k.length >= RMS_WINDOW_SAMPLES * 4;
        // Bài chỉ có một câu vẫn cần sửa âm đuôi bằng PCM ở bước refinement bên dưới.
        if (bounds.isEmpty() || (!hasSilences && !hasPcm)) {
            return out;
        }

        for (int i = 0; i + 1 < out.size(); i++) {
            double curEnd = out.get(i).end();
            double nxtStart = out.get(i + 1).start();

            Silence best = null;
            boolean bestDirect = false;
            double bestScore = -Double.MAX_VALUE;
            double gapMid = (curEnd + nxtStart) / 2.0;
            if (hasSilences) {
                for (Silence s : silences) {
                    if (s.end() - s.start() > MAX_BOUNDARY_SILENCE_SECONDS) {
                        continue; // quá dài (cả file / cả đoạn nhạc) — không phải nhịp nghỉ giữa câu
                    }
                    // NGUYÊN TẮC (bug thật đã đo ở lesson 33): khoảng lặng dùng làm biên phải
                    // KẾT THÚC SAU mốc kết thúc câu (tức nằm SAU nội dung câu).
                    if (s.end() < curEnd) {
                        continue;
                    }
                    if (s.end() < curEnd - SEARCH_SLACK_SECONDS || s.start() > nxtStart + SEARCH_SLACK_SECONDS) {
                        continue;
                    }
                    // Ưu tiên TUYỆT ĐỐI khoảng lặng nằm trực tiếp trong khe giữa 2 câu
                    // [curEnd - 0.05, nxtStart + 0.05] — tránh chọn nhầm khoảng lặng rộng hơn
                    // nhưng nằm sâu BÊN TRONG câu sau (nuốt từ đầu của câu sau vào câu trước).
                    boolean direct = s.start() <= nxtStart + 0.05 && s.end() >= curEnd - 0.05;
                    if (bestDirect && !direct) {
                        continue;
                    }
                    double overlap = Math.min(s.end(), nxtStart + SEARCH_SLACK_SECONDS)
                            - Math.max(s.start(), curEnd - SEARCH_SLACK_SECONDS);
                    if (overlap <= 0.0) {
                        continue;
                    }
                    double sMid = (s.start() + s.end()) / 2.0;
                    double score = direct
                            ? overlap - 0.5 * Math.abs(sMid - gapMid)
                            : overlap - 0.8 * Math.abs(sMid - gapMid);
                    if ((direct && !bestDirect) || score > bestScore) {
                        bestDirect = direct;
                        bestScore = score;
                        best = s;
                    }
                }
            }
            if (best == null) {
                // Chỉ dùng đáy năng lượng RMS khi 2 câu thực sự nói sát nhau (khe <= 0.35 s).
                // Nếu hai câu đã cách nhau xa (ví dụ có 3–9 giây nhạc dạo giữa 2 phần podcast),
                // tuyệt đối KHÔNG kéo điểm bắt đầu câu sau lùi về sát câu trước.
                if (hasPcm && (nxtStart - curEnd) <= 0.35) {
                    Double valley = findEnergyValley(
                            pcm16k,
                            Math.max(out.get(i).start() + 0.15, curEnd - MAX_BACK_SHIFT_SECONDS),
                            Math.min(out.get(i + 1).end() - 0.15, Math.max(curEnd, nxtStart) + RMS_SEARCH_FWD_SECONDS),
                            (curEnd + nxtStart) / 2.0);
                    if (valley != null
                            && valley >= curEnd - MAX_BACK_SHIFT_SECONDS
                            && valley <= nxtStart + RMS_SEARCH_FWD_SECONDS
                            && valley > out.get(i).start() + 0.05
                            && valley < out.get(i + 1).end() - 0.05) {
                        double snapped = round(valley);
                        out.set(i, new Bounds(out.get(i).start(), snapped));
                        out.set(i + 1, new Bounds(snapped, out.get(i + 1).end()));
                    }
                }
                continue;
            }

            double silDur = best.end() - best.start();
            double endProbe = Math.min(PROBE_INTO_SILENCE_SECONDS, Math.max(0.05, silDur * 0.30));
            double startProbe = Math.min(0.22, Math.max(0.05, silDur * 0.40));
            double mid = (best.start() + best.end()) / 2.0;
            // Giới hạn dịch chuyển: không lùi quá MAX_BACK và không tiến quá MAX_FWD so với biên gốc,
            // đồng thời dành khoảng đệm ~150–220 ms trước câu sau khi khoảng lặng đủ rộng để giữ trọn
            // phụ âm vô thanh đầu câu (/p/, /t/, /k/, "position", "Tip", "and") trước ngưỡng kích hoạt của VAD.
            double newEnd = Math.min(best.start() + endProbe, mid);
            newEnd = Math.max(newEnd, curEnd - MAX_BACK_SHIFT_SECONDS);
            newEnd = Math.min(newEnd, curEnd + MAX_FWD_SHIFT_SECONDS);
            double newStart = Math.max(best.end() - startProbe, mid);
            newStart = Math.max(newStart, nxtStart - MAX_START_BACK_SHIFT_SECONDS);
            newStart = Math.min(newStart, nxtStart + MAX_FWD_SHIFT_SECONDS);
            if (newEnd >= newStart) {
                double safeMin = curEnd - MAX_BACK_SHIFT_SECONDS;
                double safeMax = Math.max(safeMin, nxtStart + MAX_FWD_SHIFT_SECONDS);
                double meet = Math.max(safeMin, Math.min(safeMax, (newEnd + newStart) / 2.0));
                newEnd = meet;
                newStart = meet;
            }
            if (newEnd <= out.get(i).start() || newStart >= out.get(i + 1).end()) {
                continue; // kết quả vô lý ⇒ giữ nguyên
            }
            out.set(i, new Bounds(out.get(i).start(), round(newEnd)));
            out.set(i + 1, new Bounds(round(newStart), out.get(i + 1).end()));
        }

        if (hasPcm) {
            refineQuietBoundaries(out, bounds, pcm16k);
        }
        if (keepIntro && !out.isEmpty()) {
            out.set(0, new Bounds(0.0, out.get(0).end()));
        }
        enforceOrder(out);
        return out;
    }

    /**
     * CTC đánh dấu vùng ký tự, không phải toàn bộ âm thanh của từ. Khi Silero gộp hai câu
     * thành một vùng nói, biên CTC có thể còn nằm trong nguyên âm cuối/đầu (đã gặp ở
     * "do. It" và "picnics. I"). Chỉ sửa khi tìm được một đoạn PCM thực sự rất nhỏ
     * trong khe CTC; không dùng đáy tương đối của nhạc nền để đoán một khoảng nghỉ.
     */
    private static void refineQuietBoundaries(List<Bounds> out, List<Bounds> original, float[] pcm) {
        for (int i = 0; i + 1 < out.size(); i++) {
            Bounds left = out.get(i);
            Bounds right = out.get(i + 1);
            Bounds originalLeft = original.get(i);
            Bounds originalRight = original.get(i + 1);
            double gap = originalRight.start() - originalLeft.end();
            // Không nối khoảng nghỉ/nhạc dạo dài, không sửa đầu vào có mốc chồng lấn.
            if (gap < 0.0 || gap > 1.2) continue;
            double from = Math.max(left.start() + 0.15, originalLeft.end() - MAX_BACK_SHIFT_SECONDS);
            double to = Math.min(right.end() - 0.15, originalRight.start() + 0.08);
            Silence quiet = findQuietRun(pcm, from, to,
                    (originalLeft.end() + originalRight.start()) / 2.0, originalRight.start());
            if (quiet == null) continue;
            double duration = quiet.end() - quiet.start();
            double end = round(quiet.start() + Math.min(0.05, duration * 0.30));
            double start = round(quiet.end() - Math.min(0.10, duration * 0.30));
            if (end < originalLeft.end() - MAX_BACK_SHIFT_SECONDS
                    || end > originalLeft.end() + MAX_FWD_SHIFT_SECONDS
                    || start < originalRight.start() - MAX_START_BACK_SHIFT_SECONDS
                    || start > originalRight.start() + 0.08
                    || end <= left.start() || start >= right.end()) continue;
            out.set(i, new Bounds(left.start(), end));
            out.set(i + 1, new Bounds(start, right.end()));
        }
        // Câu cuối không có câu kế để vòng snap tìm khoảng nghỉ; vẫn giữ trọn âm đuôi.
        if (!out.isEmpty()) {
            int last = out.size() - 1;
            Bounds row = out.get(last);
            Silence quiet = findQuietRun(pcm, row.end(), row.end() + 0.4, row.end(), row.end() + 0.4);
            if (quiet != null && quiet.start() > row.end()) {
                double end = round(quiet.start() + Math.min(0.05, (quiet.end() - quiet.start()) * 0.30));
                out.set(last, new Bounds(row.start(), end));
            }
        }
    }

    /** Content-fenced quiet search for the final shared refinement; not a global padding rule. */
    public static Silence quietBetween(float[] pcm, double from, double to, double preferred) {
        return findQuietRun(pcm, from, to, preferred, to);
    }

    /** Khoảng nhỏ tiếng liên tục >= 40 ms, đồng thời thấp hơn -45 dBFS và 3.5% đỉnh cục bộ. */
    private static Silence findQuietRun(float[] pcm, double from, double to, double center, double latestStart) {
        int start = Math.max(0, (int) Math.ceil(from * PCM_SAMPLE_RATE / RMS_HOP_SAMPLES) * RMS_HOP_SAMPLES);
        int end = Math.min(pcm.length - RMS_WINDOW_SAMPLES, (int) Math.floor(to * PCM_SAMPLE_RATE));
        if (end - start < RMS_HOP_SAMPLES * 4) return null;
        double peak = 0.0;
        int peakStart = Math.max(0, start - PCM_SAMPLE_RATE / 2);
        int peakEnd = Math.min(pcm.length - RMS_WINDOW_SAMPLES, end + PCM_SAMPLE_RATE / 2);
        for (int p = peakStart; p <= peakEnd; p += RMS_HOP_SAMPLES) {
            peak = Math.max(peak, frameRms(pcm, p));
        }
        if (peak < 1e-4) return null;
        double threshold = Math.min(0.005623, peak * 0.035);
        Silence best = null;
        double bestScore = -Double.MAX_VALUE;
        int runStart = -1;
        for (int p = start; p <= end + RMS_HOP_SAMPLES; p += RMS_HOP_SAMPLES) {
            boolean quiet = p <= end && frameRms(pcm, p) <= threshold;
            if (quiet && runStart < 0) runStart = p;
            if (!quiet && runStart >= 0) {
                double a = (runStart + RMS_WINDOW_SAMPLES / 2.0) / PCM_SAMPLE_RATE;
                double b = (p + RMS_WINDOW_SAMPLES / 2.0) / PCM_SAMPLE_RATE;
                if (b - a >= 0.039 && a <= latestStart) {
                    double score = b - a - 0.5 * Math.abs((a + b) / 2.0 - center);
                    if (score > bestScore) {
                        bestScore = score;
                        best = new Silence(a, b);
                    }
                }
                runStart = -1;
            }
        }
        return best;
    }

    /**
     * Quét khung 20 ms (bước 10 ms) quanh vùng biên để tìm đáy năng lượng RMS thật.
     * Chỉ trả về điểm cắt nếu năng lượng tại đáy giảm rõ rệt so với đỉnh lời nói xung quanh.
     */
    private static Double findEnergyValley(
            float[] pcm16k, double searchStart, double searchEnd, double preferredCenter
    ) {
        if (searchEnd - searchStart < 0.04) {
            return null;
        }
        double duration = (double) pcm16k.length / PCM_SAMPLE_RATE;
        double start = Math.max(0.0, searchStart);
        double end = Math.min(duration, searchEnd);
        if (end - start < 0.04) {
            return null;
        }

        // Đo đỉnh năng lượng cục bộ trong ±0.5 s quanh vùng biên để làm chuẩn so sánh.
        int peakFrom = Math.max(0, (int) Math.floor((start - 0.5) * PCM_SAMPLE_RATE));
        int peakTo = Math.min(pcm16k.length - RMS_WINDOW_SAMPLES, (int) Math.ceil((end + 0.5) * PCM_SAMPLE_RATE));
        double localPeakRms = 0.0;
        for (int pos = peakFrom; pos <= peakTo; pos += RMS_HOP_SAMPLES) {
            double rms = frameRms(pcm16k, pos);
            if (rms > localPeakRms) {
                localPeakRms = rms;
            }
        }
        if (localPeakRms < 1e-4) {
            return null;
        }

        int from = Math.max(0, (int) Math.floor(start * PCM_SAMPLE_RATE));
        int to = Math.min(pcm16k.length - RMS_WINDOW_SAMPLES, (int) Math.ceil(end * PCM_SAMPLE_RATE));
        double span = Math.max(0.05, end - start);

        double bestScore = Double.POSITIVE_INFINITY;
        double bestRms = Double.POSITIVE_INFINITY;
        double bestTime = Double.NaN;

        for (int pos = from; pos <= to; pos += RMS_HOP_SAMPLES) {
            double rms = frameRms(pcm16k, pos);
            double t = (pos + RMS_WINDOW_SAMPLES / 2.0) / (double) PCM_SAMPLE_RATE;
            double distPenalty = 1.0 + 0.15 * Math.abs(t - preferredCenter) / span;
            double score = rms * distPenalty;
            if (score < bestScore) {
                bestScore = score;
                bestRms = rms;
                bestTime = t;
            }
        }

        if (!Double.isFinite(bestTime) || bestRms >= localPeakRms * RMS_VALLEY_RATIO_THRESHOLD) {
            return null;
        }
        return bestTime;
    }

    private static double frameRms(float[] pcm, int offset) {
        double sumSq = 0.0;
        int end = Math.min(pcm.length, offset + RMS_WINDOW_SAMPLES);
        int count = end - offset;
        if (count <= 0) {
            return 0.0;
        }
        for (int i = offset; i < end; i++) {
            double v = pcm[i];
            sumSq += v * v;
        }
        return Math.sqrt(sumSq / count);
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
