package com.example.tnenglish.dictationworker.service.support;

import com.example.tnenglish.mediacore.SentenceAligner;

import java.util.List;

/** Facade uỷ quyền cho {@link SentenceAligner} trong {@code tnenglish-media-core}. */
public final class SentenceBoundaryRefiner {

    public static final double MAX_PAD_BEFORE_SECONDS = SentenceAligner.MAX_PAD_BEFORE_SECONDS;
    public static final double MAX_PAD_AFTER_SECONDS = SentenceAligner.MAX_PAD_AFTER_SECONDS;

    private SentenceBoundaryRefiner() {
    }

    public record WordTiming(String text, double start, double end) {
    }

    public record Bounds(double start, double end, int wordCount) {
    }

    public record Result(
            List<Bounds> bounds,
            List<List<WordTiming>> wordTimingsPerSentence,
            int assigned,
            int totalWords,
            int overlapPairs
    ) {
        public int sentencesWithoutWords() {
            int n = 0;
            for (Bounds b : bounds) {
                if (b.wordCount() == 0) n++;
            }
            return n;
        }
    }

    public static Result refine(
            List<String> transcripts,
            List<WordTiming> words,
            List<Double> fallbackStarts,
            List<Double> fallbackEnds,
            boolean keepIntro
    ) {
        List<SentenceAligner.WordTiming> coreWords = words == null ? List.of()
                : words.stream().map(w -> new SentenceAligner.WordTiming(w.text(), w.start(), w.end())).toList();
        SentenceAligner.Result res = SentenceAligner.refine(
                transcripts, coreWords, fallbackStarts, fallbackEnds, keepIntro);
        List<Bounds> bounds = res.bounds().stream()
                .map(b -> new Bounds(b.start(), b.end(), b.wordCount()))
                .toList();
        List<List<WordTiming>> perSentence = res.wordTimingsPerSentence().stream()
                .map(list -> list.stream().map(w -> new WordTiming(w.text(), w.start(), w.end())).toList())
                .toList();
        return new Result(bounds, perSentence, res.assigned(), res.totalWords(), res.overlapPairs());
    }

    public static int countOverlaps(List<Bounds> bounds) {
        List<SentenceAligner.Bounds> coreBounds = bounds.stream()
                .map(b -> new SentenceAligner.Bounds(b.start(), b.end(), b.wordCount()))
                .toList();
        return SentenceAligner.countOverlaps(coreBounds);
    }

    public static double adaptivePadBefore(double previousEnd, double start, double wanted) {
        return SentenceAligner.adaptivePadBefore(previousEnd, start, wanted);
    }

    public static double adaptivePadAfter(double end, double nextStart, double wanted) {
        return SentenceAligner.adaptivePadAfter(end, nextStart, wanted);
    }
}
