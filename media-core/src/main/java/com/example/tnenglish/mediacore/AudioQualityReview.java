package com.example.tnenglish.mediacore;

import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.security.MessageDigest;
import java.util.HexFormat;
import java.util.List;
import java.util.Set;

/**
 * Human-review policy for audio alignment reports.
 * Structural/media errors and stale reports remain hard-blocked; known uncertain alignment
 * and boundary warnings can be reviewed and explicitly approved by an administrator.
 */
public final class AudioQualityReview {
    private AudioQualityReview() {}

    private static final Set<String> REVIEWABLE_SENTENCE_CODES = Set.of(
            "ACTIVE_AUDIO_AT_START",
            "ACTIVE_AUDIO_AT_END",
            "UNSUPPORTED_EXPRESSION",
            "WORD_TIMING_MISSING",
            "INCOMPLETE_TEXT_COVERAGE",
            "NO_CONTENT_ENERGY");

    private static final String REVIEWABLE_ALIGNMENT_DETAIL_PATTERN =
            "^(JOINT_READING_SEARCH_REQUIRES_REVIEW"
                    + "|READING_SEARCH_LIMIT: .+"
                    + "|(WEAK_EXPRESSION_ALIGNMENT|DISCONTINUOUS_EXPRESSION_ALIGNMENT|UNALIGNED_EXPRESSION"
                    + "|AMBIGUOUS_SPOKEN_FORM|UNSUPPORTED_EXPRESSION|STORED_WINDOW_CUTS_ALIGNED_CONTENT"
                    + "|STORED_WORD_TIMING_INCOMPLETE): sentence [1-9][0-9]* .+"
                    + "|(LOW_ALIGNMENT_CONFIDENCE|ALIGNMENT_FALLBACK): sentences [1-9][0-9]*-[1-9][0-9]*)$";

    public record Approval(String reviewer, String reviewedAt, String note) {}
    public record State(AudioBoundaryQuality.Report report, boolean reviewable, String reportToken, Approval approval, String contentRevision) {}
    public record Request(String reportToken, List<Integer> checkedIssues, String note, Long expectedVersion, String expectedRevision) {}

    public static boolean reviewable(AudioBoundaryQuality.Report report) {
        return report != null && AudioBoundaryQuality.VERSION.equals(report.algorithm())
                && "NEEDS_REVIEW".equals(report.status()) && !report.issues().isEmpty()
                && report.issues().stream().allMatch(AudioQualityReview::reviewableIssue);
    }

    public static boolean reviewableIssue(AudioBoundaryQuality.Issue issue) {
        if (issue == null || issue.code() == null) return false;
        if (REVIEWABLE_SENTENCE_CODES.contains(issue.code())) return issue.sentence() > 0;
        return "ALIGNMENT_REVIEW".equals(issue.code()) && issue.detail() != null
                && issue.detail().matches(REVIEWABLE_ALIGNMENT_DETAIL_PATTERN);
    }

    public static String token(AudioBoundaryQuality.Report report) {
        if (report == null) return null;
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                    .digest(AudioBoundaryQuality.toJson(report).getBytes(StandardCharsets.UTF_8)));
        } catch (Exception ex) { throw new IllegalStateException("Không tạo được mã báo cáo", ex); }
    }

    /** Both human approval and publishing must verify the actual current file, not only its URL. */
    public static void requireCurrent(AudioBoundaryQuality.Report report, List<MediaSentence> sentences, Path media) {
        if (report == null || !AudioBoundaryQuality.VERSION.equals(report.algorithm()))
            throw new IllegalStateException("Thiếu báo cáo hiện hành; cần kiểm định lại");
        if (!AudioBoundaryQuality.fingerprint(sentences).equals(report.contentHash()))
            throw new IllegalStateException("Nội dung hoặc mốc câu đã đổi; cần kiểm định lại");
        try {
            if (!AudioBoundaryQuality.mediaHash(media).equals(report.mediaSha256()))
                throw new IllegalStateException("Audio đã đổi; cần kiểm định lại");
        } catch (IllegalStateException ex) { throw ex; }
        catch (Exception ex) { throw new IllegalStateException("Không đọc được audio để xác minh", ex); }
    }

    public static void requireConfirmation(AudioBoundaryQuality.Report report, String expectedToken,
                                           List<Integer> checkedIssues, String note) {
        if (!reviewable(report) || !token(report).equals(expectedToken))
            throw new IllegalStateException("Báo cáo đã đổi hoặc có lỗi không được duyệt thủ công; tải lại và kiểm định lại");
        if (checkedIssues == null || checkedIssues.size() != report.issues().size()
                || java.util.stream.IntStream.range(0, report.issues().size()).anyMatch(i -> !checkedIssues.contains(i))
                || note == null || note.strip().length() < 10 || note.strip().length() > 1000)
            throw new IllegalStateException("Cần xác nhận từng cảnh báo và ghi chú từ 10 đến 1000 ký tự");
    }
}
