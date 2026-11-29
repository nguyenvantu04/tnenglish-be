package com.example.tnenglish.mediacore;

import ai.onnxruntime.OnnxTensor;
import ai.onnxruntime.OrtEnvironment;
import ai.onnxruntime.OrtException;
import ai.onnxruntime.OrtSession;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.io.IOException;
import java.io.InputStream;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.FloatBuffer;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.time.Duration;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.Map;

/**
 * Căn chỉnh cưỡng bức ở mức âm vị/ký tự (CTC Forced Alignment) chạy trực tiếp trong JVM
 * bằng model ONNX {@code wav2vec2-base-960h} (INT8 quantized, ~91 MB, 16 kHz mono).
 *
 * <p><b>Vì sao cần (Mức 2):</b> mốc {@code words[]} do Groq Whisper trả về chỉ là ước lượng
 * attention nên thường sớm/muộn 100–400 ms so với sóng âm thật, đặc biệt ở phụ âm cuối câu
 * (khiến âm đuôi câu trước bị cắt hoặc lọt sang đầu câu sau). {@code wav2vec2-base-960h}
 * dự đoán xác suất từng ký tự tại MỖI khung 20 ms trên sóng âm thật; chạy Viterbi CTC forced
 * alignment theo transcript cho ra neo ký tự/từ, KHÔNG phải chứng nhận biên âm vị.
 * Độ phân giải khung không đồng nghĩa độ chính xác biên; đề xuất riêng cần thêm bằng chứng.
 *
 * <p><b>Contract model (đã kiểm chứng trên {@code Xenova/wav2vec2-base-960h}):</b>
 * <pre>
 *   input_values : FLOAT [1, N]      — PCM 16 kHz mono, chuẩn hoá zero-mean unit-variance
 *   logits       : FLOAT [1, T, 32]  — log-prob/logit 32 ký tự CTC (~20 ms/khung)
 * </pre>
 */
public final class Wav2Vec2Aligner implements AutoCloseable {

    private static final Logger log = LoggerFactory.getLogger(Wav2Vec2Aligner.class);

    public static final int SAMPLE_RATE = 16000;
    public static final String DEFAULT_MODEL_URL =
            "https://huggingface.co/Xenova/wav2vec2-base-960h/resolve/main/onnx/model_quantized.onnx";

    private static final int BLANK_ID = 0;       // <pad>
    private static final int WORD_DELIM_ID = 4;  // |
    private static final int VOCAB_SIZE = 32;

    /** Giới hạn mỗi khối suy luận để attention O(T^2) luôn nhanh (~0.5–1.5 s/khối trên CPU). */
    private static final double MAX_CHUNK_SPAN_SECONDS = 22.0;
    private static final double MAX_GAP_IN_CHUNK_SECONDS = 3.0;
    private static final int MAX_SENTENCES_PER_CHUNK = 12;
    private static final int MAX_TOKENS_PER_CHUNK = 420;
    private static final double WINDOW_MARGIN_SECONDS = 0.8;
    private static final double FENCE_MARGIN_SECONDS = 0.45;
    private static final int FENCE_WORD_COUNT = 3;
    private static final int MAX_INTRA_WORD_GAP_FRAMES = 12; // ~240 ms: không thể im lặng > 240 ms giữa 2 chữ cái trong 1 từ
    private static final double PREV_CHUNK_GUARD_SECONDS = 0.05;
    private static final double MAX_SINGLE_WINDOW_SECONDS = 35.0;
    private static final double MIN_ALIGNED_WORD_RATIO = 0.70;
    private static final double MIN_MEAN_TOKEN_LOG_PROB = -12.0;
    private static final int MAX_READING_COMPARISONS = 32;
    private static final double MIN_READING_MARGIN_PER_FRAME = 0.008;
    private static final double MIN_SENTENCE_DURATION_SECONDS = 0.10;
    private static final long MIN_MODEL_BYTES = 10L * 1024 * 1024;

    private static final int[] CHAR_TO_ID = new int[128];
    static {
        Arrays.fill(CHAR_TO_ID, -1);
        CHAR_TO_ID['|'] = 4;
        CHAR_TO_ID['E'] = 5;
        CHAR_TO_ID['T'] = 6;
        CHAR_TO_ID['A'] = 7;
        CHAR_TO_ID['O'] = 8;
        CHAR_TO_ID['N'] = 9;
        CHAR_TO_ID['I'] = 10;
        CHAR_TO_ID['H'] = 11;
        CHAR_TO_ID['S'] = 12;
        CHAR_TO_ID['R'] = 13;
        CHAR_TO_ID['D'] = 14;
        CHAR_TO_ID['L'] = 15;
        CHAR_TO_ID['U'] = 16;
        CHAR_TO_ID['M'] = 17;
        CHAR_TO_ID['W'] = 18;
        CHAR_TO_ID['C'] = 19;
        CHAR_TO_ID['F'] = 20;
        CHAR_TO_ID['G'] = 21;
        CHAR_TO_ID['Y'] = 22;
        CHAR_TO_ID['P'] = 23;
        CHAR_TO_ID['B'] = 24;
        CHAR_TO_ID['V'] = 25;
        CHAR_TO_ID['K'] = 26;
        CHAR_TO_ID['\''] = 27;
        CHAR_TO_ID['X'] = 28;
        CHAR_TO_ID['J'] = 29;
        CHAR_TO_ID['Q'] = 30;
        CHAR_TO_ID['Z'] = 31;
    }

    private static final String[] ONES = {
            "ZERO", "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE",
            "TEN", "ELEVEN", "TWELVE", "THIRTEEN", "FOURTEEN", "FIFTEEN", "SIXTEEN",
            "SEVENTEEN", "EIGHTEEN", "NINETEEN"
    };
    private static final String[] TENS = {
            "", "", "TWENTY", "THIRTY", "FORTY", "FIFTY", "SIXTY", "SEVENTY", "EIGHTY", "NINETY"
    };

    private static volatile OrtEnvironment sharedEnvironment;

    private final Path modelPath;
    private final boolean enabled;
    private final boolean autoDownload;
    private final String modelUrl;

    private final Object sessionLock = new Object();
    private volatile OrtSession session;
    private volatile OrtSession.SessionOptions sessionOptions;
    private volatile boolean permanentlyUnavailable;
    private volatile Path resolvedModelPath;

    public Wav2Vec2Aligner(Path modelPath, boolean enabled, boolean autoDownload) {
        this(modelPath, enabled, autoDownload, DEFAULT_MODEL_URL);
    }

    public Wav2Vec2Aligner(Path modelPath, boolean enabled, boolean autoDownload, String modelUrl) {
        this.modelPath = modelPath == null ? null : modelPath.toAbsolutePath().normalize();
        this.enabled = enabled;
        this.autoDownload = autoDownload;
        this.modelUrl = (modelUrl == null || modelUrl.isBlank()) ? DEFAULT_MODEL_URL : modelUrl;
    }

    /** CTC provides token anchors, NOT complete phonetic boundaries. Detailed results carry
     * unresolved expressions/fallbacks so downstream acoustic QA cannot mistake them for success. */
    public List<MediaSentence> align(List<MediaSentence> sentences, float[] pcm16k, boolean keepIntro) {
        return alignDetailed(sentences, pcm16k, keepIntro).sentences();
    }

    /** Stability is a consistency screen, not a calibrated probability of correct timing. */
    public record SentenceStability(double maximumWordDriftSeconds) {}
    public record AlignmentResult(List<MediaSentence> sentences, List<String> problems,
                                  SentenceStability sentenceStability) {
        public AlignmentResult(List<MediaSentence> sentences, List<String> problems) {
            this(sentences, problems, null);
        }
    }

    /** Fallback remains editable, but is NEVER evidence of a successful acoustic alignment. */
    public AlignmentResult alignDetailed(List<MediaSentence> sentences, float[] pcm16k, boolean keepIntro) {
        if (sentences == null || sentences.isEmpty()) return new AlignmentResult(List.of(), List.of("EMPTY_TRANSCRIPT"));
        if (!enabled || pcm16k == null || pcm16k.length < SAMPLE_RATE / 4) {
            return new AlignmentResult(sentences, List.of("ALIGNMENT_UNAVAILABLE"));
        }
        OrtSession activeSession = getOrInitSession();
        if (activeSession == null) return new AlignmentResult(sentences, List.of("ALIGNMENT_MODEL_UNAVAILABLE"));
        List<String> problems = new ArrayList<>();

        double audioDuration = (double) pcm16k.length / SAMPLE_RATE;
        List<int[]> chunks = partitionChunks(sentences);
        List<MediaSentence> output = new ArrayList<>(sentences);

        double prevChunkAlignedEnd = 0.0;
        int alignedSentences = 0;
        int alignedWords = 0;
        long startedAt = System.currentTimeMillis();

        for (int[] range : chunks) {
            int startIdx = range[0];
            int endIdx = range[1]; // exclusive
            ChunkResult chunkResult = alignChunk(
                    activeSession, output, startIdx, endIdx, pcm16k, audioDuration, prevChunkAlignedEnd, keepIntro);
            if (chunkResult != null) {
                for (int i = startIdx; i < endIdx; i++) {
                    output.set(i, chunkResult.sentences().get(i - startIdx));
                }
                alignedSentences += (endIdx - startIdx);
                alignedWords += chunkResult.alignedWordCount();
                problems.addAll(chunkResult.problems());
                prevChunkAlignedEnd = Math.max(prevChunkAlignedEnd, chunkResult.lastWordEnd());
            } else {
                problems.add("ALIGNMENT_FALLBACK: sentences " + (startIdx + 1) + "-" + endIdx);
                double fallbackEnd = safeDouble(output.get(endIdx - 1).endTime(), prevChunkAlignedEnd);
                prevChunkAlignedEnd = Math.max(prevChunkAlignedEnd, fallbackEnd);
            }
        }

        enforceMonotonicBoundaries(output, keepIntro);
        long elapsedMs = System.currentTimeMillis() - startedAt;
        log.info("Wav2Vec2 forced alignment: {}/{} câu, {} từ trong {} ms ({} khối)",
                alignedSentences, sentences.size(), alignedWords, elapsedMs, chunks.size());
        return new AlignmentResult(List.copyOf(output), List.copyOf(problems));
    }

    /** Hai ngữ cảnh độc lập cho cùng câu đích, không sửa câu kề bên/import/kiểm định toàn bài.
     * Đối chiếu từng biểu thức: không lấy trung bình để che giấu hai kết quả bất đồng. */
    public AlignmentResult alignSentenceDetailed(List<MediaSentence> sentences, int index, float[] pcm16k) {
        if (sentences == null || index < 0 || index >= sentences.size())
            throw new IllegalArgumentException("Không tìm thấy câu cần căn âm");
        MediaSentence target = sentences.get(index);
        if (!Double.isFinite(target.startTime()) || !Double.isFinite(target.endTime())
                || target.startTime() < 0 || target.endTime() <= target.startTime()
                || target.endTime() - target.startTime() > 30)
            throw new IllegalArgumentException("Câu phải có mốc hợp lệ và dài tối đa 30 giây để căn âm riêng");
        if (estimateTokens(target.transcript()) > MAX_TOKENS_PER_CHUNK)
            return new AlignmentResult(List.of(target), List.of("SENTENCE_STABILITY_UNVERIFIED"));
        if (!enabled || pcm16k == null || pcm16k.length < SAMPLE_RATE / 4)
            return new AlignmentResult(List.of(target), List.of("ALIGNMENT_UNAVAILABLE"));
        OrtSession active = getOrInitSession();
        if (active == null)
            return new AlignmentResult(List.of(target), List.of("ALIGNMENT_MODEL_UNAVAILABLE"));
        double duration = pcm16k.length / (double) SAMPLE_RATE;
        ChunkResult first = alignChunk(active, sentences, index, index + 1, pcm16k,
                duration, 0, false, FENCE_WORD_COUNT, 0);
        ChunkResult second = alignChunk(active, sentences, index, index + 1, pcm16k,
                duration, 0, false, FENCE_WORD_COUNT + 2, 0.16);
        if (first == null || second == null)
            return new AlignmentResult(List.of(target), List.of("SENTENCE_STABILITY_UNVERIFIED"));
        List<String> problems = new ArrayList<>(first.problems());
        for (String problem : second.problems()) if (!problems.contains(problem)) problems.add(problem);
        MediaSentence a = first.sentences().getFirst(), b = second.sentences().getFirst();
        List<MediaWordTiming> aw = a.wordTimings(), bw = b.wordTimings();
        if (aw == null || bw == null || aw.isEmpty() || aw.size() != bw.size()) {
            problems.add("SENTENCE_STABILITY_UNVERIFIED");
            return new AlignmentResult(List.of(a), List.copyOf(problems));
        }
        double drift = 0;
        List<MediaWordTiming> union = new ArrayList<>();
        for (int i = 0; i < aw.size(); i++) {
            MediaWordTiming left = aw.get(i), right = bw.get(i);
            if (!validWord(left) || !validWord(right) || !java.util.Objects.equals(left.text(), right.text())) {
                problems.add("SENTENCE_STABILITY_UNVERIFIED");
                return new AlignmentResult(List.of(a), List.copyOf(problems));
            }
            drift = Math.max(drift, Math.max(Math.abs(left.start() - right.start()), Math.abs(left.end() - right.end())));
            // Bao cả hai neo, không cắt bớt âm chỉ vì một lần suy luận cho biên ngắn hơn.
            union.add(new MediaWordTiming(left.text(), Math.min(left.start(), right.start()), Math.max(left.end(), right.end())));
        }
        if (drift > 0.08) problems.add("SENTENCE_ALIGNMENT_UNSTABLE");
        MediaSentence combined = new MediaSentence(target.orderIndex(), union.getFirst().start(),
                union.getLast().end(), target.transcript(), List.copyOf(union));
        return new AlignmentResult(List.of(combined), List.copyOf(problems), new SentenceStability(drift));
    }

    private static boolean validWord(MediaWordTiming word) {
        return word != null && word.start() != null && word.end() != null &&
                Double.isFinite(word.start()) && Double.isFinite(word.end()) && word.start() >= 0 && word.end() > word.start();
    }

    private ChunkResult alignChunk(OrtSession session, List<MediaSentence> sentences, int start, int end,
                                   float[] pcm, double duration, double previousEnd, boolean keepIntro) {
        return alignChunk(session, sentences, start, end, pcm, duration, previousEnd, keepIntro, FENCE_WORD_COUNT, 0);
    }

    private ChunkResult alignChunk(
            OrtSession activeSession,
            List<MediaSentence> allSentences,
            int startIdx,
            int endIdx,
            float[] pcm16k,
            double audioDuration,
            double prevChunkAlignedEnd,
            boolean keepIntro,
            int fenceWordCount,
            double extraMargin
    ) {
        List<WordSpan> wordSpans = new ArrayList<>();
        List<Integer> tokenList = new ArrayList<>();
        List<Expression> expressions = new ArrayList<>();
        List<String> problems = new ArrayList<>();

        // Hàng rào trái (lookbehind fence): mượn tối đa 3 từ cuối của câu trước khối để
        // hấp thụ năng lượng âm đuôi câu trước, ngăn từ đầu của khối nhảy lùi sang câu trước.
        Double leftFenceStart = null;
        if (startIdx > 0) {
            MediaSentence prevSentence = allSentences.get(startIdx - 1);
            List<String> prevTail = tailWords(prevSentence.transcript(), fenceWordCount);
            if (!prevTail.isEmpty()) {
                leftFenceStart = tailWordsStart(prevSentence, prevTail.size());
                addExpressions(expressions, -1, String.join(" ", prevTail), problems);
            }
        }

        // Các từ mục tiêu của khối [startIdx, endIdx).
        for (int si = startIdx; si < endIdx; si++) {
            String transcript = allSentences.get(si).transcript();
            if (transcript == null || transcript.isBlank()) {
                continue;
            }
            addExpressions(expressions, si, transcript, problems);
        }
        if (expressions.isEmpty()) return null;

        // Hàng rào phải (lookahead fence): mượn tối đa 3 từ đầu của câu ngay sau khối để
        // CTC đặt đúng các từ đó vào vị trí câu sau — triệt tiêu lỗi chữ cái cuối của khối
        // ("s", "e", "h"...) bị kéo dài 1–2 s băng qua khoảng lặng để dính vào câu kế tiếp.
        Double rightFenceEnd = null;
        if (endIdx < allSentences.size()) {
            MediaSentence nextSentence = allSentences.get(endIdx);
            List<String> nextHead = headWords(nextSentence.transcript(), fenceWordCount);
            if (!nextHead.isEmpty()) {
                rightFenceEnd = headWordsEnd(nextSentence, nextHead.size());
                addExpressions(expressions, -2, String.join(" ", nextHead), problems);
            }
        }

        double coarseStart = safeDouble(allSentences.get(startIdx).startTime(), 0.0);
        double coarseEnd = safeDouble(allSentences.get(endIdx - 1).endTime(), coarseStart + 1.0);
        // Với câu đầu có intro (start = 0), vẫn giữ cửa sổ từ mốc từ đầu tiên trừ margin để
        // không phải chạy wav2vec2 qua đoạn nhạc intro dài.
        if (startIdx == 0 && coarseStart == 0.0) {
            Double firstWordStart = firstWordTimingStart(allSentences.get(0));
            if (firstWordStart != null && firstWordStart > 2.0) {
                coarseStart = firstWordStart;
            }
        }

        double winStart;
        if (leftFenceStart != null) {
            winStart = Math.max(0.0, Math.min(coarseStart, leftFenceStart) - FENCE_MARGIN_SECONDS);
        } else {
            winStart = Math.max(0.0, coarseStart - WINDOW_MARGIN_SECONDS);
            if (startIdx > 0 && prevChunkAlignedEnd > 0.0) {
                winStart = Math.max(winStart, Math.max(0.0, prevChunkAlignedEnd - PREV_CHUNK_GUARD_SECONDS));
            }
        }

        double winEnd;
        if (rightFenceEnd != null) {
            winEnd = Math.min(audioDuration, Math.max(coarseEnd, rightFenceEnd) + FENCE_MARGIN_SECONDS);
        } else {
            winEnd = Math.min(audioDuration, coarseEnd + WINDOW_MARGIN_SECONDS);
        }
        winStart = Math.max(0, winStart - extraMargin);
        winEnd = Math.min(audioDuration, winEnd + extraMargin);
        if (winEnd - winStart > MAX_SINGLE_WINDOW_SECONDS) {
            if (fenceWordCount != FENCE_WORD_COUNT || extraMargin > 0)
                return null; // Không âm thầm cắt mất ngữ cảnh trong phép đối chiếu ổn định.
            winEnd = Math.min(audioDuration, winStart + MAX_SINGLE_WINDOW_SECONDS);
        }

        int sampleStart = Math.max(0, Math.min(pcm16k.length - 1, (int) Math.floor(winStart * SAMPLE_RATE)));
        int sampleEnd = Math.max(sampleStart, Math.min(pcm16k.length, (int) Math.ceil(winEnd * SAMPLE_RATE)));
        int sampleCount = sampleEnd - sampleStart;
        if (sampleCount < SAMPLE_RATE / 5) {
            return null;
        }

        float[][] logProbs;
        try {
            logProbs = runLogProbs(activeSession, pcm16k, sampleStart, sampleCount);
        } catch (Exception e) {
            log.warn("Wav2Vec2 suy luận khối [{}, {}) thất bại: {}", startIdx, endIdx, e.getMessage());
            return null;
        }
        if (logProbs == null || logProbs.length == 0) {
            return null;
        }

        int[] choices = chooseReadings(expressions, logProbs, problems);
        int[] tokens = expressionTokens(expressions, choices, wordSpans);
        TrellisAlignment aligned = ctcForcedAlign(logProbs, tokens);
        if (aligned == null || aligned.meanTokenLogProb() < MIN_MEAN_TOKEN_LOG_PROB) {
            log.debug("Bỏ qua kết quả căn chỉnh khối [{}, {}): chất lượng thấp ({})",
                    startIdx, endIdx, aligned == null ? "null" : aligned.meanTokenLogProb());
            return null;
        }

        double actualWinStart = (double) sampleStart / SAMPLE_RATE;
        double actualWinDuration = (double) sampleCount / SAMPLE_RATE;
        double frameDuration = actualWinDuration / logProbs.length;

        // Quy đổi khung → giây cho từng từ, nội suy cho từ không có ký tự ASCII (nếu có).
        double[] wordStarts = new double[wordSpans.size()];
        double[] wordEnds = new double[wordSpans.size()];
        Arrays.fill(wordStarts, Double.NaN);
        Arrays.fill(wordEnds, Double.NaN);

        for (int i = 0; i < wordSpans.size(); i++) {
            WordSpan span = wordSpans.get(i);
            if (span.tokStart() < 0) {
                continue;
            }
            // A displayed expression can represent several spoken words. Never retain only its
            // largest character cluster: doing so can silently discard the amount's spoken unit.
            int fStart = aligned.firstFrame()[span.tokStart()];
            int fEnd = aligned.lastFrame()[span.tokEnd()];
            int weak = 0;
            int characters = 0;
            for (int k = span.tokStart(); k <= span.tokEnd(); k++) {
                if (tokens[k] == WORD_DELIM_ID) continue;
                characters++;
                float best = Float.NEGATIVE_INFINITY;
                for (int f = aligned.firstFrame()[k]; f <= aligned.lastFrame()[k]; f++) {
                    best = Math.max(best, logProbs[f][tokens[k]]);
                }
                if (best < -3.5) weak++;
            }
            if (span.sentenceIndex() >= 0 && characters > 0 && weak > Math.max(1, characters / 4)) {
                problems.add("WEAK_EXPRESSION_ALIGNMENT: sentence " + (span.sentenceIndex() + 1) + " " + span.rawText());
            }
            int[] compact = compactWordFrames(tokens, aligned.firstFrame(), aligned.lastFrame(), span.tokStart(), span.tokEnd());
            if (span.sentenceIndex() >= 0 && (compact[0] != fStart || compact[1] != fEnd)) {
                problems.add("DISCONTINUOUS_EXPRESSION_ALIGNMENT: sentence " + (span.sentenceIndex() + 1) + " " + span.rawText());
            }
            if (fStart < 0 || fEnd < fStart) {
                continue;
            }
            double ws = actualWinStart + fStart * frameDuration;
            double we = actualWinStart + (fEnd + 1) * frameDuration;
            wordStarts[i] = round(ws);
            wordEnds[i] = round(Math.max(we, ws + 0.02));
        }

        // Unknown expressions keep a coarse cue for editing only, and block automatic approval.
        // Do not interpolate a missing spoken expression and claim it was acoustically aligned.
        for (int i = 0; i < wordSpans.size(); i++) {
            WordSpan span = wordSpans.get(i);
            if (span.sentenceIndex() >= 0 && (!Double.isFinite(wordStarts[i]) || !Double.isFinite(wordEnds[i]))) {
                problems.add("UNALIGNED_EXPRESSION: sentence " + (span.sentenceIndex() + 1) + " " + span.rawText());
            }
        }
        if (aligned.meanTokenLogProb() < -4.0) problems.add("LOW_ALIGNMENT_CONFIDENCE: sentences " + (startIdx + 1) + "-" + endIdx);

        // Gom kết quả lại cho từng câu trong khối.
        List<MediaSentence> updated = new ArrayList<>(endIdx - startIdx);
        double maxWordEnd = prevChunkAlignedEnd;
        int totalAlignedWords = 0;

        for (int si = startIdx; si < endIdx; si++) {
            MediaSentence original = allSentences.get(si);
            List<MediaWordTiming> timings = new ArrayList<>();
            double sStart = Double.POSITIVE_INFINITY;
            double sEnd = Double.NEGATIVE_INFINITY;

            for (int i = 0; i < wordSpans.size(); i++) {
                WordSpan span = wordSpans.get(i);
                if (span.sentenceIndex() != si) {
                    continue;
                }
                if (Double.isFinite(wordStarts[i]) && Double.isFinite(wordEnds[i]) && wordEnds[i] > wordStarts[i]) {
                    timings.add(new MediaWordTiming(span.rawText(), wordStarts[i], wordEnds[i]));
                    sStart = Math.min(sStart, wordStarts[i]);
                    sEnd = Math.max(sEnd, wordEnds[i]);
                }
            }

            if (timings.isEmpty() || !Double.isFinite(sStart) || !Double.isFinite(sEnd) || sEnd <= sStart) {
                updated.add(original);
                continue;
            }

            if (si == 0 && keepIntro) {
                sStart = 0.0;
            }
            if (sEnd <= sStart + MIN_SENTENCE_DURATION_SECONDS) {
                sEnd = round(sStart + MIN_SENTENCE_DURATION_SECONDS);
            }
            maxWordEnd = Math.max(maxWordEnd, sEnd);
            totalAlignedWords += timings.size();

            updated.add(new MediaSentence(
                    original.orderIndex(),
                    round(sStart),
                    round(sEnd),
                    original.transcript(),
                    timings
            ));
        }

        return new ChunkResult(updated, maxWordEnd, totalAlignedWords, List.copyOf(problems));
    }

    /**
     * Viterbi CTC forced alignment trong không gian log-xác suất (tương đương
     * {@code torchaudio.functional.forced_align}).
     */
    static TrellisAlignment ctcForcedAlign(float[][] logProbs, int[] tokens) {
        int tLen = logProbs.length;
        int lLen = tokens.length;
        if (tLen == 0 || lLen == 0) {
            return null;
        }
        int requiredFrames = lLen;
        for (int i = 1; i < lLen; i++) {
            if (tokens[i] == tokens[i - 1]) {
                requiredFrames++;
            }
        }
        if (tLen < requiredFrames) {
            return null;
        }

        int sLen = 2 * lLen + 1;
        int[] stateToken = new int[sLen];
        for (int j = 0; j < lLen; j++) {
            stateToken[2 * j] = BLANK_ID;
            stateToken[2 * j + 1] = tokens[j];
        }
        stateToken[sLen - 1] = BLANK_ID;

        double[] prevDp = new double[sLen];
        double[] currDp = new double[sLen];
        Arrays.fill(prevDp, Double.NEGATIVE_INFINITY);
        prevDp[0] = logProbs[0][BLANK_ID];
        prevDp[1] = logProbs[0][stateToken[1]];

        byte[][] back = new byte[tLen][sLen];

        for (int t = 1; t < tLen; t++) {
            Arrays.fill(currDp, Double.NEGATIVE_INFINITY);
            float[] frameLogProbs = logProbs[t];
            byte[] rowBack = back[t];

            for (int s = 0; s < sLen; s++) {
                double best = prevDp[s];
                byte move = 0; // giữ nguyên trạng thái s

                if (s >= 1 && prevDp[s - 1] > best) {
                    best = prevDp[s - 1];
                    move = 1; // bước từ s - 1
                }
                // Nhảy qua blank (s - 2 → s) CHỈ hợp lệ giữa 2 ký tự KHÁC NHAU.
                if (s >= 3 && (s & 1) == 1 && stateToken[s] != stateToken[s - 2] && prevDp[s - 2] > best) {
                    best = prevDp[s - 2];
                    move = 2; // bước từ s - 2
                }

                if (Double.isFinite(best)) {
                    currDp[s] = best + frameLogProbs[stateToken[s]];
                    rowBack[s] = move;
                }
            }
            double[] tmp = prevDp;
            prevDp = currDp;
            currDp = tmp;
        }

        int bestEndState = (prevDp[sLen - 1] >= prevDp[sLen - 2]) ? (sLen - 1) : (sLen - 2);
        if (!Double.isFinite(prevDp[bestEndState])) {
            return null;
        }

        int[] firstFrame = new int[lLen];
        int[] lastFrame = new int[lLen];
        Arrays.fill(firstFrame, -1);
        Arrays.fill(lastFrame, -1);

        int s = bestEndState;
        double tokenLogProbSum = 0.0;
        int tokenFrameCount = 0;

        for (int t = tLen - 1; t >= 0; t--) {
            if ((s & 1) == 1) {
                int tokIdx = s >> 1;
                if (lastFrame[tokIdx] < 0) {
                    lastFrame[tokIdx] = t;
                }
                firstFrame[tokIdx] = t;
                tokenLogProbSum += logProbs[t][stateToken[s]];
                tokenFrameCount++;
            }
            if (t > 0) {
                s -= back[t][s];
            }
        }

        for (int j = 0; j < lLen; j++) {
            if (firstFrame[j] < 0 || lastFrame[j] < firstFrame[j]) {
                return null;
            }
        }

        double meanTokenLogProb = tokenFrameCount > 0 ? (tokenLogProbSum / tokenFrameCount) : Double.NEGATIVE_INFINITY;
        return new TrellisAlignment(firstFrame, lastFrame, meanTokenLogProb, prevDp[bestEndState]);
    }

    private float[][] runLogProbs(OrtSession activeSession, float[] pcm16k, int offset, int length)
            throws OrtException {
        float[] normalized = normalizeChunk(pcm16k, offset, length);
        OrtEnvironment env = environment();
        long[] shape = {1, normalized.length};

        try (OnnxTensor input = OnnxTensor.createTensor(env, FloatBuffer.wrap(normalized), shape);
             OrtSession.Result result = activeSession.run(Map.of("input_values", input))) {
            float[][][] logits3d = (float[][][]) result.get(0).getValue();
            if (logits3d == null || logits3d.length == 0 || logits3d[0].length == 0) {
                return null;
            }
            float[][] logits = logits3d[0];
            int tLen = logits.length;
            float[][] logProbs = new float[tLen][VOCAB_SIZE];

            for (int t = 0; t < tLen; t++) {
                float[] row = logits[t];
                int cols = Math.min(row.length, VOCAB_SIZE);
                float max = Float.NEGATIVE_INFINITY;
                for (int c = 0; c < cols; c++) {
                    if (row[c] > max) {
                        max = row[c];
                    }
                }
                double sumExp = 0.0;
                for (int c = 0; c < cols; c++) {
                    sumExp += Math.exp(row[c] - max);
                }
                float logZ = (float) (max + Math.log(sumExp));
                for (int c = 0; c < cols; c++) {
                    logProbs[t][c] = row[c] - logZ;
                }
            }
            return logProbs;
        }
    }

    /** Chuẩn hoá zero-mean unit-variance theo {@code preprocessor_config.json} của Wav2Vec2. */
    private static float[] normalizeChunk(float[] pcm, int offset, int length) {
        double sum = 0.0;
        for (int i = 0; i < length; i++) {
            sum += pcm[offset + i];
        }
        double mean = sum / length;

        double varSum = 0.0;
        for (int i = 0; i < length; i++) {
            double d = pcm[offset + i] - mean;
            varSum += d * d;
        }
        double variance = varSum / length;
        float invStd = (float) (1.0 / Math.sqrt(variance + 1e-7));

        float[] out = new float[length];
        for (int i = 0; i < length; i++) {
            out[i] = (float) ((pcm[offset + i] - mean) * invStd);
        }
        return out;
    }

    private List<int[]> partitionChunks(List<MediaSentence> sentences) {
        List<int[]> chunks = new ArrayList<>();
        int n = sentences.size();
        int i = 0;
        while (i < n) {
            int start = i;
            double chunkStart = safeDouble(sentences.get(start).startTime(), 0.0);
            if (start == 0 && chunkStart == 0.0) {
                Double firstWord = firstWordTimingStart(sentences.get(0));
                if (firstWord != null && firstWord > 2.0) {
                    chunkStart = firstWord;
                }
            }
            double prevEnd = safeDouble(sentences.get(start).endTime(), chunkStart);
            int tokenEstimate = estimateTokens(sentences.get(start).transcript());
            i++;

            while (i < n && (i - start) < MAX_SENTENCES_PER_CHUNK) {
                double curStart = safeDouble(sentences.get(i).startTime(), prevEnd);
                double curEnd = safeDouble(sentences.get(i).endTime(), curStart);
                int nextTokens = estimateTokens(sentences.get(i).transcript());

                boolean gapTooLarge = (curStart - prevEnd) > MAX_GAP_IN_CHUNK_SECONDS;
                boolean spanTooLong = (curEnd - chunkStart) > MAX_CHUNK_SPAN_SECONDS;
                boolean tokensTooMany = (tokenEstimate + nextTokens) > MAX_TOKENS_PER_CHUNK;
                if (gapTooLarge || spanTooLong || tokensTooMany) {
                    break;
                }
                prevEnd = Math.max(prevEnd, curEnd);
                tokenEstimate += nextTokens;
                i++;
            }
            chunks.add(new int[]{start, i});
        }
        return chunks;
    }

    private static void interpolateMissingWords(
            double[] starts, double[] ends, double fallbackMin, double fallbackMax
    ) {
        int n = starts.length;
        int i = 0;
        while (i < n) {
            if (Double.isFinite(starts[i])) {
                i++;
                continue;
            }
            int runStart = i;
            while (i < n && !Double.isFinite(starts[i])) {
                i++;
            }
            int runEnd = i;
            double left = runStart > 0 && Double.isFinite(ends[runStart - 1]) ? ends[runStart - 1] : fallbackMin;
            double right = runEnd < n && Double.isFinite(starts[runEnd]) ? starts[runEnd] : Math.max(left + 0.2, fallbackMax);
            if (right <= left) {
                right = left + 0.05 * (runEnd - runStart);
            }
            double step = (right - left) / (runEnd - runStart);
            for (int k = runStart; k < runEnd; k++) {
                starts[k] = round(left + (k - runStart) * step);
                ends[k] = round(Math.max(starts[k] + 0.02, left + (k - runStart + 1) * step));
            }
        }
    }

    private static void enforceMonotonicBoundaries(List<MediaSentence> sentences, boolean keepIntro) {
        for (int i = 0; i < sentences.size(); i++) {
            MediaSentence s = sentences.get(i);
            double start = safeDouble(s.startTime(), 0.0);
            double end = safeDouble(s.endTime(), start + MIN_SENTENCE_DURATION_SECONDS);
            if (i == 0 && keepIntro) {
                start = 0.0;
            }
            if (end <= start) {
                end = round(start + MIN_SENTENCE_DURATION_SECONDS);
            }
            if (start != safeDouble(s.startTime(), -1) || end != safeDouble(s.endTime(), -1)) {
                sentences.set(i, new MediaSentence(
                        s.orderIndex(), round(start), round(end), s.transcript(), s.wordTimings()));
            }
        }
        for (int i = 0; i + 1 < sentences.size(); i++) {
            MediaSentence cur = sentences.get(i);
            MediaSentence nxt = sentences.get(i + 1);
            if (cur.endTime() > nxt.startTime()) {
                double mid = round((cur.endTime() + nxt.startTime()) / 2.0);
                double curEnd = Math.max(round(cur.startTime() + 0.02), mid);
                double nxtStart = Math.max(curEnd, mid);
                double nxtEnd = Math.max(round(nxtStart + 0.02), nxt.endTime());
                sentences.set(i, new MediaSentence(
                        cur.orderIndex(), cur.startTime(), curEnd, cur.transcript(), cur.wordTimings()));
                sentences.set(i + 1, new MediaSentence(
                        nxt.orderIndex(), nxtStart, nxtEnd, nxt.transcript(), nxt.wordTimings()));
            }
        }
    }

    /** Chuyển một từ tiếng Anh sang dãy token ID của {@code wav2vec2-base-960h}. */
    static int[] wordToTokenIds(String rawWord) {
        if (rawWord == null || rawWord.isBlank()) {
            return new int[0];
        }
        return spokenToTokenIds(SpokenTextNormalizer.primary(rawWord));
    }

    private static int[] spokenToTokenIds(String expanded) {

        int[] buf = new int[expanded.length() * 2];
        int len = 0;
        boolean prevWasDelim = true;

        for (int i = 0; i < expanded.length(); i++) {
            char c = expanded.charAt(i);
            if (c == ' ' || c == '-' || c == '\u2013' || c == '\u2014' || c == '/') {
                if (!prevWasDelim && len > 0) {
                    buf[len++] = WORD_DELIM_ID;
                    prevWasDelim = true;
                }
                continue;
            }
            if (c == '\'') {
                // Chỉ giữ dấu nháy khi nằm giữa 2 chữ cái (DON'T, IT'S).
                boolean prevLetter = i > 0 && expanded.charAt(i - 1) >= 'A' && expanded.charAt(i - 1) <= 'Z';
                boolean nextLetter = i + 1 < expanded.length()
                        && expanded.charAt(i + 1) >= 'A' && expanded.charAt(i + 1) <= 'Z';
                if (prevLetter && nextLetter) {
                    buf[len++] = CHAR_TO_ID['\''];
                    prevWasDelim = false;
                }
                continue;
            }
            if (c < CHAR_TO_ID.length && CHAR_TO_ID[c] >= 0 && c != '|') {
                buf[len++] = CHAR_TO_ID[c];
                prevWasDelim = false;
            }
        }
        while (len > 0 && buf[len - 1] == WORD_DELIM_ID) {
            len--;
        }
        return Arrays.copyOf(buf, len);
    }

    private static String expandSimpleNumbers(String token) {
        String stripped = token.replaceAll("^[^A-Z0-9]+|[^A-Z0-9]+$", "");
        if (stripped.isEmpty()) {
            return token;
        }
        if (stripped.matches("\\d{1,4}")) {
            try {
                int value = Integer.parseInt(stripped);
                return numberToWords(value);
            } catch (NumberFormatException ignored) {
                return token;
            }
        }
        return token;
    }

    private static String numberToWords(int n) {
        if (n < 0 || n > 9999) {
            return "";
        }
        if (n < 20) {
            return ONES[n];
        }
        if (n < 100) {
            int rem = n % 10;
            return rem == 0 ? TENS[n / 10] : TENS[n / 10] + " " + ONES[rem];
        }
        if (n < 1000) {
            int rem = n % 100;
            return rem == 0 ? ONES[n / 100] + " HUNDRED" : ONES[n / 100] + " HUNDRED " + numberToWords(rem);
        }
        // Năm kiểu 1995 / 2024 đọc ghép đôi tự nhiên hơn trong bài nghe tiếng Anh.
        if (n >= 1100 && n <= 2099 && (n % 1000) >= 100) {
            int hi = n / 100;
            int lo = n % 100;
            if (lo == 0) {
                return numberToWords(hi) + " HUNDRED";
            }
            if (lo < 10) {
                return numberToWords(hi) + " OH " + ONES[lo];
            }
            return numberToWords(hi) + " " + numberToWords(lo);
        }
        int rem = n % 1000;
        return rem == 0 ? ONES[n / 1000] + " THOUSAND" : ONES[n / 1000] + " THOUSAND " + numberToWords(rem);
    }

    private static int estimateTokens(String transcript) {
        if (transcript == null) {
            return 0;
        }
        return Math.max(1, transcript.length());
    }

    private record Expression(int sentence, SpokenTextNormalizer.Span span) {}

    private static void addExpressions(List<Expression> out, int sentence, String transcript, List<String> problems) {
        for (SpokenTextNormalizer.Span span : SpokenTextNormalizer.spans(transcript)) {
            if (!span.supported() && sentence >= 0) {
                problems.add(span.problem() + ": sentence " + (sentence + 1) + " " + span.display());
            }
            // Standalone punctuation is not speech and does not need a CTC target.
            if (!span.readings().isEmpty() || !span.supported()) out.add(new Expression(sentence, span));
        }
    }

    /** Compare complete CTC paths on the SAME acoustic frames, including neighboring words.
     * Bounded coordinate search is deliberately not advertised as exhaustive: ties/budget exhaustion
     * are review issues, rather than a confidently guessed pronunciation. No additional ASR call. */
    private static int[] chooseReadings(List<Expression> expressions, float[][] logProbs, List<String> problems) {
        int[] choices = new int[expressions.size()];
        // Coordinate search is not a joint exhaustive proof when multiple expressions interact.
        if (expressions.stream().filter(e -> e.span().readings().size() > 1).count() > 1) {
            problems.add("JOINT_READING_SEARCH_REQUIRES_REVIEW");
        }
        int comparisons = 0;
        for (int i = 0; i < expressions.size(); i++) {
            Expression expression = expressions.get(i);
            List<String> readings = expression.span().readings();
            if (readings.size() < 2) continue;
            if (comparisons + readings.size() > MAX_READING_COMPARISONS) {
                if (expression.sentence() >= 0) problems.add("READING_SEARCH_LIMIT: " + expression.span().display());
                continue;
            }
            int best = 0;
            double bestScore = Double.NEGATIVE_INFINITY, second = Double.NEGATIVE_INFINITY;
            for (int candidate = 0; candidate < readings.size(); candidate++) {
                choices[i] = candidate;
                TrellisAlignment result = ctcForcedAlign(logProbs, expressionTokens(expressions, choices, null));
                comparisons++;
                double score = result == null ? Double.NEGATIVE_INFINITY : result.pathLogProb() / logProbs.length;
                if (score > bestScore) { second = bestScore; bestScore = score; best = candidate; }
                else if (score > second) second = score;
            }
            choices[i] = best;
            if (expression.sentence() >= 0 && (!Double.isFinite(bestScore)
                    || bestScore - second < MIN_READING_MARGIN_PER_FRAME)) {
                problems.add("AMBIGUOUS_SPOKEN_FORM: sentence " + (expression.sentence() + 1) + " " + expression.span().display());
            }
        }
        return choices;
    }

    private static int[] expressionTokens(List<Expression> expressions, int[] choices, List<WordSpan> spans) {
        List<Integer> tokens = new ArrayList<>();
        for (int i = 0; i < expressions.size(); i++) {
            Expression e = expressions.get(i);
            List<String> readings = e.span().readings();
            int[] ids = readings.isEmpty() ? new int[0] : spokenToTokenIds(readings.get(choices[i]));
            int start = -1, end = -1;
            if (ids.length > 0) {
                if (!tokens.isEmpty()) tokens.add(WORD_DELIM_ID);
                start = tokens.size();
                for (int id : ids) tokens.add(id);
                end = tokens.size() - 1;
            }
            if (spans != null) spans.add(new WordSpan(e.sentence(), e.span().firstWord(), e.span().display(), start, end));
        }
        return tokens.stream().mapToInt(Integer::intValue).toArray();
    }

    private static boolean appendWordTokens(
            List<WordSpan> wordSpans, List<Integer> tokenList, int sentenceIndex, int wordIndex, String rawWord
    ) {
        int[] wordTokens = wordToTokenIds(rawWord);
        if (wordTokens.length == 0) {
            wordSpans.add(new WordSpan(sentenceIndex, wordIndex, rawWord, -1, -1));
            return false;
        }
        if (!tokenList.isEmpty()) {
            tokenList.add(WORD_DELIM_ID);
        }
        int tokStart = tokenList.size();
        for (int id : wordTokens) {
            tokenList.add(id);
        }
        int tokEnd = tokenList.size() - 1;
        wordSpans.add(new WordSpan(sentenceIndex, wordIndex, rawWord, tokStart, tokEnd));
        return true;
    }

    /**
     * Chống hiện tượng CTC kéo chữ cái đầu/cuối của một từ băng qua khoảng lặng dài (> 240 ms)
     * để bám vào âm ở câu kề (vd: chữ "s" trong "questions" hoặc "e" trong "improve" nhảy qua
     * khoảng lặng 1 giây sang câu kế tiếp). Giữ cụm ký tự liền mạch dài nhất của từ.
     */
    private static int[] compactWordFrames(
            int[] tokens, int[] firstFrame, int[] lastFrame, int tokStart, int tokEnd
    ) {
        if (tokStart < 0 || tokEnd < tokStart) {
            return new int[]{-1, -1};
        }
        if (tokStart == tokEnd) {
            return new int[]{firstFrame[tokStart], lastFrame[tokEnd]};
        }
        int bestClusterStart = tokStart;
        int bestClusterEnd = tokStart;
        int curStart = tokStart;

        for (int k = tokStart; k < tokEnd; k++) {
            boolean isDelim = tokens[k] == WORD_DELIM_ID || tokens[k + 1] == WORD_DELIM_ID;
            int gap = firstFrame[k + 1] - lastFrame[k];
            if (!isDelim && gap > MAX_INTRA_WORD_GAP_FRAMES) {
                if ((k - curStart) > (bestClusterEnd - bestClusterStart)) {
                    bestClusterStart = curStart;
                    bestClusterEnd = k;
                }
                curStart = k + 1;
            }
        }
        if ((tokEnd - curStart) > (bestClusterEnd - bestClusterStart)) {
            bestClusterStart = curStart;
            bestClusterEnd = tokEnd;
        }

        int fStart = firstFrame[bestClusterStart];
        int fEnd = lastFrame[bestClusterEnd];
        // Nếu bị cắt chữ cái rìa nhảy lệch, cộng nhẹ 2 khung (~40 ms) cho phần bật âm thật của chữ đó.
        if (bestClusterStart > tokStart && fStart >= 2) {
            fStart -= 2;
        }
        if (bestClusterEnd < tokEnd) {
            fEnd += 2;
        }
        return new int[]{fStart, fEnd};
    }

    private static List<String> headWords(String transcript, int limit) {
        if (transcript == null || transcript.isBlank() || limit <= 0) {
            return List.of();
        }
        String[] parts = transcript.trim().split("\\s+");
        int count = Math.min(limit, parts.length);
        var expressions = SpokenTextNormalizer.spans(transcript);
        while (count < parts.length && !SpokenTextNormalizer.canSplit(expressions,count)) count++;
        List<String> out = new ArrayList<>(count);
        for (int i = 0; i < count; i++) {
            out.add(parts[i]);
        }
        return out;
    }

    private static List<String> tailWords(String transcript, int limit) {
        if (transcript == null || transcript.isBlank() || limit <= 0) {
            return List.of();
        }
        String[] parts = transcript.trim().split("\\s+");
        int from = Math.max(0, parts.length - limit);
        var expressions = SpokenTextNormalizer.spans(transcript);
        while (from > 0 && !SpokenTextNormalizer.canSplit(expressions,from)) from--;
        List<String> out = new ArrayList<>(parts.length - from);
        for (int i = from; i < parts.length; i++) {
            out.add(parts[i]);
        }
        return out;
    }

    private static Double tailWordsStart(MediaSentence sentence, int wordCount) {
        if (sentence == null) return null;
        List<MediaWordTiming> wt = sentence.wordTimings();
        if (wt != null && !wt.isEmpty()) {
            int idx = Math.max(0, wt.size() - wordCount);
            Double s = wt.get(idx).start();
            if (s != null && Double.isFinite(s) && s >= 0) return s;
        }
        double end = safeDouble(sentence.endTime(), 0.0);
        double start = safeDouble(sentence.startTime(), 0.0);
        return Math.max(start, end - 1.5);
    }

    private static Double headWordsEnd(MediaSentence sentence, int wordCount) {
        if (sentence == null) return null;
        List<MediaWordTiming> wt = sentence.wordTimings();
        if (wt != null && !wt.isEmpty()) {
            int idx = Math.min(wt.size() - 1, Math.max(0, wordCount - 1));
            Double e = wt.get(idx).end();
            if (e != null && Double.isFinite(e) && e > 0) return e;
        }
        double start = safeDouble(sentence.startTime(), 0.0);
        double end = safeDouble(sentence.endTime(), start + 1.5);
        return Math.min(end, start + 1.5);
    }

    private static Double firstWordTimingStart(MediaSentence sentence) {
        if (sentence == null || sentence.wordTimings() == null || sentence.wordTimings().isEmpty()) {
            return null;
        }
        double min = Double.POSITIVE_INFINITY;
        for (MediaWordTiming wt : sentence.wordTimings()) {
            if (wt != null && wt.start() != null && Double.isFinite(wt.start()) && wt.start() >= 0) {
                min = Math.min(min, wt.start());
            }
        }
        return Double.isFinite(min) ? min : null;
    }

    private OrtSession getOrInitSession() {
        if (permanentlyUnavailable || modelPath == null) {
            return null;
        }
        OrtSession current = this.session;
        if (current != null) {
            return current;
        }
        synchronized (sessionLock) {
            if (this.session != null) {
                return this.session;
            }
            if (permanentlyUnavailable) {
                return null;
            }
            if (!ensureModelFile()) {
                permanentlyUnavailable = true;
                return null;
            }
            try {
                OrtEnvironment env = environment();
                OrtSession.SessionOptions opts = new OrtSession.SessionOptions();
                int threads = Math.max(1, Math.min(4, Runtime.getRuntime().availableProcessors()));
                opts.setIntraOpNumThreads(threads);
                opts.setInterOpNumThreads(1);
                Path activePath = resolvedModelPath != null ? resolvedModelPath : modelPath;
                OrtSession created = env.createSession(activePath.toString(), opts);
                this.sessionOptions = opts;
                this.session = created;
                log.info("Đã nạp model Wav2Vec2 CTC Forced Alignment: {} ({} threads)", activePath, threads);
                return created;
            } catch (Exception e) {
                log.warn("Không nạp được model Wav2Vec2 tại {} ({}), fallback về mốc Whisper+VAD",
                        modelPath, e.getMessage());
                permanentlyUnavailable = true;
                return null;
            }
        }
    }

    private boolean ensureModelFile() {
        try {
            if (Files.isRegularFile(modelPath) && Files.size(modelPath) >= MIN_MODEL_BYTES) {
                return true;
            }
            // Nếu service chạy từ thư mục con (vd: services/dictation-service), thử tìm file model
            // đã tải sẵn ở thư mục gốc repo trước khi tải mới.
            Path fallback = resolveExistingFallbackModel();
            if (fallback != null) {
                log.info("Dùng model Wav2Vec2 sẵn có tại {}", fallback);
                resolvedModelPath = fallback;
                return true;
            }
            if (!autoDownload) {
                log.info("Chưa có model Wav2Vec2 tại {} (auto-download đang tắt), bỏ qua forced alignment", modelPath);
                return false;
            }
            Path parent = modelPath.getParent();
            if (parent != null) {
                Files.createDirectories(parent);
            }
            Path temp = modelPath.resolveSibling(modelPath.getFileName() + ".tmp");
            log.info("Đang tải model Wav2Vec2 CTC (~91 MB) về {} ...", modelPath);
            HttpClient client = HttpClient.newBuilder()
                    .followRedirects(HttpClient.Redirect.NORMAL)
                    .connectTimeout(Duration.ofSeconds(15))
                    .build();
            HttpRequest request = HttpRequest.newBuilder()
                    .uri(URI.create(modelUrl))
                    .timeout(Duration.ofMinutes(5))
                    .GET()
                    .build();
            HttpResponse<InputStream> response = client.send(request, HttpResponse.BodyHandlers.ofInputStream());
            if (response.statusCode() < 200 || response.statusCode() >= 300) {
                log.warn("Tải model Wav2Vec2 thất bại: HTTP {}", response.statusCode());
                return false;
            }
            try (InputStream in = response.body()) {
                Files.copy(in, temp, StandardCopyOption.REPLACE_EXISTING);
            }
            if (Files.size(temp) < MIN_MODEL_BYTES) {
                Files.deleteIfExists(temp);
                log.warn("File model Wav2Vec2 tải về quá nhỏ, bỏ qua");
                return false;
            }
            Files.move(temp, modelPath, StandardCopyOption.REPLACE_EXISTING, StandardCopyOption.ATOMIC_MOVE);
            resolvedModelPath = modelPath;
            log.info("Đã tải xong model Wav2Vec2 ({} MB)", Files.size(modelPath) / (1024 * 1024));
            return true;
        } catch (Exception e) {
            log.warn("Không chuẩn bị được model Wav2Vec2 ({}): {}", modelPath, e.getMessage());
            try {
                Files.deleteIfExists(modelPath.resolveSibling(modelPath.getFileName() + ".tmp"));
            } catch (IOException ignored) {
                // ignore cleanup failure
            }
            return false;
        }
    }

    private Path resolveExistingFallbackModel() {
        Path fileName = modelPath.getFileName();
        if (fileName == null) {
            return null;
        }
        Path cwd = Path.of("").toAbsolutePath().normalize();
        Path[] candidates = new Path[]{
                cwd.resolve("models").resolve(fileName),
                cwd.resolve("..").resolve("models").resolve(fileName).normalize(),
                cwd.resolve("..").resolve("..").resolve("models").resolve(fileName).normalize()
        };
        for (Path candidate : candidates) {
            try {
                if (Files.isRegularFile(candidate) && Files.size(candidate) >= MIN_MODEL_BYTES) {
                    return candidate;
                }
            } catch (IOException ignored) {
                // ignore unreadable candidate
            }
        }
        return null;
    }

    private static OrtEnvironment environment() {
        if (sharedEnvironment == null) {
            synchronized (Wav2Vec2Aligner.class) {
                if (sharedEnvironment == null) {
                    sharedEnvironment = OrtEnvironment.getEnvironment();
                }
            }
        }
        return sharedEnvironment;
    }

    private static double safeDouble(Double value, double fallback) {
        return value != null && Double.isFinite(value) ? value : fallback;
    }

    private static double round(double v) {
        return Math.round(v * 1000.0) / 1000.0;
    }

    @Override
    public void close() {
        synchronized (sessionLock) {
            if (session != null) {
                try {
                    session.close();
                } catch (Exception ignored) {
                    // ignore shutdown error
                }
                session = null;
            }
            if (sessionOptions != null) {
                try {
                    sessionOptions.close();
                } catch (Exception ignored) {
                    // ignore shutdown error
                }
                sessionOptions = null;
            }
        }
    }

    private record WordSpan(int sentenceIndex, int wordIndex, String rawText, int tokStart, int tokEnd) {
    }

    private record ChunkResult(List<MediaSentence> sentences, double lastWordEnd, int alignedWordCount, List<String> problems) {}

    record TrellisAlignment(int[] firstFrame, int[] lastFrame, double meanTokenLogProb, double pathLogProb) {
        TrellisAlignment(int[] firstFrame, int[] lastFrame, double meanTokenLogProb) {
            this(firstFrame, lastFrame, meanTokenLogProb, Double.NEGATIVE_INFINITY);
        }
    }
}
