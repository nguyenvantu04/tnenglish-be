package com.example.tnenglish.mediacore;

import com.fasterxml.jackson.databind.ObjectMapper;

import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.MessageDigest;
import java.time.Instant;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.List;
import java.util.Objects;

/** Independent PCM boundary check. Low energy is a screening signal, not proof of phonetic completeness. */
public final class AudioBoundaryQuality {
    public static final String VERSION = "spoken-acoustic-v1";
    private static final ObjectMapper JSON = new ObjectMapper();
    private static final int RATE = 16000;
    private AudioBoundaryQuality() {}

    public record Issue(int sentence, String code, String detail) {}
    public record Report(String algorithm, String contentHash, String mediaSha256, String checkedAt,
                         String status, List<Issue> issues) {
        public Report { issues = issues == null ? List.of() : List.copyOf(issues); }
        public boolean passed() { return "PASS".equals(status) && VERSION.equals(algorithm) && issues.isEmpty(); }
        public String summary() {
            if (passed()) return "Đã kiểm tra tự động. Hãy nghe duyệt nội dung trước khi xuất bản.";
            if (issues.isEmpty()) return "Chưa xác nhận được lời đọc và mốc câu. Mở phần Kiểm tra lời đọc và mốc câu để kiểm tra lại.";
            return "Cần kiểm tra lời đọc và mốc câu trước khi xuất bản. Có " + issues.size()
                    + " mục cần kiểm tra. " + issues.stream().limit(3).map(AudioBoundaryQuality::issueSummary)
                    .distinct().reduce((a,b) -> a + "; " + b).orElse("")
                    + ". Mở phần Kiểm tra lời đọc và mốc câu để xem đầy đủ và nghe đối chiếu.";
        }
    }

    // Chỉ thay câu chữ sản phẩm; giữ nguyên issue/code/detail và số mục cho duyệt/xác minh.
    private static String issueSummary(Issue issue) {
        String code = issue.code();
        String detail = Objects.toString(issue.detail(), "");
        if ("ALIGNMENT_REVIEW".equals(code)) code = detail.split(":", 2)[0];
        String reason = switch (code) {
            case "ACTIVE_AUDIO_AT_START" -> "đầu câu có thể bị mất âm";
            case "ACTIVE_AUDIO_AT_END", "STORED_WINDOW_CUTS_ALIGNED_CONTENT" -> "mốc câu có thể cắt vào lời đọc";
            case "SENTENCE_OVERLAP", "WORD_TIMING_OVERLAP" -> "mốc thời gian chồng lấn";
            case "WORD_TIMING_MISSING", "STORED_WORD_TIMING_INCOMPLETE", "INCOMPLETE_TEXT_COVERAGE" -> "mốc từ chưa bao phủ đủ lời đọc";
            case "INVALID_BOUNDS", "WORD_OUTSIDE_BOUNDS" -> "mốc thời gian nằm ngoài đoạn âm thanh";
            case "PCM_UNAVAILABLE", "MEDIA_HASH_UNAVAILABLE" -> "chưa đọc được bản thu để kiểm tra";
            case "EMPTY_TRANSCRIPT", "NO_SPOKEN_CONTENT" -> "chưa có nội dung lời đọc để đối chiếu";
            case "NO_CONTENT_ENERGY" -> "chưa nhận ra lời đọc đủ rõ trong đoạn này";
            case "AMBIGUOUS_SPOKEN_FORM", "UNSUPPORTED_EXPRESSION" -> "cần nghe xác nhận cách đọc số, ký hiệu hoặc từ viết tắt";
            case "WEAK_EXPRESSION_ALIGNMENT", "LOW_ALIGNMENT_CONFIDENCE" -> "chưa xác định chắc lời đọc khớp văn bản";
            case "DISCONTINUOUS_EXPRESSION_ALIGNMENT" -> "mốc cụm từ có thể lệch sang đoạn bên cạnh";
            case "UNALIGNED_EXPRESSION" -> "chưa xác định được thời điểm đọc một phần văn bản";
            case "ALIGNMENT_FALLBACK", "FORCED_ALIGNMENT_DISABLED", "ALIGNMENT_NOT_VERIFIED" -> "chưa có kết quả đối chiếu lời đọc đáng tin cậy";
            case "STORED_SENTENCE_COUNT_CHANGED" -> "số câu đang lưu khác với kết quả đối chiếu";
            case "TRANSCRIPT_TAIL_REMOVED_REQUIRES_REVIEW" -> "phần cuối văn bản đã được rút gọn, cần nghe lại";
            default -> "cần nghe đối chiếu lời đọc với văn bản";
        };
        var location = java.util.regex.Pattern.compile("\\bsentences? (\\d+)(?:-(\\d+))?(?=\\s|$)").matcher(detail);
        String prefix = issue.sentence() > 0 ? "Câu " + issue.sentence() : "Toàn bài";
        if (issue.sentence() <= 0 && location.find())
            prefix = location.group(2) == null ? "Câu " + location.group(1) : "Câu " + location.group(1) + "–" + location.group(2);
        return prefix + ": " + reason;
    }

    public static Report inspect(List<MediaSentence> sentences, float[] pcm, Path media, List<String> alignmentProblems) {
        List<Issue> issues = new ArrayList<>();
        if (alignmentProblems == null || !alignmentProblems.isEmpty()) {
            for (String p : alignmentProblems == null ? List.of("ALIGNMENT_NOT_VERIFIED") : alignmentProblems)
                issues.add(new Issue(0, "ALIGNMENT_REVIEW", p));
        }
        if (pcm == null || pcm.length < 320) issues.add(new Issue(0,"PCM_UNAVAILABLE", "Không có audio để xác minh biên"));
        double duration = pcm == null ? 0 : pcm.length / (double) RATE;
        for (int i = 0; i < sentences.size(); i++) {
            MediaSentence s = sentences.get(i);
            int number = i + 1;
            if (!Double.isFinite(s.startTime()) || !Double.isFinite(s.endTime()) || s.startTime() < 0
                    || s.endTime() <= s.startTime() || s.endTime() > duration + .01) {
                issues.add(new Issue(number,"INVALID_BOUNDS", "Mốc nằm ngoài audio")); continue;
            }
            if (i > 0 && sentences.get(i-1).endTime() > s.startTime() + .001)
                issues.add(new Issue(number,"SENTENCE_OVERLAP", "Câu chồng lấn"));
            List<MediaWordTiming> words = s.wordTimings();
            if (words == null || words.isEmpty()) issues.add(new Issue(number,"WORD_TIMING_MISSING", "Không có mốc từ"));
            else {
                String actual=words.stream().filter(java.util.Objects::nonNull).map(MediaWordTiming::text)
                        .filter(java.util.Objects::nonNull).collect(java.util.stream.Collectors.joining(" "));
                if (!displayContent(s.transcript()).equals(displayContent(actual)))
                    issues.add(new Issue(number,"INCOMPLETE_TEXT_COVERAGE","Mốc từ không phủ đầy đủ transcript đang hiển thị"));
                double previousEnd=s.startTime();
                for (MediaWordTiming w : words) {
                    if (w == null || w.start() == null || w.end() == null || !Double.isFinite(w.start()) || !Double.isFinite(w.end())
                            || w.start() < s.startTime() - .001 || w.end() > s.endTime() + .001 || w.end() <= w.start()) {
                        issues.add(new Issue(number,"WORD_OUTSIDE_BOUNDS", w == null ? "null" : w.text()));
                    } else {
                        if(w.start()<previousEnd-.001) issues.add(new Issue(number,"WORD_TIMING_OVERLAP",w.text()));
                        previousEnd=w.end();
                    }
                }
            }
            var expressions=SpokenTextNormalizer.spans(s.transcript());
            if (expressions.isEmpty() || expressions.stream().allMatch(e->e.readings().isEmpty()))
                issues.add(new Issue(number,"NO_SPOKEN_CONTENT","Không có nội dung lời đọc được hỗ trợ để xác minh"));
            for (SpokenTextNormalizer.Span span : expressions)
                if (!span.supported()) issues.add(new Issue(number, "UNSUPPORTED_EXPRESSION", span.display()));
            if (pcm != null && pcm.length >= 320) {
                double peak=0;
                for(double t=s.startTime()+.01;t<s.endTime();t+=.02) peak=Math.max(peak,rms(pcm,t));
                if(peak<.0001) issues.add(new Issue(number,"NO_CONTENT_ENERGY","Không thấy tín hiệu đủ để xác minh nội dung câu"));
                if (s.startTime() > .02 && !quietAround(pcm, s.startTime()))
                    issues.add(new Issue(number,"ACTIVE_AUDIO_AT_START", "Điểm bắt đầu chưa nằm trong vùng nhỏ tiếng liên tục"));
                if (!quietAround(pcm, s.endTime()))
                    issues.add(new Issue(number,"ACTIVE_AUDIO_AT_END", "Điểm kết thúc chưa nằm trong vùng nhỏ tiếng liên tục"));
            }
        }
        if (sentences.isEmpty()) issues.add(new Issue(0,"EMPTY_TRANSCRIPT", "Không có câu"));
        String mediaHash;
        try { mediaHash = mediaHash(media); }
        catch (Exception ex) { mediaHash = ""; issues.add(new Issue(0,"MEDIA_HASH_UNAVAILABLE", "Không xác minh được file media")); }
        return new Report(VERSION, fingerprint(sentences), mediaHash, Instant.now().toString(),
                issues.isEmpty() ? "PASS" : "NEEDS_REVIEW", List.copyOf(issues));
    }

    /** A recheck verifies the SAVED windows against new acoustic anchors, not the corrected proposal. */
    public static Report inspectStored(List<MediaSentence> stored, Wav2Vec2Aligner.AlignmentResult aligned, float[] pcm, Path media) {
        List<String> problems = new ArrayList<>(aligned.problems());
        if (stored.size() != aligned.sentences().size()) problems.add("STORED_SENTENCE_COUNT_CHANGED");
        for (int i=0;i<Math.min(stored.size(),aligned.sentences().size());i++) {
            MediaSentence target=stored.get(i), prediction=aligned.sentences().get(i);
            int nextCue=0;
            for (MediaWordTiming word : prediction.wordTimings()==null ? List.<MediaWordTiming>of() : prediction.wordTimings()) {
                if (word.start()==null || word.end()==null) continue;
                if (word.start()<target.startTime()-.02 || word.end()>target.endTime()+.02)
                    problems.add("STORED_WINDOW_CUTS_ALIGNED_CONTENT: sentence "+(i+1)+" "+word.text());
                double coveredStart=Double.POSITIVE_INFINITY, coveredEnd=Double.NEGATIVE_INFINITY;
                // Match the displayed expression across one or several stored cues, without inventing subword times.
                String[] requested=word.text().strip().split("\\s+");
                List<MediaWordTiming> cues=target.wordTimings()==null ? List.of() : target.wordTimings();
                int matchedEnd=-1;
                for (int k=nextCue;k<cues.size() && matchedEnd<0;k++) {
                    StringBuilder text=new StringBuilder();
                    for (int j=k;j<cues.size() && j<k+requested.length+1;j++) {
                        if (!text.isEmpty()) text.append(' '); text.append(cues.get(j).text());
                        if (text.toString().equals(word.text()) && cues.get(k).start()!=null && cues.get(j).end()!=null) {
                            coveredStart=cues.get(k).start(); coveredEnd=cues.get(j).end(); matchedEnd=j+1; break;
                        }
                    }
                }
                if(matchedEnd>=0) nextCue=matchedEnd;
                if (!Double.isFinite(coveredStart) || coveredStart>word.start()+.12 || coveredEnd<word.end()-.12)
                    problems.add("STORED_WORD_TIMING_INCOMPLETE: sentence "+(i+1)+" "+word.text());
            }
        }
        return inspect(stored,pcm,media,problems);
    }

    /** Require a sustained quiet window, rather than one convenient zero crossing. */
    private static boolean quietAround(float[] pcm, double time) {
        double localPeak = 0;
        for (double t = Math.max(.01,time-.5); t < Math.min(pcm.length/(double)RATE-.01,time+.5); t += .01)
            localPeak = Math.max(localPeak, rms(pcm,t));
        if (localPeak < .0001) return true;
        double threshold = Math.min(.005623, localPeak*.035);
        return rms(pcm,time-.02) <= threshold && rms(pcm,time-.01) <= threshold
                && rms(pcm,time) <= threshold && rms(pcm,time+.01) <= threshold;
    }

    public static double rms(float[] pcm, double time) {
        int a = Math.max(0,(int)Math.round(time*RATE)-160), b = Math.min(pcm.length,a+320);
        if (b <= a) return 0;
        double sum=0; for (int i=a;i<b;i++) sum += (double)pcm[i]*pcm[i];
        return Math.sqrt(sum/(b-a));
    }

    private static String displayContent(String text) {
        if (text == null) return "";
        return java.util.Arrays.stream(text.strip().split("\\s+"))
                .filter(w -> !w.matches("[.,!?;:()\\[\\]\\\"]+"))
                .collect(java.util.stream.Collectors.joining(" "));
    }

    public static String fingerprint(List<MediaSentence> sentences) {
        try {
            MessageDigest hash = MessageDigest.getInstance("SHA-256");
            for (MediaSentence s : sentences) {
                put(hash,Integer.toString(s.orderIndex())); put(hash,s.transcript());
                put(hash,Double.toHexString(s.startTime())); put(hash,Double.toHexString(s.endTime()));
                for (MediaWordTiming w : s.wordTimings() == null ? List.<MediaWordTiming>of() : s.wordTimings()) {
                    put(hash,w.text()); put(hash,String.valueOf(w.start())); put(hash,String.valueOf(w.end()));
                }
            }
            return HexFormat.of().formatHex(hash.digest());
        } catch (Exception ex) { throw new IllegalStateException("Không tạo được fingerprint căn âm",ex); }
    }
    private static void put(MessageDigest hash,String value) {
        byte[] bytes=(value == null ? "" : value).getBytes(StandardCharsets.UTF_8);
        hash.update(ByteBuffer.allocate(4).putInt(bytes.length).array()); hash.update(bytes);
    }
    public static String mediaHash(Path path) throws Exception {
        MessageDigest hash=MessageDigest.getInstance("SHA-256");
        try (var input=Files.newInputStream(path)) { byte[] buf=new byte[65536]; int n; while((n=input.read(buf))>=0) hash.update(buf,0,n); }
        return HexFormat.of().formatHex(hash.digest());
    }
    public static String toJson(Report report) {
        try { return JSON.writeValueAsString(report); }
        catch (Exception ex) { throw new IllegalStateException("Không lưu được báo cáo căn âm", ex); }
    }
    public static Report fromJson(String json) {
        try { return json == null || json.isBlank() ? null : JSON.readValue(json,Report.class); }
        catch (Exception ex) { return null; }
    }
    /** Missing legacy reports are not retroactive certification. Caller chooses migration policy explicitly. */
    public static void requirePublishable(String json, List<MediaSentence> sentences, Path media) {
        Report report=fromJson(json);
        if (report == null || !report.passed()) throw new IllegalStateException(report == null ? "Thiếu báo cáo kiểm định căn âm" : report.summary());
        if (!fingerprint(sentences).equals(report.contentHash())) throw new IllegalStateException("Nội dung hoặc mốc câu đã đổi; cần kiểm định căn âm lại");
        try {
            if (!mediaHash(media).equals(report.mediaSha256())) throw new IllegalStateException("Audio đã đổi; cần kiểm định căn âm lại");
        } catch (IllegalStateException ex) { throw ex; }
        catch (Exception ex) { throw new IllegalStateException("Không xác minh được audio trước khi xuất bản",ex); }
    }
}
