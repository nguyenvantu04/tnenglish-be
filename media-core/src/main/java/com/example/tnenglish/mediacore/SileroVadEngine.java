package com.example.tnenglish.mediacore;

import ai.onnxruntime.OnnxTensor;
import ai.onnxruntime.OrtEnvironment;
import ai.onnxruntime.OrtException;
import ai.onnxruntime.OrtSession;
import com.example.tnenglish.mediacore.SilenceSnapper.Silence;

import java.io.InputStream;
import java.nio.FloatBuffer;
import java.nio.LongBuffer;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * Silero VAD — phát hiện khoảng lặng bằng <b>model neural</b> (ONNX), thay cho ngưỡng biên độ
 * của {@code ffmpeg silencedetect}.
 *
 * <p><b>Vì sao cần:</b> {@code silencedetect} so mức âm lượng với <b>một ngưỡng cố định</b>
 * ({@code -40 dB}), nên khi video có <b>nhạc nền</b> thì nhạc cũng "to" như tiếng nói ⇒ nó
 * không tìm được khoảng lặng. Đo thật trên video 3Blue1Brown (nhạc nền chạy suốt):
 * {@code silencedetect -40dB} chỉ ra <b>1 khoảng lặng trong 20 giây</b> ⇒ vô dụng.
 * Silero VAD phân biệt được <b>tiếng nói</b> với nhạc/tiếng ồn nên vẫn tách đúng.
 *
 * <p><b>Contract của model (đã probe thật):</b>
 * <pre>
 *   input  FLOAT [-1, -1]        — 576 mẫu = 64 context + 512 mới (16 kHz)
 *   state  FLOAT [2, -1, 128]    — trạng thái RNN, mang sang cửa sổ sau
 *   sr     INT64 scalar          — 16000
 *   =&gt; output FLOAT [-1, 1] (xác suất có tiếng nói), stateN FLOAT
 * </pre>
 */
public final class SileroVadEngine {

    /** Ngưỡng xác suất BẮT ĐẦU tiếng nói: &gt;= ngưỡng ⇒ chuyển sang đang nói. */
    public static final float SPEECH_THRESHOLD = 0.5f;

    /**
     * Ngưỡng trễ (hysteresis) KẾT THÚC tiếng nói: khi đang nói, chỉ kết thúc khi xác suất
     * tụt hẳn xuống dưới ngưỡng này — tránh cắt sớm phụ âm cuối nhỏ giọng (/s/, /t/, /d/, /k/).
     */
    public static final float SPEECH_END_THRESHOLD = 0.30f;

    /** Khoảng lặng ngắn hơn mức này bị bỏ (100 ms: bắt được cả nhịp nghỉ nhanh giữa 2 câu). */
    public static final double MIN_SILENCE_SECONDS = 0.10;

    public static final int SAMPLE_RATE = 16000;

    private static final int WINDOW_SAMPLES = 512;
    private static final int CONTEXT_SAMPLES = 64;
    private static final int STATE_DIM = 128;
    private static final String MODEL_RESOURCE = "/vad/silero_vad.onnx";

    private static volatile byte[] modelBytes;
    private static volatile OrtEnvironment environment;

    private SileroVadEngine() {
    }

    /** Missing model is distinct from successful detection with no silence. */
    public static boolean available() { return loadModel() != null; }

    public record Detection(List<Silence> silences, List<String> problems) {}
    public static Detection detectChecked(float[] samples) {
        if (!available()) return new Detection(List.of(),List.of("VAD_MODEL_UNAVAILABLE"));
        if (samples == null || samples.length < WINDOW_SAMPLES*2)
            return new Detection(List.of(),List.of("VAD_AUDIO_TOO_SHORT"));
        try { return new Detection(List.copyOf(detect(samples)),List.of()); }
        catch (Exception ex) { return new Detection(List.of(),List.of("VAD_INFERENCE_FAILED")); }
    }

    /**
     * Chạy VAD trên mẫu PCM 16 kHz mono (float trong [-1, 1]).
     *
     * @return danh sách khoảng lặng; RỖNG nếu model không dùng được (caller nên fallback).
     */
    public static List<Silence> detect(float[] samples) throws OrtException {
        List<Silence> silences = new ArrayList<>();
        if (samples == null || samples.length < WINDOW_SAMPLES * 2) {
            return silences;
        }

        byte[] model = loadModel();
        if (model == null) {
            return silences;
        }
        OrtEnvironment env = environment();
        float[][][] state = new float[2][1][STATE_DIM];
        float[] context = new float[CONTEXT_SAMPLES];
        float[] window = new float[CONTEXT_SAMPLES + WINDOW_SAMPLES];
        boolean[] isSpeech = new boolean[(samples.length + WINDOW_SAMPLES - 1) / WINDOW_SAMPLES];
        int windowCount = 0;

        // SessionOptions implements AutoCloseable — không close sẽ RÒ native handle mỗi bài (review).
        try (OrtSession.SessionOptions options = new OrtSession.SessionOptions()) {
            options.setInterOpNumThreads(1);
            options.setIntraOpNumThreads(1);
            try (OrtSession session = env.createSession(model, options)) {
            int offset = 0;
            boolean inSpeech = false;
            while (offset + WINDOW_SAMPLES <= samples.length) {
                // 576 mẫu = 64 context (đuôi cửa sổ trước) + 512 mẫu mới.
                System.arraycopy(context, 0, window, 0, CONTEXT_SAMPLES);
                System.arraycopy(samples, offset, window, CONTEXT_SAMPLES, WINDOW_SAMPLES);
                // context cho cửa sổ sau = 64 mẫu CUỐI của phần mới.
                System.arraycopy(samples, offset + WINDOW_SAMPLES - CONTEXT_SAMPLES,
                        context, 0, CONTEXT_SAMPLES);

                float[][] prob = runWindow(env, session, window, state);
                float p = (prob.length > 0 && prob[0].length > 0) ? prob[0][0] : 0f;
                if (inSpeech) {
                    inSpeech = p >= SPEECH_END_THRESHOLD;
                } else {
                    inSpeech = p >= SPEECH_THRESHOLD;
                }
                isSpeech[windowCount] = inSpeech;
                windowCount++;
                offset += WINDOW_SAMPLES;
            }
            // Giữ thêm 1 khung (~32 ms) sau đuôi tiếng nói để không cắt sát phụ âm bật cuối câu.
            for (int i = windowCount - 1; i >= 1; i--) {
                if (!isSpeech[i] && isSpeech[i - 1]) {
                    isSpeech[i] = true;
                }
            }
            }
        }

        // Gom các cửa sổ không có tiếng nói thành khoảng lặng, bỏ khoảng quá ngắn.
        double windowSeconds = (double) WINDOW_SAMPLES / SAMPLE_RATE;
        int runStart = -1;
        for (int i = 0; i <= windowCount; i++) {
            boolean silent = i < windowCount && !isSpeech[i];
            if (silent && runStart < 0) {
                runStart = i;
            } else if (!silent && runStart >= 0) {
                double start = runStart * windowSeconds;
                double end = i * windowSeconds;
                if (end - start >= MIN_SILENCE_SECONDS) {
                    silences.add(new Silence(round(start), round(end)));
                }
                runStart = -1;
            }
        }
        return silences;
    }

    /** Chạy 1 cửa sổ 576 mẫu; cập nhật {@code state} tại chỗ. */
    private static float[][] runWindow(OrtEnvironment env, OrtSession session,
                                       float[] window, float[][][] state) throws OrtException {
        long[] inputShape = {1, window.length};
        long[] stateShape = {2, 1, STATE_DIM};
        long[] scalarShape = {};

        Map<String, OnnxTensor> feeds = new HashMap<>();
        try (OnnxTensor inputTensor = OnnxTensor.createTensor(env, FloatBuffer.wrap(window), inputShape);
             OnnxTensor stateTensor = OnnxTensor.createTensor(env, FloatBuffer.wrap(flatten(state)), stateShape);
             OnnxTensor srTensor = OnnxTensor.createTensor(env,
                     LongBuffer.wrap(new long[]{SAMPLE_RATE}), scalarShape)) {
            feeds.put("input", inputTensor);
            feeds.put("state", stateTensor);
            feeds.put("sr", srTensor);

            try (OrtSession.Result result = session.run(feeds)) {
                float[][] prob = (float[][]) result.get(0).getValue();
                Object stateValue = result.get(1).getValue();
                if (stateValue instanceof float[][][] next) {
                    for (int i = 0; i < 2; i++) {
                        for (int j = 0; j < next[i].length; j++) {
                            System.arraycopy(next[i][j], 0, state[i][j], 0, STATE_DIM);
                        }
                    }
                }
                return prob;
            }
        }
    }

    private static float[] flatten(float[][][] state) {
        float[] out = new float[2 * STATE_DIM];
        for (int i = 0; i < 2; i++) {
            System.arraycopy(state[i][0], 0, out, i * STATE_DIM, STATE_DIM);
        }
        return out;
    }

    private static byte[] loadModel() {
        if (modelBytes != null) {
            return modelBytes.length == 0 ? null : modelBytes;
        }
        synchronized (SileroVadEngine.class) {
            if (modelBytes == null) {
                try (InputStream in = SileroVadEngine.class.getResourceAsStream(MODEL_RESOURCE)) {
                    modelBytes = in == null ? new byte[0] : in.readAllBytes();
                } catch (Exception e) {
                    modelBytes = new byte[0];
                }
            }
        }
        return modelBytes.length == 0 ? null : modelBytes;
    }

    private static OrtEnvironment environment() {
        if (environment == null) {
            synchronized (SileroVadEngine.class) {
                if (environment == null) {
                    environment = OrtEnvironment.getEnvironment();
                }
            }
        }
        return environment;
    }

    private static double round(double v) {
        return Math.round(v * 1000.0) / 1000.0;
    }
}
