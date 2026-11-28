package com.example.tnenglish.dictationworker.service.support;

import ai.onnxruntime.OrtException;
import com.example.tnenglish.dictationworker.service.support.SentenceSilenceSnapper.Silence;
import com.example.tnenglish.mediacore.SileroVadEngine;

import java.util.List;

/** Facade uỷ quyền cho {@link SileroVadEngine} trong {@code tnenglish-media-core}. */
public final class SileroVadDetector {

    public static final float SPEECH_THRESHOLD = SileroVadEngine.SPEECH_THRESHOLD;
    public static final float SPEECH_END_THRESHOLD = SileroVadEngine.SPEECH_END_THRESHOLD;
    public static final double MIN_SILENCE_SECONDS = SileroVadEngine.MIN_SILENCE_SECONDS;
    public static final int SAMPLE_RATE = SileroVadEngine.SAMPLE_RATE;

    private SileroVadDetector() {
    }

    public static List<Silence> detect(float[] samples) throws OrtException {
        return SileroVadEngine.detect(samples).stream()
                .map(s -> new Silence(s.start(), s.end()))
                .toList();
    }
}
