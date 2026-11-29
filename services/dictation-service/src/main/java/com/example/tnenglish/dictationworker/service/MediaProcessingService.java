package com.example.tnenglish.dictationworker.service;

import com.example.tnenglish.mediacore.AudioBoundaryQuality;
import com.example.tnenglish.mediacore.AcousticBoundaryRefiner;
import com.example.tnenglish.mediacore.MediaSentence;
import com.example.tnenglish.mediacore.MediaWordTiming;

import com.example.tnenglish.aicore.stt.OpenAiCompatibleSttAdapter;
import com.example.tnenglish.aicore.stt.SttConfig;
import com.example.tnenglish.dictationworker.operations.DictationRuntimeSettingsService;
import com.example.tnenglish.dictationworker.operations.DictationSttProbeService;
import com.example.tnenglish.dictationworker.service.support.SentenceBoundaryRefiner;
import com.example.tnenglish.dictationworker.service.support.SentenceSilenceSnapper;
import com.example.tnenglish.dictationworker.service.support.SileroVadDetector;
import com.example.tnenglish.dictationworker.service.support.Wav2Vec2ForcedAligner;
import com.example.tnenglish.dictationworker.service.support.YtDlpOptions;

import com.example.tnenglish.dictationworker.rabbitmq.message.DictationProcessingCompletedMessage;
import com.example.tnenglish.dictationworker.rabbitmq.message.DictationSentencePayload;
import com.example.tnenglish.dictationworker.rabbitmq.message.DictationVideoDownloadMessage;
import com.example.tnenglish.dictationworker.rabbitmq.message.DictationWordTiming;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.annotation.PostConstruct;
import jakarta.annotation.PreDestroy;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.lang.Nullable;
import org.springframework.stereotype.Service;
import org.springframework.web.util.HtmlUtils;

import java.io.BufferedReader;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStreamReader;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

@Service
public class MediaProcessingService {

    private static final Logger log = LoggerFactory.getLogger(MediaProcessingService.class);

    /** Ảo giác ở đuôi thường chỉ vài từ ("you", "Thank you", "Thanks for watching"). */
    private static final int MAX_HALLUCINATION_WORDS = 6;

    /** Khoảng lặng phải đủ DÀI mới coi là outro im lặng — câu nói thật thì VAD đã thấy tiếng. */
    private static final double MIN_HALLUCINATION_SILENCE_SECONDS = 1.5;

    private static final Pattern YOUTUBE_URL_PATTERN = Pattern.compile(
            "^(https?://)?(www\\.|m\\.)?(youtube\\.com/(watch\\?([^\\s]*&)?v=|shorts/|live/|embed/)|youtu\\.be/)[a-zA-Z0-9_-]{11}.*$"
    );
    private static final Pattern YOUTUBE_VIDEO_ID_PATTERN = Pattern.compile(
            "(?:youtube\\.com/(?:shorts/|live/|embed/|v/|.*[?&]v=)|youtu\\.be/)([a-zA-Z0-9_-]{11})"
    );
    private static final Pattern HTML_TAG_PATTERN = Pattern.compile("<[^>]+>");
    private static final Pattern WHITESPACE_PATTERN = Pattern.compile("\\s+");
    private static final Pattern LEADING_CAPTION_MARKER_PATTERN = Pattern.compile("^(?:\\s*>\\s*)+");
    private static final Pattern SOUND_EVENT_PATTERN = Pattern.compile(
            "(?i)\\[(?:music|applause|laughter|snicker|cheering|gasp|sigh|groan|screaming|silence|audio|sound|bell|chime|cough|coughing|ambient sounds|theme song|intro music|outro music|background music)[^\\]]*\\]|\\((?:music|applause|laughter|snicker|cheering|gasp|sigh|groan|screaming|silence|audio|sound|bell|chime|cough|coughing)[^\\)]*\\)"
    );
    private static final Pattern TERMINAL_PUNCTUATION_PATTERN = Pattern.compile(".*[.!?。！？…][\"'”’)]?$");
    private static final Pattern INTERNAL_SENTENCE_BOUNDARY =
            Pattern.compile("(?<=[.!?。！？…][\"'”’)]?)\\s+(?=[A-Z0-9\"'“‘(>>])");
    // Dấu đổi người nói của YouTube auto-caption: ">>" (có thể nằm GIỮA cue sau khi nối
    // nhiều dòng), đôi khi là "»". Học sinh chép chính tả không bao giờ gõ ký tự này nên
    // phải lọc sạch khỏi transcript, đồng thời coi đây là ranh giới câu BẮT BUỘC.
    private static final Pattern SPEAKER_CHANGE_PATTERN = Pattern.compile("\\s*(?:>{2,}|\\u00bb)\\s*");
    private static final long DOWNLOAD_TIMEOUT_SECONDS = 300;

    private static final ObjectMapper OBJECT_MAPPER = new ObjectMapper();

    private static final double MIN_CUE_DURATION_SECONDS = 0.05;
    private static final double SPEECH_RATE_SECONDS_PER_WORD = 0.40;

    private static final double SILENCE_GAP_THRESHOLD_SECONDS = 0.75;
    private static final double LARGE_SILENCE_GAP_SECONDS = 1.4;
    private static final int MIN_SENTENCE_WORDS = 3;
    private static final double MIN_SENTENCE_DURATION = 2.0;
    private static final int TARGET_MAX_WORDS = 18;
    private static final int HARD_MAX_WORDS = 24;
    private static final double TARGET_MAX_DURATION = 10.0;
    private static final double HARD_MAX_DURATION = 14.0;

    private static final int CLAUSE_SPLIT_TRIGGER_WORDS = 16;
    private static final double CLAUSE_SPLIT_TRIGGER_SECONDS = 8.5;
    private static final int MIN_CLAUSE_SPLIT_WORDS = 5;
    private static final Pattern CLAUSE_PUNCTUATION_PATTERN = Pattern.compile(".*[,;:—–][\"'”’)]?$");

    private static final double MIN_TRIMMED_SENTENCE_DURATION = 0.30;

    // Biên an toàn (lead-out) khi chuẩn hoá ranh giới giữa 2 câu: endTime câu trước phải
    // nhỏ hơn startTime câu sau ít nhất ngần này, tạo khoảng lặng tự nhiên để audio không
    // lấn sang từ đầu tiên của câu kế tiếp (bù cho độ trễ pauseVideo() phía player).
    private static final double SENTENCE_BOUNDARY_SAFETY_GAP_SECONDS = 0.15;

    // Khoảng đệm tối thiểu giữa 2 lượt nói của 2 người khác nhau trong cùng một cue,
    // để câu người trước không dính sát vào câu người sau.
    private static final double SPEAKER_CHANGE_GAP_SECONDS = 0.15;

    private static final Set<String> ABBREVIATIONS = Set.of(
            "mr.", "mrs.", "ms.", "dr.", "prof.", "sr.", "jr.", "st.", "u.s.", "u.k.",
            "e.g.", "i.e.", "vs.", "etc.", "a.m.", "p.m.", "gen.", "gov.", "sgt.", "capt.", "lt."
    );

    private static final Set<String> DANGLING_WORDS = Set.of(
            "a", "an", "the", "to", "of", "in", "on", "at", "for", "with", "from",
            "by", "into", "onto", "about", "above", "across", "after", "against", "along", "among",
            "around", "before", "behind", "below", "beneath", "beside", "between", "beyond", "during",
            "inside", "near", "off", "outside", "over", "through", "under", "until", "up", "upon", "without",
            "and", "but", "or", "nor", "so", "yet", "because", "although", "though", "since", "unless",
            "while", "where", "whereas", "if", "that", "whether", "as", "than",
            "which", "who", "whom", "whose", "what", "whatever", "whoever",
            "is", "are", "was", "were", "be", "been", "being", "am",
            "my", "your", "his", "her", "our", "their", "its"
    );

    /** Từ hạn định thuần túy: không bao giờ kết thúc mệnh đề dù ASR có gắn nhầm dấu phẩy. */
    private static final Set<String> STRICT_DANGLING_TAIL_WORDS = Set.of(
            "a", "an", "the", "my", "your", "our", "their", "every", "its"
    );

    /**
     * Các từ KHÔNG ĐƯỢC nằm ở cuối vế tách khi KHÔNG có dấu ngắt mệnh đề/dấu câu rõ ràng —
     * ngăn tuyệt đối lỗi cắt gãy giữa cụm danh từ, cụm giới từ hoặc trợ động từ + động từ chính.
     */
    private static final Set<String> UNPUNCTUATED_DANGLING_TAIL_WORDS =
            java.util.Collections.unmodifiableSet(new java.util.HashSet<>(java.util.Arrays.asList(
                    "a", "an", "the", "to", "of", "in", "on", "at", "for", "with", "from",
                    "by", "into", "onto", "about", "above", "across", "after", "against", "along", "among",
                    "around", "before", "behind", "below", "beneath", "beside", "between", "beyond", "during",
                    "inside", "near", "outside", "over", "through", "under", "until", "upon", "without",
                    "and", "but", "or", "nor", "so", "yet", "because", "although", "though", "since", "unless",
                    "while", "where", "whereas", "if", "that", "whether", "as", "than",
                    "which", "who", "whom", "whose", "what", "whatever", "whoever",
                    "is", "are", "was", "were", "be", "been", "being", "am",
                    "can", "could", "will", "would", "shall", "should", "may", "might", "must",
                    "do", "does", "did", "have", "has", "had", "need", "ought",
                    "i", "he", "she", "we", "they",
                    "my", "your", "his", "her", "our", "their", "its",
                    "this", "these", "those", "each", "every", "any", "some", "no", "another", "such",
                    "very", "really", "quite", "too", "not", "never", "almost", "nearly",
                    "don't", "doesn't", "didn't", "can't", "couldn't", "won't", "wouldn't", "shouldn't",
                    "isn't", "aren't", "wasn't", "weren't", "haven't", "hasn't", "hadn't",
                    "i'm", "you're", "we're", "they're", "he's", "she's", "it's",
                    "i've", "you've", "we've", "they've", "i'll", "you'll", "we'll", "they'll",
                    "he'll", "she'll", "i'd", "you'd", "we'd", "they'd", "let's", "there's", "that's", "what's"
            )));

    /** Liên từ mở đầu mệnh đề phụ / mệnh đề đối lập (ưu tiên ngắt trước từ này khi câu dài). */
    private static final Set<String> SUBORDINATING_CLAUSE_STARTERS = Set.of(
            "but", "so", "yet", "because", "although", "though", "while", "whereas",
            "when", "whenever", "if", "unless", "since", "until", "once", "whether", "which", "where"
    );

    /** Liên từ đẳng lập nối hai mệnh đề độc lập (đòi hỏi cả 2 vế đủ dài + khoảng nghỉ rõ). */
    private static final Set<String> COORDINATING_CLAUSE_STARTERS = Set.of("and", "or", "nor");

    /** Từ gắn chặt vào danh từ/động từ đi trước — không tự mở đầu câu mới nếu không có dấu câu. */
    private static final Set<String> CONTINUATION_HEAD_WORDS = Set.of(
            "to", "of", "in", "on", "at", "for", "with", "from", "by", "into", "onto", "than", "as"
    );

    /** Nhãn đánh số tiêu đề/mục ("Unit 3.", "Question 1.", "Tip 5.") — luôn đi kèm nội dung phía sau. */
    private static final Set<String> NUMBERED_HEADER_WORDS = Set.of(
            "unit", "lesson", "part", "chapter", "section", "dialogue", "conversation",
            "track", "step", "tip", "question", "point", "rule", "example", "item", "number"
    );

    private static final Set<String> NUMBER_WORDS = Set.of(
            "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten",
            "eleven", "twelve", "first", "second", "third"
    );

    /** Động từ khuyết thiếu / trợ động từ / động từ phổ biến đi ngay sau đại từ chủ ngữ "you"/"it". */
    private static final Set<String> SUBJECT_FOLLOWING_VERBS = Set.of(
            "can", "could", "will", "would", "shall", "should", "may", "might", "must",
            "do", "does", "did", "have", "has", "had", "am", "is", "are", "was", "were",
            "don't", "doesn't", "didn't", "can't", "couldn't", "won't", "wouldn't", "shouldn't",
            "aren't", "isn't", "wasn't", "weren't", "haven't", "hasn't", "hadn't",
            "need", "want", "know", "think", "see", "get", "make", "go", "take", "work", "say"
    );

    private static final String GROQ_TRANSCRIPTION_URL = SttConfig.DEFAULT_GROQ_URL;
    private static final String DEFAULT_GROQ_MODEL = SttConfig.DEFAULT_MODEL;
    private static final int GROQ_TIMEOUT_SECONDS = 180;
    private static final double GROQ_MAX_NO_SPEECH_PROB = 0.6;
    private static final double GROQ_MIN_AVG_LOGPROB = -1.0;

    private final Path uploadDir;
    private final YtDlpOptions ytDlpOptions;
    private final String ffmpegPath;
    private final String groqApiUrl;
    private final String groqApiKey;
    private final String groqModel;
    private final boolean defaultForcedAlignmentEnabled;
    private final Wav2Vec2ForcedAligner forcedAligner;
    @Nullable
    private final DictationRuntimeSettingsService runtimeSettings;
    private final ExecutorService processOutputExecutor = Executors.newCachedThreadPool();
    // HTTP/1.1: Java HttpClient mặc định dùng HTTP/2 và đã gặp lỗi bắt tay chập chờn với
    // Groq/Cloudflare ("Remote host terminated the handshake") ⇒ hạ về HTTP/1.1 cho ổn định.
    private final HttpClient groqHttpClient = HttpClient.newBuilder()
            .version(HttpClient.Version.HTTP_1_1)
            .connectTimeout(Duration.ofSeconds(10))
            .build();
    private final OpenAiCompatibleSttAdapter sttAdapter = new OpenAiCompatibleSttAdapter(OBJECT_MAPPER, groqHttpClient);

    public MediaProcessingService(
            String uploadDir,
            String ytDlpPath,
            String ffmpegPath,
            String groqApiKey,
            String groqModel) {
        this(uploadDir, YtDlpOptions.defaults(ytDlpPath), ffmpegPath, GROQ_TRANSCRIPTION_URL, groqApiKey, groqModel,
                false, "./models/wav2vec2-base-960h-quantized.onnx", false, null);
    }

    @Autowired
    public MediaProcessingService(
            @Value("${app.dictation.upload-dir:./uploads/dictation}") String uploadDir,
            YtDlpOptions ytDlpOptions,
            @Value("${app.dictation.ffmpeg-path:ffmpeg}") String ffmpegPath,
            @Value("${app.dictation.groq-api-url:https://api.groq.com/openai/v1/audio/transcriptions}") String groqApiUrl,
            @Value("${app.dictation.groq-api-key:}") String groqApiKey,
            @Value("${app.dictation.groq-model:whisper-large-v3-turbo}") String groqModel,
            @Value("${app.dictation.forced-alignment.enabled:true}") boolean forcedAlignmentEnabled,
            @Value("${app.dictation.forced-alignment.model-path:./models/wav2vec2-base-960h-quantized.onnx}") String forcedAlignmentModelPath,
            @Value("${app.dictation.forced-alignment.auto-download:true}") boolean forcedAlignmentAutoDownload,
            @Autowired(required = false) @Nullable DictationRuntimeSettingsService runtimeSettings) {
        this.uploadDir = Paths.get(uploadDir).toAbsolutePath().normalize();
        this.ytDlpOptions = ytDlpOptions;
        this.ffmpegPath = ffmpegPath;
        this.groqApiUrl = (groqApiUrl == null || groqApiUrl.isBlank()) ? GROQ_TRANSCRIPTION_URL : groqApiUrl.trim();
        this.groqApiKey = groqApiKey;
        this.groqModel = (groqModel == null || groqModel.isBlank()) ? DEFAULT_GROQ_MODEL : groqModel;
        this.defaultForcedAlignmentEnabled = forcedAlignmentEnabled;
        this.runtimeSettings = runtimeSettings;
        // Luôn bật năng lực căn chỉnh trên aligner khi có runtimeSettings (việc bật/tắt
        // được kiểm tra động mỗi lần xử lý qua isForcedAlignmentEnabled()).
        this.forcedAligner = new Wav2Vec2ForcedAligner(
                Paths.get(forcedAlignmentModelPath),
                forcedAlignmentEnabled || runtimeSettings != null,
                forcedAlignmentAutoDownload);
    }

    @PostConstruct
    void init() {
        try {
            Files.createDirectories(uploadDir);
            log.info("Dictation worker dùng thư mục media {}", uploadDir);
        } catch (IOException e) {
            throw new IllegalStateException("Không thể tạo thư mục media: " + uploadDir, e);
        }
    }

    @PreDestroy
    void shutdown() {
        forcedAligner.close();
        processOutputExecutor.shutdownNow();
    }

    /** Giải mã mp3 → PCM 16 kHz mono đúng MỘT lần để dùng chung cho Wav2Vec2, Silero VAD và RMS valley. */
    private float[] safeDecodePcm16k(Path audioFile) {
        try {
            return decodePcm16k(audioFile);
        } catch (Exception e) {
            log.warn("Giải mã PCM 16 kHz thất bại ({}): {}", audioFile, e.getMessage());
            return new float[0];
        }
    }

    /** VAD lỗi ⇒ coi như không có khoảng lặng; mọi bước sau tự bỏ qua (không đoán bừa). */
    private List<SentenceSilenceSnapper.Silence> safeDetectSilences(float[] pcm16k) {
        if (pcm16k == null || pcm16k.length == 0) {
            return List.of();
        }
        try {
            return SileroVadDetector.detect(pcm16k);
        } catch (Exception e) {
            log.warn("Phát hiện khoảng lặng thất bại, giữ nguyên biên: {}", e.getMessage());
            return List.of();
        }
    }

    /**
     * Bỏ các câu ẢO GIÁC Ở ĐUÔI: cửa sổ nằm TRỌN trong một khoảng lặng ĐỦ DÀI.
     *
     * <p>Whisper hay sinh thêm một mẩu ngắn ("you", "Thank you", "Thanks for watching") ở
     * đoạn outro im lặng. Chỉ xét các câu CUỐI LIÊN TIẾP nên không bao giờ làm mất nội dung
     * giữa bài, và luôn giữ ít nhất câu #1 (intro) theo yêu cầu.
     */
    private List<DictationSentencePayload> dropHallucinatedTail(
            List<DictationSentencePayload> sentences,
            List<SentenceSilenceSnapper.Silence> silences) {
        if (sentences == null || sentences.size() < 2 || silences.isEmpty()) {
            return sentences;
        }
        int end = sentences.size();
        while (end > 1) {
            DictationSentencePayload last = sentences.get(end - 1);
            if (!isHallucinationCandidate(last, silences)) {
                break;
            }
            log.info("Bỏ câu cuối nghi ảo giác (nằm trọn trong khoảng lặng): \"{}\" [{}, {}]",
                    last.transcript(), last.startTime(), last.endTime());
            end--;
        }
        return end == sentences.size() ? sentences : new ArrayList<>(sentences.subList(0, end));
    }

    /**
     * Ảo giác = câu NGẮN nằm trọn trong một khoảng lặng DÀI. Khoảng lặng dài (≥1.5s) loại trừ
     * khả năng đây là câu nói thật (câu nói thật thì VAD đã thấy tiếng); độ dài text chỉ để
     * thêm một lớp chặn nữa.
     */
    private static boolean isHallucinationCandidate(
            DictationSentencePayload sentence, List<SentenceSilenceSnapper.Silence> silences) {
        if (sentence.startTime() == null || sentence.endTime() == null) {
            return false;
        }
        String text = sentence.transcript() == null ? "" : sentence.transcript().trim();
        if (text.isEmpty() || text.split("\\s+").length > MAX_HALLUCINATION_WORDS) {
            return false;
        }
        double start = sentence.startTime();
        double end = sentence.endTime();
        for (SentenceSilenceSnapper.Silence s : silences) {
            if (s.end() - s.start() < MIN_HALLUCINATION_SILENCE_SECONDS) {
                continue;
            }
            // +-0.05s: sau snap, biên câu có thể nhích vài ms vào đúng mép khoảng lặng.
            if (s.start() <= start + 0.05 && s.end() >= end - 0.05) {
                return true;
            }
        }
        return false;
    }

    /**
     * Snap biên câu vào KHOẢNG LẶNG THẬT của audio (Silero VAD) và fallback sang đáy năng lượng
     * RMS khi hai câu nói dính liền — dùng chung luật với api ({@link SentenceSilenceSnapper}).
     */
    private List<DictationSentencePayload> snapToSilence(
            List<DictationSentencePayload> sentences,
            List<SentenceSilenceSnapper.Silence> silences,
            float[] pcm16k) {
        boolean hasPcm = pcm16k != null && pcm16k.length > 0;
        if (sentences == null || sentences.isEmpty() || (silences.isEmpty() && !hasPcm)) {
            return sentences;
        }
        try {
            List<SentenceSilenceSnapper.Bounds> input = new ArrayList<>(sentences.size());
            for (DictationSentencePayload p : sentences) {
                input.add(new SentenceSilenceSnapper.Bounds(
                        p.startTime() == null ? 0.0 : p.startTime(),
                        p.endTime() == null ? 0.0 : p.endTime()));
            }
            List<SentenceSilenceSnapper.Bounds> snapped =
                    SentenceSilenceSnapper.snap(input, silences, pcm16k, true);
            List<DictationSentencePayload> result = new ArrayList<>(sentences.size());
            double[] starts = new double[sentences.size()];
            double[] ends = new double[sentences.size()];
            for (int i = 0; i < sentences.size(); i++) {
                DictationSentencePayload p = sentences.get(i);
                double s = snapped.get(i).start();
                double e = snapped.get(i).end();
                List<DictationWordTiming> wt = p.wordTimings();
                if (wt != null && !wt.isEmpty()) {
                    Double firstW = wt.get(0).start();
                    Double lastW = wt.get(wt.size() - 1).end();
                    // Bảo vệ tuyệt đối mốc từ của Wav2Vec2 + khoảng đệm khởi âm (~160 ms trong khe nghỉ):
                    // Silero VAD thường kích hoạt muộn 50–100 ms ở từ đầu câu đọc nhẹ ("and", "a", "Tip"),
                    // nên không cho bước snap tiến sát hơn minLeadIn so với firstW khi phía trước có khe trống.
                    if (firstW != null) {
                        double prevWordEnd = 0.0;
                        if (i > 0) {
                            List<DictationWordTiming> prevWt = sentences.get(i - 1).wordTimings();
                            if (prevWt != null && !prevWt.isEmpty() && prevWt.get(prevWt.size() - 1).end() != null) {
                                prevWordEnd = prevWt.get(prevWt.size() - 1).end();
                            }
                        }
                        double minLeadIn = Math.min(0.16, Math.max(0.0, (firstW - prevWordEnd) * 0.35));
                        double maxAllowedStart = Math.max(0.0, firstW - minLeadIn);
                        if (s > maxAllowedStart) {
                            s = maxAllowedStart;
                        }
                        if (i > 0 && ends[i - 1] > s) {
                            ends[i - 1] = Math.max(prevWordEnd, s - 0.02);
                        }
                    }
                    if (lastW != null && e < lastW) {
                        e = lastW;
                    }
                }
                if (i == 0) {
                    s = 0.0;
                }
                if (e <= s) {
                    e = s + 0.08;
                }
                starts[i] = Math.round(s * 1000.0) / 1000.0;
                ends[i] = Math.round(e * 1000.0) / 1000.0;
            }
            for (int i = 0; i + 1 < sentences.size(); i++) {
                List<DictationWordTiming> wtCur = sentences.get(i).wordTimings();
                List<DictationWordTiming> wtNxt = sentences.get(i + 1).wordTimings();
                Double lastWCur = (wtCur != null && !wtCur.isEmpty()) ? wtCur.get(wtCur.size() - 1).end() : null;
                Double firstWNxt = (wtNxt != null && !wtNxt.isEmpty()) ? wtNxt.get(0).start() : null;
                if (lastWCur != null && firstWNxt != null && lastWCur <= firstWNxt) {
                    if (ends[i] > firstWNxt) {
                        ends[i] = Math.round(((lastWCur + firstWNxt) / 2.0) * 1000.0) / 1000.0;
                    }
                    if (starts[i + 1] < lastWCur) {
                        starts[i + 1] = Math.round(((lastWCur + firstWNxt) / 2.0) * 1000.0) / 1000.0;
                    }
                }
                if (ends[i] > starts[i + 1]) {
                    double mid = (lastWCur != null && firstWNxt != null && lastWCur <= firstWNxt)
                            ? Math.round(((lastWCur + firstWNxt) / 2.0) * 1000.0) / 1000.0
                            : Math.round(((ends[i] + starts[i + 1]) / 2.0) * 1000.0) / 1000.0;
                    ends[i] = Math.max(starts[i] + 0.02, mid);
                    starts[i + 1] = Math.min(ends[i + 1] - 0.02, mid);
                }
            }
            for (int i = 0; i < sentences.size(); i++) {
                DictationSentencePayload p = sentences.get(i);
                result.add(new DictationSentencePayload(
                        p.orderIndex(), starts[i], ends[i],
                        p.audioUrl(), p.transcript(), p.wordTimings()));
            }
            log.info("VAD+RMS snap: {} khoảng lặng cho {} câu", silences.size(), result.size());
            return result;
        } catch (Exception e) {
            // Không báo import thành công với mốc cũ khi bước sửa biên bị lỗi.
            throw new IllegalStateException("Không căn được biên câu theo audio. Vui lòng kiểm tra và thử lại.", e);
        }
    }

    /** Giải mã file audio sang PCM 16 kHz mono float trong [-1, 1]. */
    private float[] decodePcm16k(Path audioFile) throws Exception {
        if (audioFile == null || !Files.exists(audioFile)) {
            return new float[0];
        }
        ProcessBuilder pb = new ProcessBuilder(
                ffmpegPath, "-hide_banner", "-nostdin", "-v", "error",
                "-i", audioFile.toString(), "-f", "s16le", "-ac", "1", "-ar", "16000", "-");
        pb.redirectError(ProcessBuilder.Redirect.DISCARD);
        Process process = pb.start();
        byte[] raw = drainAndWait(process, 300, "ffmpeg giải mã");
        if (raw.length < 4) {
            return new float[0];
        }
        int count = raw.length / 2;
        float[] samples = new float[count];
        for (int i = 0; i < count; i++) {
            short s = (short) (((raw[2 * i + 1] & 0xFF) << 8) | (raw[2 * i] & 0xFF));
            samples[i] = s / 32768f;
        }
        return samples;
    }

    /**
     * Chuẩn hoá file audio tải lên (hoặc bài tạo thủ công) thành CBR MP3 để trình duyệt
     * seek {@code currentTime} chính xác (không trôi mốc như MP3 VBR).
     */
    public String normalizeStagedAudioToCbrMp3(Long lessonId, String stagedFileName, String outputFileName) {
        if (stagedFileName == null || !stagedFileName.matches("[a-zA-Z0-9._-]+\\.(mp3|wav|ogg|m4a|webm)")) {
            throw new IllegalArgumentException("Nguồn audio không hợp lệ");
        }
        if (outputFileName == null || !outputFileName.matches("[a-zA-Z0-9._-]+\\.mp3")) {
            throw new IllegalArgumentException("Tên file đầu ra không hợp lệ");
        }
        Path directory = lessonDirectory(lessonId);
        Path source = directory.resolve(stagedFileName).normalize();
        Path output = directory.resolve(outputFileName).normalize();
        if (!source.startsWith(directory) || !output.startsWith(directory) || !Files.isRegularFile(source)) {
            throw new IllegalArgumentException("Không tìm thấy file audio nguồn");
        }
        encodeToTrueCbrMp3(source, output, "normalize uploaded audio");
        return "dictation/" + lessonId + "/" + outputFileName;
    }

    /**
     * Mã hoá sang MP3 CBR thuần ({@code -b:a 96k -write_xing 0}, không dùng VBR/Xing header):
     * mọi frame có kích thước byte cố định (313–314 B @ 96 kbps / 44.1 kHz) nên trình duyệt
     * seek {@code HTMLAudioElement.currentTime} khớp tuyệt đối với mốc thời gian thật, không bị
     * trôi 0.5–2 s so với chế độ YouTube Video như MP3 VBR.
     */
    private void encodeToTrueCbrMp3(Path source, Path output, String label) {
        runProcess(new ProcessBuilder(
                ffmpegPath, "-nostdin", "-y", "-protocol_whitelist", "file,pipe",
                "-i", source.toString(),
                "-vn", "-c:a", "libmp3lame", "-b:a", "96k", "-write_xing", "0", "-ac", "1", "-ar", "44100",
                output.toString()), DOWNLOAD_TIMEOUT_SECONDS, label);
        try {
            if (!Files.exists(output) || Files.size(output) == 0) {
                throw new IllegalArgumentException("Audio sau chuẩn hóa không hợp lệ");
            }
            // Nếu vượt ngưỡng 24 MB (giới hạn Groq Whisper 25 MB), hạ về CBR 64 kbps mono 22050 Hz.
            if (Files.size(output) > 24L * 1024 * 1024) {
                runProcess(new ProcessBuilder(
                        ffmpegPath, "-nostdin", "-y", "-protocol_whitelist", "file,pipe",
                        "-i", source.toString(),
                        "-vn", "-c:a", "libmp3lame", "-b:a", "64k", "-write_xing", "0", "-ac", "1", "-ar", "22050",
                        output.toString()), DOWNLOAD_TIMEOUT_SECONDS, label + " (64k)");
            }
            if (!Files.exists(output) || Files.size(output) == 0 || Files.size(output) > 24L * 1024 * 1024) {
                throw new IllegalArgumentException("Audio sau chuẩn hóa vượt quá 24 MB");
            }
        } catch (IOException e) {
            throw new IllegalStateException("Không kiểm tra được file audio sau chuẩn hóa", e);
        }
    }

    /** Đo thời lượng (giây) của một file audio trong thư mục lesson bằng giải mã PCM 16 kHz. */
    public double probeAudioDurationSeconds(Long lessonId, String fileName) {
        if (lessonId == null || fileName == null || !fileName.matches("[a-zA-Z0-9._-]+\\.(mp3|wav|ogg|m4a|webm)")) {
            return 0.0;
        }
        Path directory = lessonDirectory(lessonId);
        Path target = directory.resolve(fileName).normalize();
        if (!target.startsWith(directory) || !Files.isRegularFile(target)) {
            return 0.0;
        }
        float[] pcm = safeDecodePcm16k(target);
        if (pcm.length == 0) {
            return 0.0;
        }
        return Math.round(((double) pcm.length / 16000.0) * 1000.0) / 1000.0;
    }

    /**
     * Đọc hết stdout trên LUỒNG RIÊNG rồi mới {@code waitFor(timeout)} ⇒ timeout có hiệu lực
     * THẬT (trước đây đọc hết trước khi waitFor nên ffmpeg treo là treo consumer), và luôn
     * {@code destroyForcibly()} trong {@code finally} để không rò tiến trình con.
     */
    private static byte[] drainAndWait(Process process, long timeoutSeconds, String label) throws IOException {
        ByteArrayOutputStream sink = new ByteArrayOutputStream();
        Thread drainer = new Thread(() -> {
            try (var in = process.getInputStream()) {
                in.transferTo(sink);
            } catch (IOException ignored) {
                // Tiến trình bị kill ⇒ đọc lỗi là bình thường.
            }
        }, "media-drain");
        drainer.setDaemon(true);
        drainer.start();
        try {
            if (!process.waitFor(timeoutSeconds, java.util.concurrent.TimeUnit.SECONDS)) {
                throw new IOException(label + " quá thời gian " + timeoutSeconds + "s");
            }
            drainer.join();
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new IOException(label + " bị ngắt");
        } finally {
            if (process.isAlive()) {
                process.destroyForcibly();
            }
        }
        return sink.toByteArray();
    }

    public DictationProcessingCompletedMessage process(DictationVideoDownloadMessage message) {
        if (message == null || message.lessonId() == null) {
            return DictationProcessingCompletedMessage.failed(null, null, "Message thiếu lessonId");
        }

        try {
            boolean uploaded = message.uploadedAudio() != null;
            String audioUrl;
            String thumbnailUrl;
            if (uploaded) {
                audioUrl = normalizeStagedAudioToCbrMp3(message.lessonId(), message.uploadedAudio(), "full.mp3");
                thumbnailUrl = null;
            } else {
                validateYoutubeUrl(message.youtubeUrl());
                YoutubeMedia media = downloadYoutubeMedia(message.youtubeUrl(), message.lessonId());
                audioUrl = media.audioUrl();
                thumbnailUrl = media.thumbnailUrl();
            }

            // Luồng nhận dạng duy nhất: Groq/OpenAI-compatible Whisper → Wav2Vec2 CTC Forced Alignment
            // → Silero VAD + RMS valley. Không còn fallback sang phụ đề YouTube (độ lệch mốc quá lớn).
            Path audioFile = lessonDirectory(message.lessonId()).resolve("full.mp3");
            // PCM là bắt buộc cho căn biên âm học. Kiểm tra trước STT để không tốn phí
            // rồi âm thầm lưu mốc chưa được sửa khi giải mã thất bại.
            float[] pcm16k = safeDecodePcm16k(audioFile);
            if (pcm16k.length == 0) {
                throw new IllegalStateException(
                        "Không giải mã được audio để căn mốc câu. Kiểm tra file nguồn và cấu hình ffmpeg rồi thử lại.");
            }
            GroqTranscription groq = transcribeWithGroqDetailed(audioFile);
            if (groq == null || groq.segmentCues().isEmpty()) {
                throw new IllegalStateException(
                        "Không nhận dạng được audio bằng Whisper. Kiểm tra cấu hình STT và thử lại.");
            }

            boolean subtitlesAvailable = true;
            // Transcript lấy từ segment cue; mốc thời gian theo từ lấy từ words[].
            // Tách hai nguồn để transcript KHÔNG bị sai khoảng trắng trước dấu câu.
            List<DictationSentencePayload> sentences =
                    buildSentencesFromCues(groq.segmentCues(), groq.wordCues());
            log.info("Groq Whisper cung cấp {} câu ({} mốc thời gian theo từ) cho lesson {}",
                    sentences.size(), groq.wordCues().size(), message.lessonId());

            // Giải mã PCM 16 kHz ĐÚNG MỘT LẦN cho toàn bộ chuỗi hậu xử lý âm thanh:
            //  1) Wav2Vec2 CTC Forced Alignment — bám sát từng âm vị (~20 ms) thay cho mốc
            //     attention lệch 100–400 ms của Whisper (triệt lỗi âm đuôi lọt sang đầu câu sau);
            //  2) Khóa kép tách câu dài (Ngữ pháp + Âm học Wav2Vec2/PCM) — chỉ tách tại ranh giới
            //     câu/mệnh đề hợp lệ có khe âm thật; nếu nói liền một hơi thì giữ nguyên trọn vẹn;
            //  3) Silero VAD (hysteresis + 100 ms min silence) + đáy năng lượng RMS — đặt điểm cắt
            //     vào đúng khoảng lặng/đáy trầm giữa 2 câu mà không lùi quá ngưỡng cắt từ;
            //  4) bỏ câu ảo giác ở đuôi (outro im lặng).
            var detection = com.example.tnenglish.mediacore.SileroVadEngine.detectChecked(pcm16k);
            List<SentenceSilenceSnapper.Silence> silences = detection.silences().stream()
                    .map(s->new SentenceSilenceSnapper.Silence(s.start(),s.end())).toList();
            sentences = preSplitExtremeSegments(sentences, silences);
            List<DictationSentencePayload> preAligned = sentences;
            List<String> alignmentProblems = List.of("FORCED_ALIGNMENT_DISABLED");
            if (isForcedAlignmentEnabled() && sentences != null && !sentences.isEmpty()) {
                var aligned = forcedAligner.alignDetailed(sentences, pcm16k, true);
                sentences = aligned.sentences();
                alignmentProblems = aligned.problems();
            }
            alignmentProblems = new ArrayList<>(alignmentProblems);
            alignmentProblems.addAll(detection.problems());
            sentences = splitSentencesSafely(sentences, preAligned, silences, pcm16k);
            sentences = snapToSilence(sentences, silences, pcm16k);
            int beforeTailTrim=sentences.size();
            sentences = dropHallucinatedTail(sentences, silences);
            if(sentences.size()!=beforeTailTrim) alignmentProblems.add("TRANSCRIPT_TAIL_REMOVED_REQUIRES_REVIEW");
            if (sentences == null || sentences.isEmpty()) {
                throw new IllegalStateException("Không tách được câu hợp lệ nào từ audio");
            }

            List<MediaSentence> checked = AcousticBoundaryRefiner.refine(toMediaSentences(sentences), pcm16k);
            List<DictationSentencePayload> refined = new ArrayList<>();
            for (int i = 0; i < checked.size(); i++) {
                MediaSentence s = checked.get(i);
                refined.add(new DictationSentencePayload(s.orderIndex(),s.startTime(),s.endTime(),
                        sentences.get(i).audioUrl(),s.transcript(),sentences.get(i).wordTimings()));
            }
            sentences = refined;
            String quality = AudioBoundaryQuality.toJson(AudioBoundaryQuality.inspect(checked, pcm16k, audioFile, alignmentProblems));
            return DictationProcessingCompletedMessage.completed(
                    message.lessonId(), message.userId(), audioUrl, thumbnailUrl, subtitlesAvailable, sentences
            ).withQuality(quality);
        } catch (Exception e) {
            log.error("Xử lý media lesson {} thất bại", message.lessonId(), e);
            return DictationProcessingCompletedMessage.failed(
                    message.lessonId(),
                    message.userId(),
                    safeErrorMessage(e)
            );
        }
    }

    /** Admin preview: stored transcript + existing media only, no download/STT/persistence. */
    public com.example.tnenglish.dictationworker.service.impl.DictationAudioQualityService.Preview previewAlignment(
            Path media, List<DictationSentencePayload> stored) {
        float[] pcm = safeDecodePcm16k(media);
        var detail = forcedAligner.alignDetailed(stored, pcm, true);
        List<MediaSentence> predicted = AcousticBoundaryRefiner.refine(toMediaSentences(detail.sentences()), pcm);
        return new com.example.tnenglish.dictationworker.service.impl.DictationAudioQualityService.Preview(predicted,
                AudioBoundaryQuality.inspect(predicted, pcm, media, detail.problems()));
    }

    /** Chỉ đọc: suy luận đúng một câu với hàng rào ngữ cảnh, không gọi STT hoặc lưu dữ liệu. */
    public com.example.tnenglish.mediacore.SentenceAlignmentPreview.Result previewSentenceAlignment(
            Path media, List<DictationSentencePayload> stored, int index) throws java.io.IOException {
        if (!isForcedAlignmentEnabled()) throw new IllegalStateException("Chức năng căn âm đang tắt");
        float[] pcm = safeDecodePcm16k(media);
        var sentences = toMediaSentences(stored);
        return com.example.tnenglish.mediacore.SentenceAlignmentPreview.create(sentences, index, pcm, media,
                forcedAligner.alignSentenceDetailed(sentences, index, pcm));
    }

    public AudioBoundaryQuality.Report inspectStoredAlignment(Path media, List<DictationSentencePayload> stored) {
        float[] pcm = safeDecodePcm16k(media);
        var detail = forcedAligner.alignDetailed(stored, pcm, true);
        return AudioBoundaryQuality.inspectStored(toMediaSentences(stored),
                new com.example.tnenglish.mediacore.Wav2Vec2Aligner.AlignmentResult(toMediaSentences(detail.sentences()),detail.problems()),pcm,media);
    }

    private static List<MediaSentence> toMediaSentences(List<DictationSentencePayload> sentences) {
        return sentences.stream().map(s -> new MediaSentence(s.orderIndex(), s.startTime(), s.endTime(), s.transcript(),
                s.wordTimings() == null ? List.of() : s.wordTimings().stream()
                        .map(w -> new MediaWordTiming(w.text(), w.start(), w.end())).toList())).toList();
    }

    /**
     * @param cues     cue theo câu — nguồn của TRANSCRIPT (Groq segments[]).
     * @param wordCues cue theo từ — nguồn của MỐC THỜI GIAN (Groq words[]).
     */
    private List<DictationSentencePayload> buildSentencesFromCues(
            List<SubtitleCue> cues,
            List<SubtitleCue> wordCues
    ) {
        boolean hasSeparateWordCues = wordCues != null && !wordCues.isEmpty();
        List<SubtitleCue> cleanWordCues = hasSeparateWordCues ? dedupeOverlappingWordCues(wordCues) : wordCues;
        List<SubtitleCue> preparedCues = hasSeparateWordCues
                ? reconcileSegmentCuesWithWords(cues, cleanWordCues)
                : cues;

        List<SentenceDraft> drafts = cuesToSentenceDrafts(preparedCues, hasSeparateWordCues);
        if (drafts.isEmpty()) {
            return List.of();
        }
        // Nguồn mốc thời gian theo từ: ưu tiên danh sách wordCues riêng (Groq words[]),
        // nếu rỗng thì dùng chính cues (trường hợp caption đã là word-level).
        List<SubtitleCue> timingSource = hasSeparateWordCues ? cleanWordCues : preparedCues;

        List<String> transcripts = drafts.stream().map(SentenceDraft::transcript).toList();
        List<Double> fallbackStarts = drafts.stream().map(SentenceDraft::startTime).toList();
        List<Double> fallbackEnds = drafts.stream().map(SentenceDraft::endTime).toList();

        List<SentenceBoundaryRefiner.WordTiming> globalWords = new ArrayList<>();
        for (SubtitleCue cue : timingSource) {
            if (cue == null || cue.text() == null || cue.text().isBlank()) {
                continue;
            }
            if (!(cue.endTime() > cue.startTime())) {
                continue;
            }
            globalWords.add(new SentenceBoundaryRefiner.WordTiming(cue.text(), cue.startTime(), cue.endTime()));
        }

        // Siết biên câu về đúng biên lời nói: gán mốc từ theo THỨ TỰ TOKEN (không theo
        // chồng lấn cửa sổ — vì cửa sổ segment chính là thứ đang sai), giữ intro ở câu đầu.
        SentenceBoundaryRefiner.Result refined = SentenceBoundaryRefiner.refine(
                transcripts, globalWords, fallbackStarts, fallbackEnds, true);

        List<DictationSentencePayload> result = new ArrayList<>(drafts.size());
        for (int i = 0; i < drafts.size(); i++) {
            SentenceDraft draft = drafts.get(i);
            SentenceBoundaryRefiner.Bounds bounds = refined.bounds().get(i);
            result.add(new DictationSentencePayload(
                    draft.orderIndex(),
                    bounds.start(),
                    bounds.end(),
                    null,
                    draft.transcript(),
                    refined.wordTimingsPerSentence().get(i).stream()
                            .map(w -> new DictationWordTiming(w.text(), w.start(), w.end()))
                            .toList()
            ));
        }

        log.info("Siết biên câu: gán {}/{} mốc từ, {} cặp chồng lấn mốc từ, {} câu thiếu mốc từ",
                refined.assigned(), refined.totalWords(), refined.overlapPairs(),
                refined.sentencesWithoutWords());
        return result;
    }

    /**
     * Tách sơ bộ các đoạn dài (>= 18 từ hoặc >= 12 s) tại các khoảng lặng lớn (>= 0.70 s, đo cả từ
     * mốc từ Whisper lẫn khoảng lặng Silero VAD thật do Whisper thường nuốt khoảng lặng vào độ rộng
     * của một từ) trước khi chạy Wav2Vec2 để mỗi cửa sổ CTC bám sát đúng vùng sóng âm.
     */
    private List<DictationSentencePayload> preSplitExtremeSegments(
            List<DictationSentencePayload> sentences,
            List<SentenceSilenceSnapper.Silence> silences
    ) {
        if (sentences == null || sentences.isEmpty()) {
            return sentences;
        }
        List<DictationSentencePayload> out = new ArrayList<>(sentences.size());
        for (int si = 0; si < sentences.size(); si++) {
            DictationSentencePayload s = sentences.get(si);
            List<DictationWordTiming> wt = s.wordTimings();
            String transcript = s.transcript() == null ? "" : s.transcript().trim();
            String[] words = transcript.isEmpty() ? new String[0] : transcript.split("\\s+");
            double dur = spokenDuration(wt, 0, words.length, s.startTime(), s.endTime());

            boolean needsPreSplit = (words.length >= 18 || dur >= 12.0)
                    && wt != null && wt.size() == words.length;
            if (!needsPreSplit) {
                out.add(new DictationSentencePayload(
                        out.size(), s.startTime(), s.endTime(), s.audioUrl(), transcript, wt));
                continue;
            }

            List<DictationWordTiming> adjustedWt = new ArrayList<>(wt);
            var expressions = com.example.tnenglish.mediacore.SpokenTextNormalizer.spans(transcript);
            int chunkStart = 0;
            for (int w = 0; w + 1 < words.length; w++) {
                if (!com.example.tnenglish.mediacore.SpokenTextNormalizer.canSplit(expressions, w + 1)) continue;
                double wStart = adjustedWt.get(w).start() != null ? adjustedWt.get(w).start() : 0.0;
                double wEnd = adjustedWt.get(w).end() != null ? adjustedWt.get(w).end() : wStart;
                double nextStart = adjustedWt.get(w + 1).start() != null ? adjustedWt.get(w + 1).start() : wEnd;
                double nextEnd = adjustedWt.get(w + 1).end() != null ? adjustedWt.get(w + 1).end() : nextStart;
                double gap = nextStart - wEnd;
                int chunkWords = w - chunkStart + 1;
                int remainingWords = words.length - (w + 1);
                boolean terminalHere = hasTerminalPunctuation(words[w])
                        && !isAbbreviation(words[w])
                        && !isNumberedHeaderAt(words, w);
                boolean clauseHere = hasClausePunctuation(words[w]);

                boolean nonOverlappingWhisperBounds = nextStart >= wEnd - 0.02;
                SentenceSilenceSnapper.Silence vadGap = nonOverlappingWhisperBounds
                        ? findInteriorSilence(
                                silences, wStart + 0.12, nextEnd - 0.12, clauseHere || terminalHere ? 0.65 : 0.85)
                        : null;

                boolean splitByWordGap = nonOverlappingWhisperBounds
                        && !isStrictDanglingTailWord(words[w])
                        && !isSubjectBeforeVerb(words[w], words[w + 1])
                        && ((terminalHere && gap >= 0.35 && chunkWords >= 3 && remainingWords >= 3)
                            || (!isNonTerminalTailWord(words[w]) && gap >= 0.75 && chunkWords >= 5 && remainingWords >= 5));
                boolean splitByVad = vadGap != null
                        && !isStrictDanglingTailWord(words[w])
                        && !isSubjectBeforeVerb(words[w], words[w + 1])
                        && (clauseHere || terminalHere || !isNonTerminalTailWord(words[w]))
                        && chunkWords >= 5
                        && remainingWords >= 5;

                if (splitByWordGap || splitByVad) {
                    if (vadGap != null) {
                        DictationWordTiming curW = adjustedWt.get(w);
                        DictationWordTiming nxtW = adjustedWt.get(w + 1);
                        double clampedCurEnd = Math.max(wStart + 0.08, Math.min(wEnd, vadGap.start() + 0.04));
                        double clampedNxtStart = Math.min(nextEnd - 0.08, Math.max(nextStart, vadGap.end() - 0.04));
                        adjustedWt.set(w, new DictationWordTiming(curW.text(), curW.start(), clampedCurEnd));
                        adjustedWt.set(w + 1, new DictationWordTiming(nxtW.text(), clampedNxtStart, nxtW.end()));
                    }
                    emitSubSentence(out, si == 0 && chunkStart == 0, s, words, adjustedWt, chunkStart, w + 1);
                    chunkStart = w + 1;
                }
            }
            emitSubSentence(out, si == 0 && chunkStart == 0, s, words, adjustedWt, chunkStart, words.length);
        }
        return out;
    }

    private static SentenceSilenceSnapper.Silence findInteriorSilence(
            List<SentenceSilenceSnapper.Silence> silences,
            double windowStart,
            double windowEnd,
            double minDuration
    ) {
        if (silences == null || silences.isEmpty() || windowEnd <= windowStart) {
            return null;
        }
        SentenceSilenceSnapper.Silence best = null;
        double bestDur = 0.0;
        for (SentenceSilenceSnapper.Silence s : silences) {
            double dur = s.end() - s.start();
            if (dur < minDuration || dur > SentenceSilenceSnapper.MAX_BOUNDARY_SILENCE_SECONDS) {
                continue;
            }
            if (s.start() >= windowStart && s.end() <= windowEnd && dur > bestDur) {
                bestDur = dur;
                best = s;
            }
        }
        return best;
    }

    /**
     * Tách câu khóa kép (Ngữ pháp + Âm học) chạy SAU {@link Wav2Vec2ForcedAligner} và TRƯỚC
     * {@link #snapToSilence}:
     * <ol>
     *   <li>Tách các câu bị gộp chung trong 1 cue (dấu kết thúc câu {@code . ! ?} giữa câu hoặc
     *       khoảng lặng lớn {@code >= 0.85s} giữa tiêu đề và lời thoại, ví dụ "Unit 3. Growing Roses"
     *       + "Excuse me, ma'am.").</li>
     *   <li>Với câu dài ({@code >= 14 từ} hoặc thời lượng nói {@code >= 8.0s}), tìm điểm ngắt mệnh đề
     *       tối ưu (dấu {@code , ; : —} hoặc trước liên từ mệnh đề {@code but, because, although, when,
     *       while, which, and...}) có khe âm vị thật trên sóng âm.</li>
     *   <li>Nguyên tắc an toàn tuyệt đối: nếu người nói đọc liền một hơi không có cả ranh giới ngữ pháp
     *       hợp lệ lẫn khe âm học an toàn, GIỮ NGUYÊN câu gốc — tuyệt đối không cắt ép gây lệch âm
     *       hoặc gãy nghĩa câu.</li>
     * </ol>
     */
    List<DictationSentencePayload> splitSentencesSafely(
            List<DictationSentencePayload> sentences,
            List<DictationSentencePayload> preAligned,
            List<SentenceSilenceSnapper.Silence> silences,
            float[] pcm16k
    ) {
        if (sentences == null || sentences.isEmpty()) {
            return sentences;
        }
        List<DictationSentencePayload> out = new ArrayList<>(sentences.size());
        for (int si = 0; si < sentences.size(); si++) {
            DictationSentencePayload s = sentences.get(si);
            List<DictationWordTiming> wt = s.wordTimings();
            String transcript = s.transcript() == null ? "" : s.transcript().trim();
            String[] words = transcript.isEmpty() ? new String[0] : transcript.split("\\s+");

            if (words.length < 5 || wt == null || wt.size() != words.length) {
                out.add(new DictationSentencePayload(
                        out.size(), s.startTime(), s.endTime(), s.audioUrl(), transcript, wt));
                continue;
            }

            boolean wav2vecAligned = preAligned != null
                    && si < preAligned.size()
                    && preAligned.get(si).wordTimings() != wt;

            // Pha 1: Tách các ranh giới CÂU ĐỘC LẬP bị gộp trong cùng 1 segment (dấu . ! ? ở giữa
            // hoặc khoảng lặng lớn >= 0.85s giữa tiêu đề và câu thoại).
            List<int[]> sentenceSpans = splitMergedFullSentences(words, wt, silences, wav2vecAligned);

            // Pha 2: Trên từng câu đơn, nếu vẫn dài (>= 14 từ hoặc >= 8s lời nói), tách đệ quy theo
            // điểm ngắt mệnh đề + khe âm học có điểm cân bằng tốt nhất.
            for (int[] span : sentenceSpans) {
                splitClauseSpanRecursively(
                        out, si == 0, s, words, wt, silences, pcm16k, wav2vecAligned, span[0], span[1]);
            }
        }
        if (out.size() != sentences.size()) {
            log.info("Khóa kép tách câu an toàn: {} câu gốc → {} câu chuẩn nhịp nghe",
                    sentences.size(), out.size());
        }
        return out;
    }

    private List<int[]> splitMergedFullSentences(
            String[] words,
            List<DictationWordTiming> wt,
            List<SentenceSilenceSnapper.Silence> silences,
            boolean wav2vecAligned
    ) {
        List<int[]> spans = new ArrayList<>();
        var expressions = com.example.tnenglish.mediacore.SpokenTextNormalizer.spans(String.join(" ",words));
        int chunkStart = 0;
        for (int w = 0; w + 1 < words.length; w++) {
            if (!com.example.tnenglish.mediacore.SpokenTextNormalizer.canSplit(expressions, w + 1)) continue;
            Double wEndObj = wt.get(w).end();
            Double nextStartObj = wt.get(w + 1).start();
            if (wEndObj == null || nextStartObj == null || nextStartObj < wEndObj) {
                continue;
            }
            double wEnd = wEndObj;
            double nextStart = nextStartObj;
            double gap = nextStart - wEnd;
            int chunkWords = w - chunkStart + 1;
            int remainingWords = words.length - (w + 1);

            boolean terminalPunct = hasTerminalPunctuation(words[w]);
            boolean numberedHeaderHere = isNumberedHeaderAt(words, w);
            if (remainingWords < 3
                    || isAbbreviation(words[w])
                    || numberedHeaderHere
                    || isStrictDanglingTailWord(words[w])
                    || isSubjectBeforeVerb(words[w], words[w + 1])
                    || (!terminalPunct && isNonTerminalTailWord(words[w]))) {
                continue;
            }

            boolean nextStartsNumberedHeader = (w + 2 < words.length) && isNumberedHeaderAt(words, w + 2);
            double minPunctGap = (chunkWords == 2)
                    ? (nextStartsNumberedHeader ? 0.25 : 0.45)
                    : (wav2vecAligned ? 0.22 : 0.32);
            boolean validPunctSplit = terminalPunct
                    && chunkWords >= 2
                    && (gap >= minPunctGap
                        || overlapsSilence(silences, wEnd, nextStart, chunkWords == 2 ? 0.35 : 0.25));

            boolean majorSilenceSplit = !isContinuationHeadWord(words[w + 1])
                    && ((chunkWords >= 3 && (gap >= 0.78 || overlapsSilence(silences, wEnd, nextStart, 0.65)))
                        || (chunkWords == 2 && (gap >= 0.90 || overlapsSilence(silences, wEnd, nextStart, 0.75)))
                        || (chunkWords >= 2 && nextStartsNumberedHeader && gap >= 0.35));

            if (validPunctSplit || majorSilenceSplit) {
                spans.add(new int[]{chunkStart, w + 1});
                chunkStart = w + 1;
            }
        }
        spans.add(new int[]{chunkStart, words.length});
        return spans;
    }

    private void splitClauseSpanRecursively(
            List<DictationSentencePayload> out,
            boolean isFirstOriginalSentence,
            DictationSentencePayload original,
            String[] words,
            List<DictationWordTiming> wt,
            List<SentenceSilenceSnapper.Silence> silences,
            float[] pcm16k,
            boolean wav2vecAligned,
            int from,
            int to
    ) {
        int spanWords = to - from;
        double spanDur = spokenDuration(wt, from, to, original.startTime(), original.endTime());
        if (spanWords < CLAUSE_SPLIT_TRIGGER_WORDS && spanDur < CLAUSE_SPLIT_TRIGGER_SECONDS) {
            emitSubSentence(out, isFirstOriginalSentence && from == 0, original, words, wt, from, to);
            return;
        }

        int bestCut = -1;
        double bestScore = Double.NEGATIVE_INFINITY;

        for (int w = from + MIN_CLAUSE_SPLIT_WORDS - 1; w <= to - MIN_CLAUSE_SPLIT_WORDS - 1; w++) {
            double score = scoreClauseBoundary(
                    words, wt, silences, pcm16k, wav2vecAligned, from, to, w, spanWords, spanDur);
            if (score > bestScore) {
                bestScore = score;
                bestCut = w;
            }
        }

        if (bestCut < 0) {
            // Không có điểm ngắt nào đồng thời thỏa mãn ngữ pháp + khe âm học ⇒ giữ nguyên câu!
            emitSubSentence(out, isFirstOriginalSentence && from == 0, original, words, wt, from, to);
            return;
        }

        splitClauseSpanRecursively(
                out, isFirstOriginalSentence, original, words, wt, silences, pcm16k, wav2vecAligned, from, bestCut + 1);
        splitClauseSpanRecursively(
                out, false, original, words, wt, silences, pcm16k, wav2vecAligned, bestCut + 1, to);
    }

    private double scoreClauseBoundary(
            String[] words,
            List<DictationWordTiming> wt,
            List<SentenceSilenceSnapper.Silence> silences,
            float[] pcm16k,
            boolean wav2vecAligned,
            int from,
            int to,
            int w,
            int spanWords,
            double spanDur
    ) {
        if (!com.example.tnenglish.mediacore.SpokenTextNormalizer.canSplit(
                com.example.tnenglish.mediacore.SpokenTextNormalizer.spans(String.join(" ",words)),w+1))
            return Double.NEGATIVE_INFINITY;
        Double wEndObj = wt.get(w).end();
        Double nextStartObj = wt.get(w + 1).start();
        if (wEndObj == null || nextStartObj == null) {
            return Double.NEGATIVE_INFINITY;
        }
        double wEnd = wEndObj;
        double nextStart = nextStartObj;
        double gap = nextStart - wEnd;
        if (gap < 0.02) {
            return Double.NEGATIVE_INFINITY;
        }

        boolean clausePunct = hasClausePunctuation(words[w]);
        if (isAbbreviation(words[w])
                || isStrictDanglingTailWord(words[w])
                || isSubjectBeforeVerb(words[w], words[w + 1])
                || (!clausePunct && isNonTerminalTailWord(words[w]))) {
            return Double.NEGATIVE_INFINITY;
        }

        int leftWords = w - from + 1;
        int rightWords = to - (w + 1);
        boolean silenceBacked = overlapsSilence(silences, wEnd, nextStart, 0.24);
        boolean energyValley = hasAcousticValley(pcm16k, wEnd, nextStart);

        boolean subordNext = isSubordinatingStarter(words, w + 1, to);
        boolean coordNext = isCoordinatingStarter(words[w + 1]);

        double baseScore = Double.NEGATIVE_INFINITY;

        // Ngưỡng âm học nghiêm ngặt: chỉ tách mệnh đề khi có khoảng nghỉ nghe rõ (>= 280–420 ms)
        // kèm khoảng lặng VAD hoặc đáy năng lượng RMS thật. Nếu người nói đọc lướt nối âm trong 1 hơi
        // (vd "questions, good answers, and even...", "products and want..."), giữ nguyên cả câu
        // để không bao giờ cắt mất nguyên âm/phụ âm đầu của từ nối ("and", "or", "a").
        if (clausePunct) {
            boolean acousticOk = wav2vecAligned
                    ? (silenceBacked || (gap >= 0.28 && energyValley))
                    : (gap >= 0.35 || silenceBacked);
            if (acousticOk && gap >= 0.22) {
                baseScore = 100.0 + (subordNext || coordNext ? 14.0 : 0.0);
            }
        } else if (subordNext) {
            boolean acousticOk = wav2vecAligned
                    ? (silenceBacked || (gap >= 0.30 && energyValley))
                    : (gap >= 0.38 || silenceBacked);
            if (acousticOk && gap >= 0.25) {
                baseScore = 84.0;
            }
        } else if (coordNext && leftWords >= 6 && rightWords >= 6) {
            boolean acousticOk = wav2vecAligned
                    ? (silenceBacked || (gap >= 0.38 && energyValley))
                    : (gap >= 0.45 || silenceBacked);
            if (acousticOk && gap >= 0.32) {
                baseScore = 70.0;
            }
        } else if ((spanWords >= 18 || spanDur >= 10.5)
                && leftWords >= 6
                && rightWords >= 6
                && !isContinuationHeadWord(words[w + 1])) {
            boolean acousticOk = wav2vecAligned
                    ? ((gap >= 0.45 && energyValley) || silenceBacked)
                    : (gap >= 0.55 || silenceBacked);
            if (acousticOk && gap >= 0.38) {
                baseScore = 54.0;
            }
        }

        if (!Double.isFinite(baseScore)) {
            return Double.NEGATIVE_INFINITY;
        }

        double pauseBonus = Math.min(gap, 0.80) * 30.0 + (silenceBacked ? 8.0 : 0.0);
        double balancePenalty = Math.abs(leftWords - rightWords) * 1.6;
        double sweetSpotBonus = (leftWords >= 6 && leftWords <= 12) ? 8.0 : 0.0;
        return baseScore + pauseBonus + sweetSpotBonus - balancePenalty;
    }

    private static double spokenDuration(
            List<DictationWordTiming> wt,
            int from,
            int to,
            Double fallbackStart,
            Double fallbackEnd
    ) {
        if (wt != null && from >= 0 && to <= wt.size() && from < to) {
            Double first = wt.get(from).start();
            Double last = wt.get(to - 1).end();
            if (first != null && last != null && last > first) {
                return last - first;
            }
        }
        if (fallbackStart != null && fallbackEnd != null && fallbackEnd > fallbackStart) {
            return fallbackEnd - fallbackStart;
        }
        return 0.0;
    }

    private static boolean overlapsSilence(
            List<SentenceSilenceSnapper.Silence> silences,
            double wEnd,
            double nextStart,
            double minDuration
    ) {
        if (silences == null || silences.isEmpty()) {
            return false;
        }
        for (SentenceSilenceSnapper.Silence s : silences) {
            double dur = s.end() - s.start();
            if (dur < minDuration || dur > SentenceSilenceSnapper.MAX_BOUNDARY_SILENCE_SECONDS) {
                continue;
            }
            if (s.start() <= nextStart + 0.04 && s.end() >= wEnd - 0.04) {
                return true;
            }
        }
        return false;
    }

    /**
     * Kiểm tra đáy năng lượng âm học trực tiếp trên PCM 16 kHz tại khe giữa 2 từ:
     * biên chỉ hợp lệ khi RMS tại điểm cắt thấp hơn rõ rệt (<= 55%) so với tiếng nói hai bên,
     * đảm bảo không bao giờ cắt ngang nguyên âm/phụ âm nối âm (liaison).
     */
    private static boolean hasAcousticValley(float[] pcm16k, double wEnd, double nextStart) {
        if (pcm16k == null || pcm16k.length < 16000 / 2) {
            return false;
        }
        double mid = (wEnd + nextStart) / 2.0;
        double leftRms = rmsInWindow(pcm16k, Math.max(0.0, wEnd - 0.20), Math.max(0.0, wEnd - 0.02));
        double rightRms = rmsInWindow(pcm16k, nextStart + 0.02, nextStart + 0.20);
        double midRms = rmsInWindow(pcm16k, Math.max(0.0, mid - 0.025), mid + 0.025);
        double ref = Math.min(leftRms, rightRms);
        if (ref <= 1e-4) {
            return false;
        }
        return midRms <= ref * 0.55;
    }

    private static double rmsInWindow(float[] pcm16k, double fromSec, double toSec) {
        int start = Math.max(0, Math.min(pcm16k.length, (int) Math.floor(fromSec * 16000.0)));
        int end = Math.max(start, Math.min(pcm16k.length, (int) Math.ceil(toSec * 16000.0)));
        if (end - start < 80) {
            return 0.0;
        }
        double sumSq = 0.0;
        for (int i = start; i < end; i++) {
            double v = pcm16k[i];
            sumSq += v * v;
        }
        return Math.sqrt(sumSq / (end - start));
    }

    private static boolean hasClausePunctuation(String word) {
        if (word == null || word.isBlank()) {
            return false;
        }
        return CLAUSE_PUNCTUATION_PATTERN.matcher(word.trim()).matches();
    }

    private static String stripWordPunctuation(String word) {
        if (word == null || word.isBlank()) {
            return "";
        }
        return word.trim()
                .replace('’', '\'')
                .replace('‘', '\'')
                .replaceAll("^[^\\p{L}\\p{N}]+|[^\\p{L}\\p{N}']+$", "")
                .toLowerCase(java.util.Locale.ROOT);
    }

    private static boolean isStrictDanglingTailWord(String word) {
        String clean = stripWordPunctuation(word);
        return clean.isEmpty() || STRICT_DANGLING_TAIL_WORDS.contains(clean);
    }

    private static boolean isSubjectBeforeVerb(String word, String nextWord) {
        if (hasAnyPunctuation(word)) {
            return false;
        }
        String cur = stripWordPunctuation(word);
        if (!"you".equals(cur) && !"it".equals(cur)) {
            return false;
        }
        String nxt = stripWordPunctuation(nextWord);
        return SUBJECT_FOLLOWING_VERBS.contains(nxt);
    }

    private static boolean isNonTerminalTailWord(String word) {
        String clean = stripWordPunctuation(word);
        return clean.isEmpty() || UNPUNCTUATED_DANGLING_TAIL_WORDS.contains(clean);
    }

    private static boolean isContinuationHeadWord(String word) {
        String clean = stripWordPunctuation(word);
        return !clean.isEmpty() && CONTINUATION_HEAD_WORDS.contains(clean);
    }

    private static boolean isSubordinatingStarter(String[] words, int idx, int to) {
        String clean = stripWordPunctuation(words[idx]);
        if (SUBORDINATING_CLAUSE_STARTERS.contains(clean)) {
            return true;
        }
        if ("even".equals(clean) && idx + 1 < to) {
            String next = stripWordPunctuation(words[idx + 1]);
            return "though".equals(next) || "if".equals(next);
        }
        return false;
    }

    private static boolean isCoordinatingStarter(String word) {
        return COORDINATING_CLAUSE_STARTERS.contains(stripWordPunctuation(word));
    }

    private static boolean isNumberedHeaderAt(String[] words, int idx) {
        if (words == null || idx < 1 || idx >= words.length) {
            return false;
        }
        String prev = stripWordPunctuation(words[idx - 1]);
        if (!NUMBERED_HEADER_WORDS.contains(prev)) {
            return false;
        }
        String cur = stripWordPunctuation(words[idx]);
        return cur.matches("\\d+") || NUMBER_WORDS.contains(cur);
    }

    private static boolean isStandaloneNumberedHeader(String phrase) {
        if (phrase == null || phrase.isBlank()) {
            return false;
        }
        String[] tokens = phrase.trim().split("\\s+");
        return tokens.length == 2 && isNumberedHeaderAt(tokens, 1);
    }

    /**
     * Loại bỏ từ bị nhân đôi ở đúng mép cửa sổ trượt 30 s của Whisper (hai mốc từ cùng gốc chữ
     * nhưng thời gian chồng lấn nhau, ví dụ {@code today. [26.78..27.30]} + {@code today. [27.00..27.32]}).
     */
    private List<SubtitleCue> dedupeOverlappingWordCues(List<SubtitleCue> wordCues) {
        if (wordCues == null || wordCues.size() < 2) {
            return wordCues;
        }
        List<SubtitleCue> out = new ArrayList<>(wordCues.size());
        for (SubtitleCue cur : wordCues) {
            if (cur == null || cur.text() == null || cur.text().isBlank() || !(cur.endTime() > cur.startTime())) {
                continue;
            }
            if (!out.isEmpty()) {
                SubtitleCue prev = out.get(out.size() - 1);
                String prevStem = stripWordPunctuation(prev.text());
                String curStem = stripWordPunctuation(cur.text());
                if (!prevStem.isEmpty()
                        && prevStem.equals(curStem)
                        && cur.startTime() < prev.endTime() - 0.02) {
                    String mergedText = hasAnyPunctuation(prev.text()) ? prev.text() : cur.text();
                    out.set(out.size() - 1, new SubtitleCue(
                            Math.min(prev.startTime(), cur.startTime()),
                            Math.max(prev.endTime(), cur.endTime()),
                            mergedText));
                    continue;
                }
            }
            out.add(cur);
        }
        return out;
    }

    /**
     * Đồng bộ hai tầng {@code segments[]} và {@code words[]} của Whisper:
     * <ol>
     *   <li>Khử từ lặp tại ranh giới 2 segment liên tiếp (lỗi trượt cửa sổ 30 s của Whisper,
     *       ví dụ {@code "...again today." | "today. If this is..."} hoặc {@code "...my strength is" | "is communication"}).</li>
     *   <li>Khôi phục dấu câu ({@code . ! ? , ; :}) và dạng rút gọn có dấu nháy ({@code I'm, you're, he's...})
     *       mà {@code segments[]} đôi khi làm rơi ở các đoạn dài nhưng {@code words[]} vẫn giữ đầy đủ.</li>
     * </ol>
     */
    private List<SubtitleCue> reconcileSegmentCuesWithWords(
            List<SubtitleCue> cues,
            List<SubtitleCue> wordCues
    ) {
        if (cues == null || cues.isEmpty() || wordCues == null || wordCues.isEmpty()) {
            return cues;
        }
        List<SubtitleCue> cleaned = new ArrayList<>(cues.size());
        for (SubtitleCue c : cues) {
            if (c == null) continue;
            String text = cleanText(c.text());
            if (text.isBlank() || !(c.endTime() > c.startTime()) || c.startTime() < 0) {
                continue;
            }
            if (!cleaned.isEmpty()) {
                SubtitleCue prev = cleaned.get(cleaned.size() - 1);
                if (c.startTime() - prev.endTime() <= 0.45) {
                    String[] prevTokens = prev.text().split("\\s+");
                    String[] curTokens = text.split("\\s+");
                    String prevLast = stripWordPunctuation(prevTokens[prevTokens.length - 1]);
                    String curFirst = stripWordPunctuation(curTokens[0]);
                    if (!prevLast.isEmpty() && prevLast.equals(curFirst) && curTokens.length > 1) {
                        int segStemCount = 0;
                        for (String t : prevTokens) {
                            if (prevLast.equals(stripWordPunctuation(t))) segStemCount++;
                        }
                        for (String t : curTokens) {
                            if (prevLast.equals(stripWordPunctuation(t))) segStemCount++;
                        }
                        int wordStemCount = 0;
                        for (SubtitleCue wc : wordCues) {
                            if (wc.endTime() >= prev.startTime() - 0.15
                                    && wc.startTime() <= c.endTime() + 0.15
                                    && prevLast.equals(stripWordPunctuation(wc.text()))) {
                                wordStemCount++;
                            }
                        }
                        if (segStemCount > wordStemCount && wordStemCount > 0) {
                            text = String.join(" ", java.util.Arrays.copyOfRange(curTokens, 1, curTokens.length));
                        }
                    }
                }
            }
            cleaned.add(new SubtitleCue(c.startTime(), c.endTime(), restoreWordLevelPunctuation(text, c, wordCues)));
        }
        return cleaned;
    }

    private String restoreWordLevelPunctuation(String segText, SubtitleCue seg, List<SubtitleCue> wordCues) {
        String[] segTokens = segText.trim().split("\\s+");
        if (segTokens.length == 0) {
            return segText;
        }
        List<String> winWords = new ArrayList<>();
        for (SubtitleCue wc : wordCues) {
            double mid = (wc.startTime() + wc.endTime()) / 2.0;
            if (mid >= seg.startTime() - 0.08 && mid <= seg.endTime() + 0.08) {
                String t = wc.text().trim();
                if (!t.isEmpty() && !t.contains(" ")) {
                    winWords.add(t);
                }
            }
        }
        if (winWords.isEmpty()) {
            return segText;
        }

        int n = segTokens.length;
        int m = winWords.size();
        int[][] dp = new int[n + 1][m + 1];
        for (int i = n - 1; i >= 0; i--) {
            for (int j = m - 1; j >= 0; j--) {
                if (tokensCompatibleForEnrichment(segTokens[i], winWords.get(j))) {
                    dp[i][j] = dp[i + 1][j + 1] + 1;
                } else {
                    dp[i][j] = Math.max(dp[i + 1][j], dp[i][j + 1]);
                }
            }
        }
        int i = 0;
        int j = 0;
        String[] enriched = segTokens.clone();
        while (i < n && j < m) {
            String sTok = segTokens[i];
            String wTok = winWords.get(j);
            if (tokensCompatibleForEnrichment(sTok, wTok)) {
                boolean allowTerminalPunct = (i == n - 1)
                        || Character.isUpperCase(segTokens[i + 1].charAt(0))
                        || Character.isDigit(segTokens[i + 1].charAt(0));
                enriched[i] = mergeSegmentAndWordToken(sTok, wTok, allowTerminalPunct);
                i++;
                j++;
            } else if (dp[i + 1][j] >= dp[i][j + 1]) {
                i++;
            } else {
                j++;
            }
        }
        return String.join(" ", enriched);
    }

    private static boolean tokensCompatibleForEnrichment(String segTok, String wordTok) {
        String a = stripWordPunctuation(segTok);
        String b = stripWordPunctuation(wordTok);
        if (a.isEmpty() || b.isEmpty()) {
            return false;
        }
        if (a.equals(b)) {
            return true;
        }
        // Whisper segment đôi khi nuốt hậu tố rút gọn ('m, 're, 's, 've, 'll, 'd) dù words[] có đủ.
        int apo = b.indexOf('\'');
        if (apo > 0) {
            String stem = b.substring(0, apo);
            String suffix = b.substring(apo);
            if (a.equals(stem) && Set.of("'m", "'re", "'s", "'ve", "'ll", "'d").contains(suffix)) {
                return true;
            }
        }
        return false;
    }

    private static String mergeSegmentAndWordToken(String segTok, String wordTok, boolean allowTerminalPunct) {
        String a = stripWordPunctuation(segTok);
        String b = stripWordPunctuation(wordTok);
        String base = segTok;
        if (!a.equals(b) && b.contains("'")) {
            // Khôi phục dạng rút gọn (vd "i" -> "I'm", "you" -> "you're")
            base = wordTok.replaceAll("[.,!?;:]+$", "");
            if ("i'm".equalsIgnoreCase(base) || base.toLowerCase(java.util.Locale.ROOT).startsWith("i'")) {
                base = "I" + base.substring(1);
            } else if (Character.isUpperCase(segTok.charAt(0)) && Character.isLowerCase(base.charAt(0))) {
                base = Character.toUpperCase(base.charAt(0)) + base.substring(1);
            }
        }
        if (!hasAnyPunctuation(base) && hasAnyPunctuation(wordTok)) {
            Matcher pm = Pattern.compile("([.,!?;:]+)$").matcher(wordTok.trim());
            if (pm.find()) {
                String punct = pm.group(1);
                boolean isTerminal = punct.contains(".") || punct.contains("!") || punct.contains("?");
                if (!isTerminal || allowTerminalPunct) {
                    base = base + punct;
                }
            }
        }
        return base;
    }

    private static boolean hasAnyPunctuation(String token) {
        return token != null && token.matches(".*[.,!?;:…][\"'”’)]?$");
    }

    private void emitSubSentence(
            List<DictationSentencePayload> out,
            boolean keepIntroStart,
            DictationSentencePayload original,
            String[] words,
            List<DictationWordTiming> wt,
            int from,
            int to
    ) {
        if (to <= from) return;
        StringBuilder sb = new StringBuilder();
        for (int i = from; i < to; i++) {
            if (i > from) sb.append(' ');
            sb.append(words[i]);
        }
        List<DictationWordTiming> subTimings = new ArrayList<>(wt.subList(from, to));
        double firstWordStart = subTimings.get(0).start() != null ? subTimings.get(0).start() : original.startTime();
        double lastWordEnd = subTimings.get(subTimings.size() - 1).end() != null
                ? subTimings.get(subTimings.size() - 1).end()
                : original.endTime();

        double prevBound = (from > 0 && wt.get(from - 1).end() != null)
                ? wt.get(from - 1).end()
                : (original.startTime() != null ? original.startTime() : firstWordStart);
        double nextBound = (to < wt.size() && wt.get(to).start() != null)
                ? wt.get(to).start()
                : (original.endTime() != null ? original.endTime() : lastWordEnd);

        double leadIn = Math.min(0.18, Math.max(0.0, (firstWordStart - prevBound) * 0.45));
        double leadOut = (to < wt.size())
                ? Math.min(0.12, Math.max(0.0, (nextBound - lastWordEnd) * 0.45))
                : Math.min(0.12, Math.max(0.0, nextBound - lastWordEnd));

        double start = keepIntroStart ? 0.0 : Math.max(0.0, firstWordStart - leadIn);
        double end = lastWordEnd + leadOut;
        if (end <= start) {
            end = start + 0.1;
        }
        out.add(new DictationSentencePayload(
                out.size(), start, end, original.audioUrl(), sb.toString(), subTimings));
    }

    /**
     * Transcribe file audio bằng Groq Cloud Whisper ({@code whisper-large-v3-turbo}).
     *
     * <p>Nếu API key chưa cấu hình, file không tồn tại, hoặc gọi Groq gặp bất kỳ lỗi nào
     * (network, timeout, 401, quota...) thì trả về {@code null} để caller an toàn fallback
     * sang pipeline tải phụ đề YouTube hiện tại.
     */
    List<SubtitleCue> transcribeWithGroq(Path audioFile) {
        GroqTranscription transcription = transcribeWithGroqDetailed(audioFile);
        return transcription == null ? null : transcription.segmentCues();
    }

    /**
     * Gọi Groq và trả về CẢ HAI nguồn: cue theo câu (dùng làm transcript) và cue theo
     * từ (dùng làm mốc thời gian). Nhờ đó giao diện có mốc thời gian theo từ cho
     * mọi bài dù nguồn caption không cung cấp.
     */
    private String effectiveSttUrl() {
        return runtimeSettings != null ? runtimeSettings.sttTranscriptionsUrl() : groqApiUrl;
    }

    private String effectiveSttApiKey() {
        return runtimeSettings != null ? runtimeSettings.sttApiKey() : groqApiKey;
    }

    private String effectiveSttModel() {
        return runtimeSettings != null ? runtimeSettings.sttModel() : groqModel;
    }

    private boolean isForcedAlignmentEnabled() {
        return runtimeSettings != null ? runtimeSettings.forcedAlignmentEnabled() : defaultForcedAlignmentEnabled;
    }

    GroqTranscription transcribeWithGroqDetailed(Path audioFile) {
        String activeUrl = effectiveSttUrl();
        String activeKey = effectiveSttApiKey();
        if ((activeKey == null || activeKey.isBlank()) && !DictationSttProbeService.isLocalBaseUrl(activeUrl)) {
            log.info("STT API key chưa cấu hình cho endpoint {}", activeUrl);
            return null;
        }
        if (audioFile == null || !Files.isRegularFile(audioFile)) {
            log.warn("Không tìm thấy file audio để transcribe bằng Whisper: {}", audioFile);
            return null;
        }

        try {
            String responseJson = sendGroqRequest(audioFile);
            List<SubtitleCue> cues = parseGroqResponse(responseJson);
            if (cues.isEmpty()) {
                log.warn("Whisper không trả về câu hợp lệ cho {}", audioFile.getFileName());
                return null;
            }
            List<SubtitleCue> wordCues = parseGroqWordCues(responseJson);
            log.info("Whisper ({}) tạo {} câu + {} mốc thời gian theo từ từ {}",
                    effectiveSttModel(), cues.size(), wordCues.size(), audioFile.getFileName());
            return new GroqTranscription(cues, wordCues);
        } catch (Exception e) {
            log.warn("Whisper thất bại: {}", e.getMessage());
            return null;
        }
    }

    /**
     * Gửi POST multipart/form-data tới Groq Whisper. Tách riêng để test có thể override
     * mà không cần gọi mạng thật.
     */
    protected String sendGroqRequest(Path audioFile) throws IOException, InterruptedException {
        byte[] fileBytes = Files.readAllBytes(audioFile);
        String boundary = "----TnEnglishGroqBoundary" + System.nanoTime();
        byte[] body = buildGroqMultipartBody(boundary, audioFile.getFileName().toString(), fileBytes);
        SttConfig config = SttConfig.of(effectiveSttUrl(), effectiveSttApiKey(), effectiveSttModel(), GROQ_TIMEOUT_SECONDS);
        return sttAdapter.postMultipartWithRetry(config, body, boundary);
    }

    private byte[] buildGroqMultipartBody(String boundary, String fileName, byte[] fileBytes) throws IOException {
        return OpenAiCompatibleSttAdapter.buildMultipartBody(
                boundary, effectiveSttModel(), "en", fileName, fileBytes, "audio/mpeg", true);
    }

    /**
     * Parse JSON {@code verbose_json} của Groq Whisper: đọc mảng {@code segments[]}, lấy
     * {@code start}, {@code end}, {@code text}; lọc bỏ segment nhạc/nhiễu/rác (nhờ
     * {@link #cleanText} và ngưỡng confidence) để tạo danh sách câu dictation chuẩn xác.
     */
    List<SubtitleCue> parseGroqResponse(String json) {
        List<SubtitleCue> cues = new ArrayList<>();
        if (json == null || json.isBlank()) {
            return cues;
        }

        JsonNode root;
        try {
            root = OBJECT_MAPPER.readTree(json);
        } catch (IOException e) {
            log.warn("Không parse được JSON Groq Whisper: {}", e.getMessage());
            return cues;
        }

        JsonNode segments = root.path("segments");
        if (!segments.isArray()) {
            return cues;
        }

        for (JsonNode segment : segments) {
            if (segment.path("no_speech_prob").asDouble(0.0) > GROQ_MAX_NO_SPEECH_PROB) {
                continue;
            }
            if (segment.has("avg_logprob") && segment.path("avg_logprob").asDouble(0.0) < GROQ_MIN_AVG_LOGPROB) {
                continue;
            }

            double start = segment.path("start").asDouble(-1);
            double end = segment.path("end").asDouble(-1);
            String text = cleanText(segment.path("text").asText(""));
            if (text.isBlank() || start < 0 || end <= start) {
                continue;
            }
            cues.add(new SubtitleCue(start, end, text));
        }
        return cues;
    }

    /**
     * Parse mảng {@code words[]} của Groq Whisper ({@code verbose_json}) thành danh
     * sách cue THEO TỪ kèm mốc thời gian.
     * <p>Mảng này chỉ có khi đã yêu cầu {@code timestamp_granularities[]=word}.
     * Trả về danh sách rỗng nếu không có — giao diện sẽ fallback sang nghe lại cả câu.
     * <p>KHÔNG dùng danh sách này làm nguồn transcript: transcript vẫn lấy từ
     * {@code segments[]} để không bị sai khoảng trắng trước dấu câu.
     */
    List<SubtitleCue> parseGroqWordCues(String json) {
        List<SubtitleCue> cues = new ArrayList<>();
        if (json == null || json.isBlank()) {
            return cues;
        }

        JsonNode root;
        try {
            root = OBJECT_MAPPER.readTree(json);
        } catch (IOException e) {
            log.warn("Không parse được JSON Groq Whisper: {}", e.getMessage());
            return cues;
        }

        JsonNode words = root.path("words");
        if (!words.isArray()) {
            return cues;
        }

        for (JsonNode word : words) {
            double start = word.path("start").asDouble(-1);
            double end = word.path("end").asDouble(-1);
            String text = word.path("word").asText("").trim();
            if (text.isBlank() || start < 0 || end <= start) {
                continue;
            }
            cues.add(new SubtitleCue(start, end, text));
        }
        return cues;
    }

    private String normalizeYoutubeUrl(String url) {
        if (url == null) return null;
        Matcher m = YOUTUBE_VIDEO_ID_PATTERN.matcher(url);
        if (m.find()) {
            return "https://www.youtube.com/watch?v=" + m.group(1);
        }
        return url;
    }

    /**
     * Tải audio (CBR MP3 96 kbps, 44.1 kHz, mono) + thumbnail trong CÙNG MỘT lần gọi {@code yt-dlp}
     * để giảm số lượt chạm YouTube. Thử tuần tự qua các chiến lược {@code player_client} kết hợp
     * {@code deno} EJS solver, IPv4, sleep-requests và tuỳ chọn cookies/proxy/PO-Token.
     */
    private YoutubeMedia downloadYoutubeMedia(String youtubeUrl, Long lessonId) {
        String cleanUrl = normalizeYoutubeUrl(youtubeUrl);
        Path lessonDir = lessonDirectory(lessonId);
        Path audioOutput = lessonDir.resolve("full.mp3");
        Path thumbOutput = lessonDir.resolve("thumbnail.jpg");

        RuntimeException lastError = null;
        List<String> strategies = ytDlpOptions.clientStrategies();

        for (int attempt = 0; attempt < strategies.size(); attempt++) {
            String clientStrategy = strategies.get(attempt);
            String label = clientStrategy.isEmpty() ? "default+deno" : clientStrategy;
            cleanupRawYoutubeDownloads(lessonDir);
            try {
                Files.deleteIfExists(audioOutput);
            } catch (IOException ignored) {
                // ignore stale file cleanup failure
            }
            List<String> cmd = ytDlpOptions.baseCommand(clientStrategy);
            if (ffmpegPath != null && !ffmpegPath.isBlank() && !"ffmpeg".equals(ffmpegPath)) {
                cmd.add("--ffmpeg-location");
                cmd.add(ffmpegPath);
            }
            // Tải nguyên luồng audio gốc rồi tự encode CBR MP3 bằng ffmpeg (-write_xing 0):
            // tránh việc yt-dlp ExtractAudio tự gắn -q:a 5 đè lên -b:a 96k biến file thành VBR
            // (làm trình duyệt seek <audio>.currentTime lệch 0.5–2 s so với YouTube Video).
            cmd.add("-f");
            cmd.add("bestaudio/best");
            cmd.add("--write-thumbnail");
            cmd.add("--convert-thumbnails");
            cmd.add("jpg");
            cmd.add("-o");
            cmd.add(lessonDir.resolve("yt-raw.%(ext)s").toString());
            cmd.add("-o");
            cmd.add("thumbnail:" + lessonDir.resolve("thumbnail.%(ext)s").toString());
            cmd.add(cleanUrl);

            try {
                runProcess(ytDlpOptions.createProcessBuilder(cmd),
                        DOWNLOAD_TIMEOUT_SECONDS, "yt-dlp download (" + label + ")");
                Path rawDownloaded = findRawYoutubeAudio(lessonDir);
                if (rawDownloaded != null && Files.size(rawDownloaded) > 0) {
                    encodeToTrueCbrMp3(rawDownloaded, audioOutput, "encode youtube audio to CBR MP3");
                    if (Files.isRegularFile(audioOutput) && Files.size(audioOutput) > 0) {
                        if (attempt > 0) {
                            log.info("Tải audio YouTube lesson {} thành công với chiến lược fallback '{}'",
                                    lessonId, label);
                        }
                        String thumbUrl = ensureThumbnailFromCdnIfMissing(cleanUrl, lessonId, thumbOutput);
                        return new YoutubeMedia("dictation/" + lessonId + "/full.mp3", thumbUrl);
                    }
                }
            } catch (RuntimeException | IOException e) {
                lastError = (e instanceof RuntimeException re) ? re : new IllegalStateException(e);
                log.warn("yt-dlp chiến lược '{}' thất bại cho lesson {} ({}/{}) — thử chiến lược tiếp: {}",
                        label, lessonId, attempt + 1, strategies.size(), e.getMessage());
            } finally {
                cleanupRawYoutubeDownloads(lessonDir);
            }
        }

        String detail = lastError == null ? "không tạo được file audio" : lastError.getMessage();
        throw new IllegalStateException(
                "Không tải được audio từ YouTube sau " + strategies.size()
                        + " chiến lược (" + detail
                        + "). Hãy cấu hình YT_DLP_COOKIES_FROM_BROWSER / YT_DLP_COOKIES_FILE hoặc dùng chế độ tải file audio lên.");
    }

    private static Path findRawYoutubeAudio(Path lessonDir) throws IOException {
        try (var stream = Files.newDirectoryStream(lessonDir, "yt-raw.*")) {
            for (Path p : stream) {
                String name = p.getFileName().toString().toLowerCase(java.util.Locale.ROOT);
                if (name.endsWith(".part") || name.endsWith(".ytdl")
                        || name.endsWith(".jpg") || name.endsWith(".jpeg")
                        || name.endsWith(".png") || name.endsWith(".webp")) {
                    continue;
                }
                if (Files.isRegularFile(p)) {
                    return p;
                }
            }
        }
        return null;
    }

    private static void cleanupRawYoutubeDownloads(Path lessonDir) {
        try (var stream = Files.newDirectoryStream(lessonDir, "yt-raw.*")) {
            for (Path p : stream) {
                try {
                    Files.deleteIfExists(p);
                } catch (IOException ignored) {
                    // ignore cleanup errors
                }
            }
        } catch (IOException ignored) {
            // ignore directory scan errors
        }
    }

    /** Nếu yt-dlp không xuất được thumbnail.jpg, lấy thẳng ảnh tĩnh từ CDN i.ytimg.com (không bị chặn bot). */
    private String ensureThumbnailFromCdnIfMissing(String cleanUrl, Long lessonId, Path thumbOutput) {
        if (Files.isRegularFile(thumbOutput)) {
            return "dictation/" + lessonId + "/thumbnail.jpg";
        }
        Matcher m = YOUTUBE_VIDEO_ID_PATTERN.matcher(cleanUrl == null ? "" : cleanUrl);
        if (!m.find()) {
            return null;
        }
        String videoId = m.group(1);
        try {
            HttpRequest request = HttpRequest.newBuilder()
                    .uri(URI.create("https://i.ytimg.com/vi/" + videoId + "/hqdefault.jpg"))
                    .timeout(Duration.ofSeconds(10))
                    .GET()
                    .build();
            HttpResponse<byte[]> response = groqHttpClient.send(request, HttpResponse.BodyHandlers.ofByteArray());
            if (response.statusCode() >= 200 && response.statusCode() < 300 && response.body().length > 0) {
                Files.write(thumbOutput, response.body());
                return "dictation/" + lessonId + "/thumbnail.jpg";
            }
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        } catch (Exception e) {
            log.debug("Không tải được thumbnail CDN cho lesson {}: {}", lessonId, e.getMessage());
        }
        return null;
    }

    private double estimateSpeechDuration(String text) {
        return Math.max(1.0, countWords(text) * SPEECH_RATE_SECONDS_PER_WORD);
    }

    List<SentenceDraft> cuesToSentenceDrafts(List<SubtitleCue> cues) {
        return cuesToSentenceDrafts(cues, false);
    }

    List<SentenceDraft> cuesToSentenceDrafts(List<SubtitleCue> cues, boolean deferLengthSplitToPostAlignment) {
        List<SentenceDraft> sentences = new ArrayList<>();
        if (cues == null || cues.isEmpty()) {
            return sentences;
        }

        // Loại bỏ hoàn toàn cue chỉ chứa nhạc/hiệu ứng (đặc biệt nhạc outro ở cuối)
        // để không sinh ra câu dictation chỉ phát nhạc và không để mốc cuối kéo vào outro.
        cues = speechCuesOnly(cues);
        if (cues.isEmpty()) {
            return sentences;
        }

        // Tách mỗi cue tại dấu đổi người nói ">>" và lọc sạch ký tự này khỏi transcript.
        // Đây là ranh giới câu BẮT BUỘC (xem {@link CueSegment#speakerBoundaryBefore()}).
        List<CueSegment> segments = splitAtSpeakerChanges(cues);
        if (segments.isEmpty()) {
            return sentences;
        }

        StringBuilder buffer = new StringBuilder();
        double segmentStart = -1;
        double lastEnd = 0;
        int words = 0;

        int targetMaxWords = deferLengthSplitToPostAlignment ? 42 : TARGET_MAX_WORDS;
        int hardMaxWords = deferLengthSplitToPostAlignment ? 56 : HARD_MAX_WORDS;
        double targetMaxDuration = deferLengthSplitToPostAlignment ? 20.0 : TARGET_MAX_DURATION;
        double hardMaxDuration = deferLengthSplitToPostAlignment ? 28.0 : HARD_MAX_DURATION;

        boolean documentHasPunctuation = segments.stream()
                .anyMatch(s -> s.cue() != null && hasTerminalPunctuation(cleanText(s.cue().text())));

        for (int segIdx = 0; segIdx < segments.size(); segIdx++) {
            CueSegment segment = segments.get(segIdx);
            SubtitleCue cue = segment.cue();
            if (cue == null) {
                continue;
            }

            // Từ chối cue có thời gian không hợp lệ, âm, vô cực, hoặc endTime <= startTime
            if (Double.isNaN(cue.startTime()) || Double.isNaN(cue.endTime())
                    || Double.isInfinite(cue.startTime()) || Double.isInfinite(cue.endTime())
                    || cue.startTime() < 0 || cue.endTime() <= cue.startTime()) {
                continue;
            }

            String text = cleanText(cue.text());
            if (text.isBlank()) {
                continue;
            }

            int cueWords = countWords(text);
            if (cueWords == 0) {
                continue;
            }

            // Never separate the display tokens of one spoken expression across STT cues.
            boolean expressionBoundary = com.example.tnenglish.mediacore.SpokenTextNormalizer.canSplitBetween(buffer.toString(),text);
            if (segment.speakerBoundaryBefore() && buffer.length() > 0 && expressionBoundary) {
                addDraft(sentences, buffer, segmentStart, lastEnd);
                buffer.setLength(0);
                words = 0;
                segmentStart = -1;
            }

            // Kiểm tra khoảng lặng âm thanh tự nhiên TRƯỚC khi xét nối câu từ cue mới
            // (tránh lỗi gộp tiêu đề "Unit 3. Growing Roses" [0..10.96s] vào "Excuse me, ma'am." [12.40s]
            // chỉ vì cue sau có dấu chấm ở giữa).
            if (segmentStart >= 0 && lastEnd > 0 && buffer.length() > 0) {
                double silenceGap = cue.startTime() - lastEnd;
                double currentAccumDuration = lastEnd - segmentStart;
                String bufLastWord = getLastWord(buffer.toString());
                boolean bufferDangling = isAbbreviation(bufLastWord)
                        || isStrictDanglingTailWord(bufLastWord)
                        || isStandaloneNumberedHeader(buffer.toString());
                boolean hasNaturalPause = !bufferDangling && (
                        (silenceGap >= LARGE_SILENCE_GAP_SECONDS && words >= 2)
                                || (silenceGap >= SILENCE_GAP_THRESHOLD_SECONDS
                                    && (words >= MIN_SENTENCE_WORDS || currentAccumDuration >= MIN_SENTENCE_DURATION)));

                if (hasNaturalPause && expressionBoundary) {
                    addDraft(sentences, buffer, segmentStart, lastEnd);
                    buffer.setLength(0);
                    words = 0;
                    segmentStart = -1;
                }
            }

            // Khi buffer đang gom câu dở dang và cue này có dấu kết thúc câu ở giữa:
            // Tách phần đầu để hoàn tất câu trong buffer, phần còn lại bắt đầu câu mới.
            if (buffer.length() > 0) {
                String[] internalParts = INTERNAL_SENTENCE_BOUNDARY.split(text);
                if (internalParts.length > 1) {
                    String tail = internalParts[0].trim();
                    String tailLastWord = getLastWord(tail);

                    // Không ngắt nếu phần đuôi kết thúc bằng từ viết tắt (Mr., Dr., etc.)
                    // hoặc chỉ là 1 từ cảm thán đơn lẻ (Hi., No.)
                    boolean isProtected = isAbbreviation(tailLastWord) || countWords(tail) < 2
                            || !com.example.tnenglish.mediacore.SpokenTextNormalizer.canSplitBetween(
                                    buffer + " " + tail,text.substring(internalParts[0].length()));

                    if (!isProtected) {
                        buffer.append(" ").append(tail);
                        words += countWords(tail);

                        double cueSpan = cue.endTime() - cue.startTime();
                        int part0Words = countWords(tail);
                        double splitTime = cue.startTime() + (cueWords > 0 ? cueSpan * ((double) part0Words / cueWords) : cueSpan / 2);

                        addDraft(sentences, buffer, segmentStart, splitTime);
                        buffer.setLength(0);
                        words = 0;

                        String remainder = text.substring(internalParts[0].length()).trim();
                        segmentStart = splitTime;
                        buffer.append(remainder);
                        words = countWords(remainder);
                        lastEnd = cue.endTime();

                        String nextText=segIdx+1<segments.size() ? cleanText(segments.get(segIdx+1).cue().text()) : "";
                        if (hasTerminalPunctuation(remainder)
                                && !isAbbreviation(getLastWord(remainder))
                                && !(deferLengthSplitToPostAlignment && isStandaloneNumberedHeader(remainder))
                                && com.example.tnenglish.mediacore.SpokenTextNormalizer.canSplitBetween(remainder,nextText)) {
                            addDraft(sentences, buffer, segmentStart, lastEnd);
                            buffer.setLength(0);
                            words = 0;
                            segmentStart = -1;
                        }
                        continue;
                    }
                }
            }

            if (segmentStart < 0) {
                segmentStart = cue.startTime();
            }
            if (buffer.length() > 0) {
                buffer.append(' ');
            }
            buffer.append(text);
            words += cueWords;
            lastEnd = cue.endTime();
            double duration = lastEnd - segmentStart;

            boolean shouldSplit = false;
            String lastWord = getLastWord(text);

            // Nếu toàn bộ buffer hiện tại chỉ là nhãn đánh số ngắn ("Question 4.", "Tip 1.")
            // và cue kế tiếp nối ngay (< 1.2s), gộp chung vào nội dung câu hỏi/mẹo phía sau.
            boolean holdNumberedHeader = deferLengthSplitToPostAlignment
                    && isStandaloneNumberedHeader(buffer.toString())
                    && (segIdx + 1 < segments.size())
                    && segments.get(segIdx + 1).cue() != null
                    && (segments.get(segIdx + 1).cue().startTime() - cue.endTime()) < 1.20;

            // 1. Kiểm tra dấu kết thúc câu chuẩn (. ! ? ...) ngoại trừ từ viết tắt (Dr., Mr.)
            if (!holdNumberedHeader && hasTerminalPunctuation(text) && !isAbbreviation(lastWord)) {
                shouldSplit = true;
            }

            // 2. Chỉ tách theo độ dài khi văn bản KHÔNG có dấu câu, hoặc câu quá dài vượt ngưỡng cứng
            if (!shouldSplit && !holdNumberedHeader) {
                String cleanWord = lastWord.toLowerCase(java.util.Locale.ROOT).replaceAll("[^a-z']", "");
                boolean isDangling = DANGLING_WORDS.contains(cleanWord)
                        || (deferLengthSplitToPostAlignment && isNonTerminalTailWord(lastWord));
                if (!documentHasPunctuation && (words >= targetMaxWords || duration >= targetMaxDuration)) {
                    if (!isDangling || words >= hardMaxWords || duration >= hardMaxDuration) {
                        shouldSplit = true;
                    }
                } else if (!isDangling && (words >= hardMaxWords || duration >= hardMaxDuration)) {
                    shouldSplit = true;
                } else if (words >= hardMaxWords + 12 || duration >= hardMaxDuration + 6.0) {
                    shouldSplit = true;
                }
            }

            String nextText=segIdx+1<segments.size() ? cleanText(segments.get(segIdx+1).cue().text()) : "";
            if (shouldSplit && com.example.tnenglish.mediacore.SpokenTextNormalizer.canSplitBetween(buffer.toString(),nextText)) {
                addDraft(sentences, buffer, segmentStart, lastEnd);
                buffer.setLength(0);
                words = 0;
                segmentStart = -1;
            }
        }

        if (buffer.length() > 0) {
            addDraft(sentences, buffer, segmentStart >= 0 ? segmentStart : lastEnd - Math.min(3, lastEnd), lastEnd);
        }

        normalizeBoundaries(sentences);

        return sentences;
    }


    /**
     * Chuẩn hoá biên giữa các câu liên tiếp: chỉ kéo lùi {@code endTime} câu trước (lead-out)
     * khi nó chồng lấn với {@code startTime} câu sau, sao cho hai câu cách nhau ít nhất
     * {@value #SENTENCE_BOUNDARY_SAFETY_GAP_SECONDS}s. Không đẩy sớm {@code startTime} câu sau
     * và không bao giờ gán {@code endTime = nextStartTime}.
     */
    private void normalizeBoundaries(List<SentenceDraft> sentences) {
        for (int i = 0; i < sentences.size() - 1; i++) {
            SentenceDraft current = sentences.get(i);
            SentenceDraft next = sentences.get(i + 1);

            if (current.endTime() > next.startTime() - SENTENCE_BOUNDARY_SAFETY_GAP_SECONDS) {
                double safeEnd = next.startTime() - SENTENCE_BOUNDARY_SAFETY_GAP_SECONDS;
                if (safeEnd > current.startTime() + MIN_TRIMMED_SENTENCE_DURATION) {
                    sentences.set(i, new SentenceDraft(
                            current.orderIndex(),
                            current.startTime(),
                            safeEnd,
                            current.transcript()
                    ));
                }
            }
        }
    }

    private int countWords(String text) {
        if (text == null || text.isBlank()) {
            return 0;
        }
        return text.trim().split("\\s+").length;
    }

    private String getLastWord(String text) {
        if (text == null || text.isBlank()) {
            return "";
        }
        String[] tokens = text.trim().split("\\s+");
        return tokens[tokens.length - 1];
    }

    private boolean hasTerminalPunctuation(String text) {
        if (text == null || text.isBlank()) {
            return false;
        }
        return TERMINAL_PUNCTUATION_PATTERN.matcher(text.trim()).matches();
    }

    private boolean isAbbreviation(String lastWord) {
        if (lastWord == null || lastWord.isBlank()) {
            return false;
        }
        String normalized = lastWord.toLowerCase().replaceAll("[^a-z0-9.]", "");
        return ABBREVIATIONS.contains(normalized);
    }

    /**
     * Giữ lại duy nhất các cue thực sự có lời nói; loại các cue chỉ có nhạc/hiệu ứng
     * (sau {@link #cleanText} trở thành rỗng). Nhờ đó cue cuối cùng là cue có lời nói,
     * và mốc endTime của câu cuối không bị kéo vào đoạn nhạc nền outro.
     */
    private List<SubtitleCue> speechCuesOnly(List<SubtitleCue> cues) {
        List<SubtitleCue> filtered = new ArrayList<>();
        for (SubtitleCue cue : cues) {
            if (cue == null) {
                continue;
            }
            if (cleanText(cue.text()).isBlank()) {
                continue;
            }
            filtered.add(cue);
        }
        return filtered;
    }

    /**
     * Cue đã tách theo dấu đổi người nói và có kèm cờ báo "đây là mở đầu một người nói
     * mới". Cờ này buộc bộ gom câu phải đóng câu đang dở trước khi nối thêm nội dung.
     */
    private record CueSegment(SubtitleCue cue, boolean speakerBoundaryBefore) {
    }

    /**
     * Tách một cue chứa dấu đổi người nói ({@code >>}) thành các cue con theo từng người
     * nói, LỌC SẠCH dấu {@code >>} khỏi nội dung. Thời gian của các cue con KHÔNG nội suy
     * tuyến tính trên toàn bộ {@code cue.end - cue.start} (dễ bị YouTube kéo dài vào nhạc
     * outro) mà dùng ước lượng tốc độ nói tiếng Anh; chỉ co lại khi khoảng thời gian thật
     * ngắn hơn tổng thời lượng ước lượng.
     *
     * <p>Ranh giới giữa 2 cue con liên tiếp được đánh dấu để bảo đảm luôn ngắt câu.
     */
    private List<CueSegment> splitAtSpeakerChanges(List<SubtitleCue> cues) {
        List<CueSegment> segments = new ArrayList<>();
        for (SubtitleCue cue : cues) {
            if (cue == null) {
                continue;
            }
            String raw = cue.text();
            if (raw == null || raw.isBlank() || !SPEAKER_CHANGE_PATTERN.matcher(raw).find()) {
                segments.add(new CueSegment(cue, false));
                continue;
            }

            List<String> parts = new ArrayList<>();
            for (String part : SPEAKER_CHANGE_PATTERN.split(raw)) {
                if (!part.isBlank()) {
                    parts.add(part.trim());
                }
            }
            if (parts.isEmpty()) {
                continue;
            }
            if (parts.size() == 1) {
                segments.add(new CueSegment(
                        new SubtitleCue(cue.startTime(), cue.endTime(), parts.get(0)), false));
                continue;
            }

            double span = cue.endTime() - cue.startTime();
            double totalSpeech = 0;
            for (String part : parts) {
                totalSpeech += estimateSpeechDuration(part);
            }
            double scale = totalSpeech > 0 ? Math.min(1.0, span / totalSpeech) : 1.0;
            double totalDuration = totalSpeech * scale;

            // Chèn khoảng đệm giữa các lượt nói của 2 người khác nhau, lấy từ phần thời
            // gian còn dư của cue (span - totalDuration), tối đa SPEAKER_CHANGE_GAP_SECONDS.
            int gapCount = parts.size() - 1;
            double gap = gapCount > 0
                    ? Math.min(SPEAKER_CHANGE_GAP_SECONDS, Math.max(0, span - totalDuration) / gapCount)
                    : 0;

            double cursor = cue.startTime();
            for (int k = 0; k < parts.size(); k++) {
                String part = parts.get(k);
                double duration = estimateSpeechDuration(part) * scale;
                double end = Math.min(cue.endTime(), cursor + duration);
                if (end <= cursor) {
                    end = Math.min(cue.endTime(), cursor + MIN_CUE_DURATION_SECONDS);
                }
                segments.add(new CueSegment(new SubtitleCue(cursor, end, part), k > 0));
                cursor = end + gap;
            }
        }
        return segments;
    }

    private void addDraft(List<SentenceDraft> result, StringBuilder buffer, double start, double end) {
        if (end <= start || start < 0) {
            return;
        }
        String transcript = normalizeTranscript(buffer.toString());
        if (!transcript.isBlank()) {
            result.add(new SentenceDraft(result.size(), start, end, transcript));
        }
    }

    String cleanText(String text) {
        if (text == null) {
            return "";
        }
        String cleaned = SOUND_EVENT_PATTERN.matcher(text).replaceAll("");
        cleaned = HtmlUtils.htmlUnescape(cleaned);
        cleaned = cleaned.replace('\u00A0', ' ');
        cleaned = HTML_TAG_PATTERN.matcher(cleaned).replaceAll("");
        cleaned = LEADING_CAPTION_MARKER_PATTERN.matcher(cleaned).replaceAll("");
        cleaned = WHITESPACE_PATTERN.matcher(cleaned).replaceAll(" ").trim();
        if (!cleaned.matches(".*[\\p{L}\\p{N}].*")) {
            return "";
        }
        return cleaned;
    }

    private String normalizeTranscript(String text) {
        return text == null ? "" : text.replaceAll("\\s+", " ").trim();
    }

    private Path lessonDirectory(Long lessonId) {
        Path lessonDir = uploadDir.resolve(String.valueOf(lessonId)).normalize();
        if (!lessonDir.startsWith(uploadDir)) {
            throw new IllegalArgumentException("lessonId không hợp lệ");
        }
        try {
            Files.createDirectories(lessonDir);
        } catch (IOException e) {
            throw new IllegalStateException("Không thể tạo thư mục lesson", e);
        }
        return lessonDir;
    }

    private void validateYoutubeUrl(String url) {
        if (url == null || !YOUTUBE_URL_PATTERN.matcher(url.trim()).matches()) {
            throw new IllegalArgumentException("URL YouTube không hợp lệ");
        }
    }

    private void runProcess(ProcessBuilder processBuilder, long timeoutSeconds, String taskName) {
        processBuilder.redirectErrorStream(true);
        try {
            Process process = processBuilder.start();
            Future<String> output = processOutputExecutor.submit(() -> {
                StringBuilder text = new StringBuilder();
                try (BufferedReader reader = new BufferedReader(
                        new InputStreamReader(process.getInputStream(), StandardCharsets.UTF_8))) {
                    String line;
                    while ((line = reader.readLine()) != null) {
                        text.append(line).append('\n');
                    }
                }
                return text.toString();
            });

            if (!process.waitFor(timeoutSeconds, TimeUnit.SECONDS)) {
                process.destroyForcibly();
                output.cancel(true);
                throw new IllegalStateException(taskName + " timeout");
            }

            String logs = output.get(5, TimeUnit.SECONDS);
            if (process.exitValue() != 0) {
                log.error("{} exit {}: {}", taskName, process.exitValue(), logs);
                throw new IllegalStateException(taskName + " thất bại");
            }
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new IllegalStateException(taskName + " bị interrupt", e);
        } catch (IOException | ExecutionException | TimeoutException e) {
            throw new IllegalStateException(taskName + " không chạy được", e);
        }
    }

    private String safeErrorMessage(Exception e) {
        String message = e.getMessage();
        if (message == null || message.isBlank()) {
            return e.getClass().getSimpleName();
        }
        return message.length() > 500 ? message.substring(0, 500) : message;
    }

    /**
     * Kết quả Groq Whisper: cue theo CÂU (nguồn transcript) + cue theo TỪ (nguồn
     * mốc thời gian để giao diện tua tới đúng từ).
     */
    private record YoutubeMedia(String audioUrl, String thumbnailUrl) {
    }

    record GroqTranscription(List<SubtitleCue> segmentCues, List<SubtitleCue> wordCues) {
    }

    record SubtitleCue(double startTime, double endTime, String text) {
    }

    record SentenceDraft(int orderIndex, double startTime, double endTime, String transcript) {
    }
}
