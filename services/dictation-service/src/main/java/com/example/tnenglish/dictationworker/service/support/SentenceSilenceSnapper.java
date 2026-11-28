package com.example.tnenglish.dictationworker.service.support;

import com.example.tnenglish.mediacore.SilenceSnapper;

import java.util.List;

/** Facade uỷ quyền cho {@link SilenceSnapper} trong {@code tnenglish-media-core}. */
public final class SentenceSilenceSnapper {

    public static final double PROBE_INTO_SILENCE_SECONDS = SilenceSnapper.PROBE_INTO_SILENCE_SECONDS;
    public static final double SEARCH_SLACK_SECONDS = SilenceSnapper.SEARCH_SLACK_SECONDS;
    public static final double MAX_BOUNDARY_SILENCE_SECONDS = SilenceSnapper.MAX_BOUNDARY_SILENCE_SECONDS;
    public static final double MAX_BACK_SHIFT_SECONDS = SilenceSnapper.MAX_BACK_SHIFT_SECONDS;
    public static final double MAX_FWD_SHIFT_SECONDS = SilenceSnapper.MAX_FWD_SHIFT_SECONDS;

    private SentenceSilenceSnapper() {
    }

    public record Silence(double start, double end) {
    }

    public record Bounds(double start, double end) {
    }

    public static List<Silence> parse(String ffmpegLog) {
        return SilenceSnapper.parse(ffmpegLog).stream()
                .map(s -> new Silence(s.start(), s.end()))
                .toList();
    }

    public static List<Bounds> snap(List<Bounds> bounds, List<Silence> silences, boolean keepIntro) {
        return snap(bounds, silences, null, keepIntro);
    }

    public static List<Bounds> snap(
            List<Bounds> bounds, List<Silence> silences, float[] pcm16k, boolean keepIntro
    ) {
        List<SilenceSnapper.Bounds> inBounds = bounds == null ? List.of()
                : bounds.stream().map(b -> new SilenceSnapper.Bounds(b.start(), b.end())).toList();
        List<SilenceSnapper.Silence> inSilences = silences == null ? List.of()
                : silences.stream().map(s -> new SilenceSnapper.Silence(s.start(), s.end())).toList();
        return SilenceSnapper.snap(inBounds, inSilences, pcm16k, keepIntro).stream()
                .map(b -> new Bounds(b.start(), b.end()))
                .toList();
    }
}
