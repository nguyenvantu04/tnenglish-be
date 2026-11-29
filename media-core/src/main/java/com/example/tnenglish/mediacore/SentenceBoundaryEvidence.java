package com.example.tnenglish.mediacore;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

/** Conservative, target-only preview refinement. Quiet + VAD are screening evidence, not
 * phonetic ground truth. Never clip anchors, borrow another sentence's speech, or invent a
 * boundary when sustained independent evidence is absent. Import/recheck policies are unchanged.
 */
public final class SentenceBoundaryEvidence {
    private static final int RATE = 16000;
    private static final int FRAME = 320; // 20 ms, centered; 10 ms hop.
    private static final int HOP = 160;
    private static final double START_SEARCH = .50;
    private static final double END_SEARCH = .65;
    private static final double MIN_QUIET = .07;
    private static final double CUT_CLEARANCE = .025;
    private SentenceBoundaryEvidence() {}

    public record Refinement(MediaSentence sentence, String startEvidence, String endEvidence,
                             List<String> problems) {}
    private record Quiet(double start, double end) {}
    private record Edge(double time, String evidence) {}

    public static Refinement refine(List<MediaSentence> stored, int index, MediaSentence anchors, float[] pcm) {
        List<String> problems = new ArrayList<>();
        if (pcm == null || pcm.length < FRAME * 4 || anchors == null ||
                !Double.isFinite(anchors.startTime()) || !Double.isFinite(anchors.endTime()) ||
                anchors.startTime() < 0 || anchors.endTime() <= anchors.startTime())
            return unresolved(anchors, "SENTENCE_BOUNDARY_UNVERIFIED");
        double duration = pcm.length / (double) RATE;
        double lower = index == 0 ? 0 : stored.get(index - 1).endTime();
        double upper = index + 1 == stored.size() ? duration : stored.get(index + 1).startTime();
        if (!Double.isFinite(lower) || !Double.isFinite(upper) || lower < 0 || upper > duration ||
                anchors.startTime() < lower || anchors.endTime() > upper ||
                anchors.endTime() <= anchors.startTime())
            return unresolved(anchors, "SENTENCE_OVERLAP");

        // VAD only on the bounded neighborhood, never the whole recording on each click.
        int offset = Math.max(0, (int) Math.floor((anchors.startTime() - .85) * RATE));
        int limit = Math.min(pcm.length, (int) Math.ceil((anchors.endTime() + 1.0) * RATE));
        float[] local = Arrays.copyOfRange(pcm, offset, limit);
        for (float sample : local) if (!Float.isFinite(sample))
            return unresolved(anchors, "SENTENCE_BOUNDARY_UNVERIFIED");
        var detection = SileroVadEngine.detectChecked(local);
        if (!detection.problems().isEmpty()) return unresolved(anchors, "SENTENCE_VAD_UNAVAILABLE");
        double origin = offset / (double) RATE;
        // A VAD result describing the entire candidate as silence is not valid evidence.
        if (!hasSpeech(detection.silences(), anchors.startTime() - origin, anchors.endTime() - origin))
            return unresolved(anchors, "SENTENCE_SPEECH_UNVERIFIED");

        MediaSentence original = stored.get(index);
        Edge start = edge(pcm, detection.silences(), origin, anchors.startTime(), original.startTime(),
                Math.max(lower, anchors.startTime() - START_SEARCH), anchors.startTime(), true, duration);
        Edge end = edge(pcm, detection.silences(), origin, anchors.endTime(), original.endTime(),
                anchors.endTime(), Math.min(upper, anchors.endTime() + END_SEARCH), false, duration);
        if (start == null) problems.add("SENTENCE_START_UNVERIFIED");
        if (end == null) problems.add("SENTENCE_END_UNVERIFIED");
        // Keep raw anchors visible for comparison when one edge cannot be supported, but callers
        // must mark the proposal inapplicable. Do not silently retain old unsupported bounds.
        return new Refinement(new MediaSentence(anchors.orderIndex(), start == null ? anchors.startTime() : start.time(),
                end == null ? anchors.endTime() : end.time(), anchors.transcript(), anchors.wordTimings()),
                start == null ? "UNRESOLVED" : start.evidence(), end == null ? "UNRESOLVED" : end.evidence(),
                List.copyOf(problems));
    }

    private static Refinement unresolved(MediaSentence anchors, String code) {
        return new Refinement(anchors, "UNRESOLVED", "UNRESOLVED", List.of(code));
    }

    private static Edge edge(float[] pcm, List<SilenceSnapper.Silence> silences, double origin,
                             double anchor, double original, double from, double to, boolean start, double duration) {
        // File endpoints only qualify when the acoustic anchor itself reaches that endpoint.
        if (start && anchor <= .02 && from == 0) return new Edge(0, "AUDIO_EDGE");
        if (!start && duration - anchor <= .02 && to == duration) return new Edge(duration, "AUDIO_EDGE");
        List<Quiet> runs = quietRuns(pcm, silences, origin, from, to);
        // Nearest outward supported run, not the longest/deepest pause inside another sentence.
        for (int n = 0; n < runs.size(); n++) {
            Quiet run = runs.get(start ? runs.size() - 1 - n : n);
            double a = run.start() + CUT_CLEARANCE, b = run.end() - CUT_CLEARANCE;
            if (b < a) continue;
            if (Double.isFinite(original) && original >= a && original <= b &&
                    (start ? original <= anchor : original >= anchor))
                return new Edge(original, "ORIGINAL_QUIET");
            return new Edge(round(start ? b : a), "PCM_VAD_QUIET");
        }
        return null;
    }

    private static List<Quiet> quietRuns(float[] pcm, List<SilenceSnapper.Silence> silences,
                                         double origin, double from, double to) {
        List<Quiet> out = new ArrayList<>();
        if (to - from < MIN_QUIET) return out;
        double peak = 0;
        for (double t = Math.max(.01, from - .35); t <= Math.min(pcm.length / (double) RATE - .01, to + .35); t += .01)
            peak = Math.max(peak, AudioBoundaryQuality.rms(pcm, t));
        if (peak < .0001) return out;
        // Absolute AND local-relative evidence: a music valley alone is insufficient. VAD must
        // independently describe these frames as non-speech. No fixed padding is applied.
        double threshold = Math.min(.005623, peak * .035);
        int first = Math.max(FRAME / 2, (int) Math.ceil((from * RATE + FRAME / 2.0) / HOP) * HOP);
        int last = Math.min(pcm.length - FRAME / 2, (int) Math.floor((to * RATE - FRAME / 2.0) / HOP) * HOP);
        int run = -1;
        for (int center = first; center <= last + HOP; center += HOP) {
            double t = center / (double) RATE;
            boolean quiet = center <= last && AudioBoundaryQuality.rms(pcm, t) <= threshold &&
                    nonSpeech(silences, t - origin - .01, t - origin + .01);
            if (quiet && run < 0) run = center;
            if (!quiet && run >= 0) {
                // Only frame centers supported on BOTH sides are eligible; don't claim precision
                // beyond the actual inspected frames or cross a saved neighbor fence by rounding.
                double a = run / (double) RATE, b = (center - HOP) / (double) RATE;
                if (b - a >= MIN_QUIET - .000001) out.add(new Quiet(a, b));
                run = -1;
            }
        }
        return out;
    }

    private static boolean nonSpeech(List<SilenceSnapper.Silence> silences, double start, double end) {
        return silences.stream().anyMatch(s -> s.start() <= start && s.end() >= end);
    }

    private static boolean hasSpeech(List<SilenceSnapper.Silence> silences, double start, double end) {
        double silent = 0;
        for (var s : silences) silent += Math.max(0, Math.min(end, s.end()) - Math.max(start, s.start()));
        return end - start - silent >= .08;
    }

    private static double round(double time) { return Math.round(time * 1000d) / 1000d; }
}
