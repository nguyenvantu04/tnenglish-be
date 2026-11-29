package com.example.tnenglish.mediacore;

import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;

/** Đề xuất chỉ đọc, không phải báo cáo kiểm định/xác nhận xuất bản cho toàn bài. */
public final class SentenceAlignmentPreview {
    private SentenceAlignmentPreview() {}

    public record Request(Long expectedVersion, String expectedRevision) {}
    public static final String METHOD = "sentence-evidence-v2";
    public record Evidence(String algorithm, String decision, Double maximumWordDriftSeconds,
                           String startBoundary, String endBoundary) {}
    public record Result(int sentence, MediaSentence original, MediaSentence proposed,
                         List<AudioBoundaryQuality.Issue> issues, boolean applicable,
                         String contentHash, String mediaSha256, Evidence evidence) {}

    public static Result create(List<MediaSentence> stored, int index, float[] pcm, Path media,
                                Wav2Vec2Aligner.AlignmentResult alignment) throws java.io.IOException {
        MediaSentence original = stored.get(index);
        if (alignment == null || alignment.sentences().size() != 1)
            throw new IllegalStateException("Chưa có kết quả căn âm cho đúng một câu");
        MediaSentence anchors = alignment.sentences().getFirst();
        var refinement = SentenceBoundaryEvidence.refine(stored, index, anchors, pcm);
        MediaSentence candidate = refinement.sentence();
        double duration = pcm == null ? 0 : pcm.length / (double) Wav2Vec2Aligner.SAMPLE_RATE;
        // Không cho đề xuất một câu lấn vào cửa sổ đã lưu của câu khác.
        double lower = index == 0 ? 0 : stored.get(index - 1).endTime();
        double upper = index + 1 == stored.size() ? duration : stored.get(index + 1).startTime();
        List<AudioBoundaryQuality.Issue> issues = new ArrayList<>();
        // Every unresolved alignment diagnostic abstains in sentence preview. Whole-report
        // listening approval eligibility is deliberately NOT relaxed or rewritten here.
        boolean stable = alignment.sentenceStability() != null &&
                Double.isFinite(alignment.sentenceStability().maximumWordDriftSeconds()) &&
                alignment.sentenceStability().maximumWordDriftSeconds() <= .08;
        if (!stable) issues.add(new AudioBoundaryQuality.Issue(index + 1, "SENTENCE_ALIGNMENT_UNSTABLE",
                "Hai ngữ cảnh chưa xác nhận được vị trí từng từ ổn định"));
        for (String problem : refinement.problems()) issues.add(new AudioBoundaryQuality.Issue(index + 1, problem,
                "Chưa đủ bằng chứng độc lập để đặt biên câu; nghe và chỉnh thủ công"));
        boolean valid = Double.isFinite(lower) && Double.isFinite(upper)
                && candidate.startTime() >= lower && candidate.endTime() <= upper
                && candidate.endTime() > candidate.startTime() && candidate.endTime() <= duration;
        if (!valid) issues.add(new AudioBoundaryQuality.Issue(index + 1, "SENTENCE_OVERLAP",
                "Đề xuất vượt mốc câu kề bên hoặc audio; cần chỉnh thủ công, không tự cắt lời đọc"));
        // Kiểm tra duy nhất câu đề xuất; chuyển số thứ tự cục bộ về câu thực trong bài.
        var report = AudioBoundaryQuality.inspect(List.of(candidate), pcm, media, alignment.problems());
        for (var issue : report.issues()) issues.add(new AudioBoundaryQuality.Issue(
                issue.sentence() > 0 ? index + 1 : 0, issue.code(), issue.detail()));
        boolean safe = stable && valid && issues.isEmpty();
        boolean unchanged = candidate.startTime() == original.startTime() && candidate.endTime() == original.endTime();
        Evidence evidence = new Evidence(METHOD, !safe ? "ABSTAIN" : unchanged ? "KEEP_CURRENT" : "PROPOSE",
                alignment.sentenceStability() == null ? null : alignment.sentenceStability().maximumWordDriftSeconds(),
                refinement.startEvidence(), refinement.endEvidence());
        return new Result(index + 1, original, candidate, List.copyOf(issues), safe,
                AudioBoundaryQuality.fingerprint(stored), report.mediaSha256(), evidence);
    }
}
