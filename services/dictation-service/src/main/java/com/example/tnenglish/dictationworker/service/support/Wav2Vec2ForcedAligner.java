package com.example.tnenglish.dictationworker.service.support;

import com.example.tnenglish.dictationworker.rabbitmq.message.DictationSentencePayload;
import com.example.tnenglish.dictationworker.rabbitmq.message.DictationWordTiming;
import com.example.tnenglish.mediacore.MediaSentence;
import com.example.tnenglish.mediacore.MediaWordTiming;
import com.example.tnenglish.mediacore.Wav2Vec2Aligner;

import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;

/** Facade uỷ quyền cho {@link Wav2Vec2Aligner} trong {@code tnenglish-media-core}. */
public final class Wav2Vec2ForcedAligner implements AutoCloseable {

    private final Wav2Vec2Aligner delegate;

    public Wav2Vec2ForcedAligner(Path modelPath, boolean enabled, boolean autoDownload) {
        this.delegate = new Wav2Vec2Aligner(modelPath, enabled, autoDownload);
    }

    public List<DictationSentencePayload> align(List<DictationSentencePayload> sentences, float[] pcm16k, boolean keepIntro) {
        return alignDetailed(sentences, pcm16k, keepIntro).sentences();
    }

    public record AlignmentResult(List<DictationSentencePayload> sentences, List<String> problems) {}

    public AlignmentResult alignDetailed(List<DictationSentencePayload> sentences, float[] pcm16k, boolean keepIntro) {
        if (sentences == null || sentences.isEmpty()) return new AlignmentResult(List.of(), List.of("EMPTY_TRANSCRIPT"));
        List<MediaSentence> input = new ArrayList<>(sentences.size());
        for (DictationSentencePayload p : sentences) {
            List<MediaWordTiming> wts = p.wordTimings() == null ? List.of()
                    : p.wordTimings().stream()
                    .map(w -> new MediaWordTiming(w.text(), w.start(), w.end()))
                    .toList();
            input.add(new MediaSentence(
                    p.orderIndex() == null ? 0 : p.orderIndex(),
                    p.startTime() == null ? 0.0 : p.startTime(),
                    p.endTime() == null ? 0.0 : p.endTime(),
                    p.transcript(),
                    wts));
        }
        Wav2Vec2Aligner.AlignmentResult detail = delegate.alignDetailed(input, pcm16k, keepIntro);
        List<MediaSentence> aligned = detail.sentences();
        List<DictationSentencePayload> out = new ArrayList<>(aligned.size());
        for (int i = 0; i < aligned.size(); i++) {
            MediaSentence m = aligned.get(i);
            String audioUrl = i < sentences.size() ? sentences.get(i).audioUrl() : null;
            List<DictationWordTiming> wts = m.wordTimings() == null ? List.of()
                    : m.wordTimings().stream()
                    .map(w -> new DictationWordTiming(w.text(), w.start(), w.end()))
                    .toList();
            out.add(new DictationSentencePayload(m.orderIndex(), m.startTime(), m.endTime(), audioUrl, m.transcript(), wts));
        }
        return new AlignmentResult(out, detail.problems());
    }

    public Wav2Vec2Aligner.AlignmentResult alignSentenceDetailed(List<MediaSentence> sentences, int index, float[] pcm16k) {
        return delegate.alignSentenceDetailed(sentences, index, pcm16k);
    }

    @Override
    public void close() {
        delegate.close();
    }
}
