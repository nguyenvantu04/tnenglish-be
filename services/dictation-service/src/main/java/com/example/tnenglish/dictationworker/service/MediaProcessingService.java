package com.example.tnenglish.dictationworker.service;

import com.example.tnenglish.dictationworker.service.support.SentenceBoundaryRefiner;
import com.example.tnenglish.dictationworker.service.support.SentenceSilenceSnapper;
import com.example.tnenglish.dictationworker.service.support.SileroVadDetector;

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
import org.springframework.beans.factory.annotation.Value;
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

    /** Số lần gọi Groq tối đa. Lỗi mạng/TLS của Groq là CHẬP CHỜN (đã gặp thật: "Remote host
     * terminated the handshake" dù cùng key + cùng host gọi lại thì HTTP 200) — nếu không
     * thử lại thì cả bài bị đẩy sang phụ đề YouTube, tức là mất mốc thời gian THEO TỪ. */
    private static final int GROQ_MAX_ATTEMPTS = 3;
    private static final long GROQ_RETRY_BACKOFF_MILLIS = 1500;

    private static final Pattern YOUTUBE_URL_PATTERN = Pattern.compile(
            "^(https?://)?(www\\.)?(youtube\\.com/watch\\?v=|youtu\\.be/)[a-zA-Z0-9_-]{11}.*$"
    );
    private static final Pattern YOUTUBE_VIDEO_ID_PATTERN = Pattern.compile(
            "(?:youtube\\.com/(?:[^/]+/.*|(?:v|e(?:mbed)?)/|.*[?&]v=)|youtu\\.be/)([a-zA-Z0-9_-]{11})"
    );
    private static final Pattern HTML_TAG_PATTERN = Pattern.compile("<[^>]+>");
    private static final Pattern WHITESPACE_PATTERN = Pattern.compile("\\s+");
    private static final Pattern LEADING_CAPTION_MARKER_PATTERN = Pattern.compile("^(?:\\s*>\\s*)+");
    private static final Pattern INLINE_TIMESTAMP_PATTERN = Pattern.compile("<\\d{2}:\\d{2}:\\d{2}[.,]\\d{3}>");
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
    private static final long TITLE_TIMEOUT_SECONDS = 30;

    private static final ObjectMapper OBJECT_MAPPER = new ObjectMapper();

    // Cue cuối cùng không có cue nào chặn phía sau: chặn endTime bằng ngưỡng hợp lý để
    // không kéo dài vào đoạn nhạc nền/outro.
    private static final double MAX_TRAILING_CUE_DURATION_SECONDS = 12.0;
    private static final double MIN_CUE_DURATION_SECONDS = 0.05;

    // Tốc độ nói tiếng Anh thực tế ~0.35–0.45s/từ; dùng để ước lượng thời lượng nói và
    // không cho câu "tràn" vào khoảng lặng/nhạc outro khi YouTube kéo dài dDurationMs.
    private static final double SPEECH_RATE_SECONDS_PER_WORD = 0.40;
    private static final double TRAILING_SPEECH_TOLERANCE_SECONDS = 1.0;

    private static final double SILENCE_GAP_THRESHOLD_SECONDS = 0.75;
    private static final double LARGE_SILENCE_GAP_SECONDS = 1.4;
    private static final int MIN_SENTENCE_WORDS = 3;
    private static final double MIN_SENTENCE_DURATION = 2.0;
    private static final int TARGET_MAX_WORDS = 26;
    private static final int HARD_MAX_WORDS = 36;
    private static final double TARGET_MAX_DURATION = 14.0;
    private static final double HARD_MAX_DURATION = 18.0;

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

    private static final String GROQ_TRANSCRIPTION_URL = "https://api.groq.com/openai/v1/audio/transcriptions";
    private static final String DEFAULT_GROQ_MODEL = "whisper-large-v3-turbo";
    private static final long GROQ_TIMEOUT_SECONDS = 180;
    private static final double GROQ_MAX_NO_SPEECH_PROB = 0.6;
    private static final double GROQ_MIN_AVG_LOGPROB = -1.0;
    private static final int GROQ_ERROR_BODY_MAX_CHARS = 300;

    private final Path uploadDir;
    private final String ytDlpPath;
    private final String ffmpegPath;
    private final String groqApiKey;
    private final String groqModel;
    private final ExecutorService processOutputExecutor = Executors.newCachedThreadPool();
    // HTTP/1.1: Java HttpClient mặc định dùng HTTP/2 và đã gặp lỗi bắt tay chập chờn với
    // Groq/Cloudflare ("Remote host terminated the handshake") ⇒ hạ về HTTP/1.1 cho ổn định.
    private final HttpClient groqHttpClient = HttpClient.newBuilder()
            .version(HttpClient.Version.HTTP_1_1)
            .connectTimeout(Duration.ofSeconds(10))
            .build();

    public MediaProcessingService(
            @Value("${app.dictation.upload-dir:./uploads/dictation}") String uploadDir,
            @Value("${app.dictation.yt-dlp-path:yt-dlp}") String ytDlpPath,
            @Value("${app.dictation.ffmpeg-path:ffmpeg}") String ffmpegPath,
            @Value("${app.dictation.groq-api-key:}") String groqApiKey,
            @Value("${app.dictation.groq-model:whisper-large-v3-turbo}") String groqModel) {
        this.uploadDir = Paths.get(uploadDir).toAbsolutePath().normalize();
        this.ytDlpPath = ytDlpPath;
        this.ffmpegPath = ffmpegPath;
        this.groqApiKey = groqApiKey;
        this.groqModel = (groqModel == null || groqModel.isBlank()) ? DEFAULT_GROQ_MODEL : groqModel;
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
        processOutputExecutor.shutdownNow();
    }

    /** VAD lỗi ⇒ coi như không có khoảng lặng; mọi bước sau tự bỏ qua (không đoán bừa). */
    private List<SentenceSilenceSnapper.Silence> safeDetectSilences(Path audioFile) {
        try {
            return detectSilences(audioFile);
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
     * Snap biên câu vào KHOẢNG LẶNG THẬT của audio (Silero VAD) — dùng chung luật với api
     * ({@link SentenceSilenceSnapper}): overlap trên cửa sổ đã nới slack, khoảng lặng phải kết
     * thúc sau biên, giới hạn dịch chuyển, giữ intro ở câu #1.
     */
    private List<DictationSentencePayload> snapToSilence(
            List<DictationSentencePayload> sentences, List<SentenceSilenceSnapper.Silence> silences) {
        if (sentences == null || sentences.size() < 2 || silences.isEmpty()) {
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
                    SentenceSilenceSnapper.snap(input, silences, true);
            List<DictationSentencePayload> result = new ArrayList<>(sentences.size());
            for (int i = 0; i < sentences.size(); i++) {
                DictationSentencePayload p = sentences.get(i);
                result.add(new DictationSentencePayload(
                        p.orderIndex(), snapped.get(i).start(), snapped.get(i).end(),
                        p.audioUrl(), p.transcript(), p.wordTimings()));
            }
            log.info("VAD snap: {} khoảng lặng cho {} câu", silences.size(), result.size());
            return result;
        } catch (Exception e) {
            log.warn("VAD snap thất bại, giữ biên cũ: {}", e.getMessage());
            return sentences;
        }
    }

    /** Silero VAD: ffmpeg chỉ GIẢI MÃ mp3 → PCM 16 kHz mono, model neural quyết định im lặng. */
    private List<SentenceSilenceSnapper.Silence> detectSilences(Path audioFile) throws Exception {
        if (audioFile == null || !Files.exists(audioFile)) {
            return List.of();
        }
        ProcessBuilder pb = new ProcessBuilder(
                ffmpegPath, "-hide_banner", "-nostdin", "-v", "error",
                "-i", audioFile.toString(), "-f", "s16le", "-ac", "1", "-ar", "16000", "-");
        pb.redirectError(ProcessBuilder.Redirect.DISCARD);
        Process process = pb.start();
        byte[] raw = drainAndWait(process, 300, "ffmpeg giải mã");
        if (raw.length < 4) {
            return List.of();
        }
        int count = raw.length / 2;
        float[] samples = new float[count];
        for (int i = 0; i < count; i++) {
            short s = (short) (((raw[2 * i + 1] & 0xFF) << 8) | (raw[2 * i] & 0xFF));
            samples[i] = s / 32768f;
        }
        return SileroVadDetector.detect(samples);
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
                if (!message.uploadedAudio().matches("source\\.(mp3|wav|ogg|m4a|webm)")) {
                    throw new IllegalArgumentException("Nguồn audio không hợp lệ");
                }
                Path directory = lessonDirectory(message.lessonId());
                Path source = directory.resolve(message.uploadedAudio());
                Path output = directory.resolve("full.mp3");
                String extension = message.uploadedAudio().substring("source.".length());
                String demuxer = "m4a".equals(extension) ? "mov" : "webm".equals(extension) ? "matroska" : extension;
                runProcess(new ProcessBuilder(ffmpegPath, "-nostdin", "-y", "-protocol_whitelist", "file,pipe",
                        "-f", demuxer, "-i", source.toString(), "-vn", "-ac", "1", "-ar", "16000", "-b:a", "64k",
                        output.toString()), DOWNLOAD_TIMEOUT_SECONDS, "normalize uploaded audio");
                if (!Files.exists(output) || Files.size(output) == 0 || Files.size(output) > 24L * 1024 * 1024) {
                    throw new IllegalArgumentException("Audio sau chuẩn hóa không hợp lệ");
                }
                audioUrl = "dictation/" + message.lessonId() + "/full.mp3";
                thumbnailUrl = null;
            } else {
                validateYoutubeUrl(message.youtubeUrl());
                audioUrl = downloadAudio(message.youtubeUrl(), message.lessonId());
                thumbnailUrl = downloadThumbnail(message.youtubeUrl(), message.lessonId());
            }

            // Ưu tiên Groq Cloud Whisper (chuẩn xác, không bị đè sub, không mất từ).
            // Nếu chưa cấu hình key hoặc gọi lỗi, transcribeWithGroq trả null và ta fallback
            // sang pipeline tải phụ đề YouTube hiện tại.
            Path audioFile = lessonDirectory(message.lessonId()).resolve("full.mp3");
            GroqTranscription groq = transcribeWithGroqDetailed(audioFile);

            boolean subtitlesAvailable;
            List<DictationSentencePayload> sentences;

            if (groq != null && !groq.segmentCues().isEmpty()) {
                subtitlesAvailable = true;
                // Transcript lấy từ segment cue; mốc thời gian theo từ lấy từ words[].
                // Tách hai nguồn để transcript KHÔNG bị sai khoảng trắng trước dấu câu.
                sentences = buildSentencesFromCues(groq.segmentCues(), groq.wordCues());
                log.info("Groq Whisper cung cấp {} câu ({} mốc thời gian theo từ) cho lesson {}",
                        sentences.size(), groq.wordCues().size(), message.lessonId());
            } else {
                if (uploaded) throw new IllegalStateException("Không nhận dạng được audio. Kiểm tra cấu hình Whisper và thử lại.");
                String subtitleUrl = downloadSubtitles(message.youtubeUrl(), message.lessonId());
                subtitlesAvailable = subtitleUrl != null;
                sentences = subtitlesAvailable ? buildSentences(subtitleUrl) : List.of();
            }

            // VAD (Silero) phát hiện khoảng lặng THẬT đúng MỘT lần cho cả hai việc bên dưới:
            //  1) snap biên câu vào trong khoảng lặng  → không cụt từ cuối, không lẫn câu kề
            //  2) bỏ câu ảo giác ở đuôi             → Whisper hay sinh "you"/"Thank you"
            //     ở đoạn outro im lặng (dữ liệu thật: lesson 37 câu #18 [85.52, 85.84] "you"
            //     cách câu trước 9.9s). Lỗi VAD / không có khoảng lặng ⇒ giữ nguyên biên.
            List<SentenceSilenceSnapper.Silence> silences = safeDetectSilences(audioFile);
            sentences = snapToSilence(sentences, silences);
            sentences = dropHallucinatedTail(sentences, silences);

            return DictationProcessingCompletedMessage.completed(
                    message.lessonId(),
                    message.userId(),
                    audioUrl,
                    thumbnailUrl,
                    subtitlesAvailable,
                    sentences
            );
        } catch (Exception e) {
            log.error("Xử lý media lesson {} thất bại", message.lessonId(), e);
            return DictationProcessingCompletedMessage.failed(
                    message.lessonId(),
                    message.userId(),
                    safeErrorMessage(e)
            );
        }
    }

    private List<DictationSentencePayload> buildSentences(String subtitleUrl) {
        return buildSentencesFromCues(parseSubtitles(subtitleUrl));
    }

    private List<DictationSentencePayload> buildSentencesFromCues(List<SubtitleCue> cues) {
        return buildSentencesFromCues(cues, null);
    }

    /**
     * @param cues     cue theo câu — nguồn của TRANSCRIPT.
     * @param wordCues cue theo từ — nguồn của MỐC THỜI GIAN. Khi null/rỗng thì dùng
     *                 chính {@code cues} (đúng với caption json3/vtt đã là word-level).
     */
    private List<DictationSentencePayload> buildSentencesFromCues(
            List<SubtitleCue> cues,
            List<SubtitleCue> wordCues
    ) {
        List<SentenceDraft> drafts = cuesToSentenceDrafts(cues);
        if (drafts.isEmpty()) {
            return List.of();
        }
        // Nguồn mốc thời gian theo từ: ưu tiên danh sách wordCues riêng (Groq words[]),
        // nếu rỗng thì dùng chính cues (trường hợp caption đã là word-level).
        List<SubtitleCue> timingSource = (wordCues != null && !wordCues.isEmpty()) ? wordCues : cues;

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
    GroqTranscription transcribeWithGroqDetailed(Path audioFile) {
        if (groqApiKey == null || groqApiKey.isBlank()) {
            log.info("Groq API key chưa cấu hình, bỏ qua Groq Whisper và dùng phụ đề YouTube");
            return null;
        }
        if (audioFile == null || !Files.isRegularFile(audioFile)) {
            log.warn("Không tìm thấy file audio để transcribe bằng Groq: {}", audioFile);
            return null;
        }

        try {
            String responseJson = sendGroqRequest(audioFile);
            List<SubtitleCue> cues = parseGroqResponse(responseJson);
            if (cues.isEmpty()) {
                log.warn("Groq Whisper không trả về câu hợp lệ cho {}", audioFile.getFileName());
                return null;
            }
            List<SubtitleCue> wordCues = parseGroqWordCues(responseJson);
            log.info("Groq Whisper tạo {} câu + {} mốc thời gian theo từ từ {}",
                    cues.size(), wordCues.size(), audioFile.getFileName());
            return new GroqTranscription(cues, wordCues);
        } catch (Exception e) {
            log.warn("Groq Whisper thất bại ({}), fallback sang phụ đề YouTube", e.getMessage());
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

        IOException lastFailure = null;
        for (int attempt = 1; attempt <= GROQ_MAX_ATTEMPTS; attempt++) {
            try {
                return sendGroqRequestOnce(body, boundary);
            } catch (IOException e) {
                lastFailure = e;
                if (attempt == GROQ_MAX_ATTEMPTS || !isRetryableFailure(e)) {
                    throw e;
                }
                long waitMillis = GROQ_RETRY_BACKOFF_MILLIS * attempt;
                log.warn("Groq lần {}/{} thất bại ({}), thử lại sau {}ms",
                        attempt, GROQ_MAX_ATTEMPTS, e.getMessage(), waitMillis);
                Thread.sleep(waitMillis);
            }
        }
        throw lastFailure;
    }

    private String sendGroqRequestOnce(byte[] body, String boundary)
            throws IOException, InterruptedException {
        HttpRequest request = HttpRequest.newBuilder()
                .uri(URI.create(GROQ_TRANSCRIPTION_URL))
                .timeout(Duration.ofSeconds(GROQ_TIMEOUT_SECONDS))
                .header("Authorization", "Bearer " + groqApiKey)
                .header("Content-Type", "multipart/form-data; boundary=" + boundary)
                .POST(HttpRequest.BodyPublishers.ofByteArray(body))
                .build();

        HttpResponse<String> response = groqHttpClient.send(
                request, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
        if (response.statusCode() < 200 || response.statusCode() >= 300) {
            throw new IOException("Groq API HTTP " + response.statusCode() + ": " + abbreviate(response.body()));
        }
        return response.body();
    }

    /**
     * Lỗi TẠM THỜI (mạng, TLS, 5xx, 429) thì thử lại; 4xx là request/key sai nên thử lại vô ích.
     */
    private static boolean isRetryableFailure(IOException e) {
        String message = e.getMessage() == null
                ? ""
                : e.getMessage().toLowerCase(java.util.Locale.ROOT);
        return !message.contains("http 4");
    }

    private byte[] buildGroqMultipartBody(String boundary, String fileName, byte[] fileBytes) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        writeGroqFormField(out, boundary, "model", groqModel);
        writeGroqFormField(out, boundary, "response_format", "verbose_json");
        writeGroqFormField(out, boundary, "language", "en");
        // Yêu cầu mốc thời gian THEO TỪ: verbose_json sẽ trả thêm mảng words[]
        // với start/end cho từng từ. Nhờ đó giao diện có thể tua đến đúng từ
        // mà người học bấm vào (kể cả khi nguồn caption không có mốc theo từ).
        writeGroqFormField(out, boundary, "timestamp_granularities[]", "word");
        // BẮT BUỘC phải xin cả "segment" cùng lúc: nếu chỉ xin "word" thì Groq
        // trả về segments = null và toàn bộ câu thoại biến mất (parseGroqResponse
        // rỗng ⇒ transcribeWithGroqDetailed trả null ⇒ rơi về phụ đề YouTube).
        // Đã kiểm chứng bằng request thật: chỉ "word" ⇒ segments=null; "word"+"segment"
        // ⇒ vừa có segments[] (mốc câu, làm transcript) vừa có words[] (mốc từ).
        writeGroqFormField(out, boundary, "timestamp_granularities[]", "segment");

        out.write(("--" + boundary + "\r\n").getBytes(StandardCharsets.UTF_8));
        out.write(("Content-Disposition: form-data; name=\"file\"; filename=\"" + fileName + "\"\r\n")
                .getBytes(StandardCharsets.UTF_8));
        out.write("Content-Type: audio/mpeg\r\n\r\n".getBytes(StandardCharsets.UTF_8));
        out.write(fileBytes);
        out.write("\r\n".getBytes(StandardCharsets.UTF_8));
        out.write(("--" + boundary + "--\r\n").getBytes(StandardCharsets.UTF_8));
        return out.toByteArray();
    }

    private void writeGroqFormField(ByteArrayOutputStream out, String boundary, String name, String value)
            throws IOException {
        out.write(("--" + boundary + "\r\n").getBytes(StandardCharsets.UTF_8));
        out.write(("Content-Disposition: form-data; name=\"" + name + "\"\r\n\r\n").getBytes(StandardCharsets.UTF_8));
        out.write(value.getBytes(StandardCharsets.UTF_8));
        out.write("\r\n".getBytes(StandardCharsets.UTF_8));
    }

    private String abbreviate(String value) {
        if (value == null) {
            return "";
        }
        return value.length() > GROQ_ERROR_BODY_MAX_CHARS ? value.substring(0, GROQ_ERROR_BODY_MAX_CHARS) : value;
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

    private String fetchYoutubeTitle(String youtubeUrl) {
        String cleanUrl = normalizeYoutubeUrl(youtubeUrl);
        validateYoutubeUrl(cleanUrl);

        ProcessBuilder pb = new ProcessBuilder(
                ytDlpPath,
                "--encoding", "utf-8",
                "--extractor-args", "youtube:player_client=android",
                "--no-playlist",
                "--skip-download",
                "--quiet",
                "--no-warnings",
                "--print", "title",
                cleanUrl
        );
        pb.environment().put("PYTHONIOENCODING", "utf-8");
        pb.redirectErrorStream(true);

        try {
            Process process = pb.start();
            boolean finished = process.waitFor(TITLE_TIMEOUT_SECONDS, TimeUnit.SECONDS);
            if (!finished) {
                process.destroyForcibly();
                log.warn("yt-dlp lấy tiêu đề quá thời gian cho URL: {}", youtubeUrl);
                return null;
            }

            StringBuilder output = new StringBuilder();
            try (BufferedReader reader = new BufferedReader(
                    new InputStreamReader(process.getInputStream(), StandardCharsets.UTF_8))) {
                String line;
                while ((line = reader.readLine()) != null) {
                    output.append(line).append('\n');
                }
            }

            if (process.exitValue() != 0) {
                log.warn("yt-dlp không lấy được tiêu đề cho URL {}: {}", youtubeUrl, output);
                return null;
            }

            String title = cleanText(output.toString());
            return title.isBlank() ? null : title;
        } catch (IOException e) {
            log.warn("Không thể chạy yt-dlp để lấy tiêu đề: {}", e.getMessage());
            return null;
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return null;
        }
    }

    private String downloadAudio(String youtubeUrl, Long lessonId) {
        String cleanUrl = normalizeYoutubeUrl(youtubeUrl);
        Path lessonDir = lessonDirectory(lessonId);
        Path outputFile = lessonDir.resolve("full.mp3");

        try {
            runProcess(new ProcessBuilder(
                    ytDlpPath,
                    "--encoding", "utf-8",
                    "--extractor-args", "youtube:player_client=android",
                    "-x",
                    "--audio-format", "mp3",
                    "--audio-quality", "5",
                    "-o", outputFile.toString(),
                    "--no-playlist",
                    cleanUrl
            ), DOWNLOAD_TIMEOUT_SECONDS, "yt-dlp download");
        } catch (RuntimeException e) {
            log.warn("Audio lesson {} không tải được (YouTube chặn bot hoặc 429), bỏ qua: {}", lessonId, e.getMessage());
            return null;
        }

        if (!Files.exists(outputFile)) {
            log.warn("yt-dlp không tạo được file audio cho lesson {}, bỏ qua", lessonId);
            return null;
        }
        return "dictation/" + lessonId + "/full.mp3";
    }

    private String downloadThumbnail(String youtubeUrl, Long lessonId) {
        String cleanUrl = normalizeYoutubeUrl(youtubeUrl);
        Path lessonDir = lessonDirectory(lessonId);
        Path outputFile = lessonDir.resolve("thumbnail.%(ext)s");

        try {
            runProcess(new ProcessBuilder(
                    ytDlpPath,
                    "--encoding", "utf-8",
                    "--extractor-args", "youtube:player_client=android",
                    "--write-thumbnail",
                    "--skip-download",
                    "--convert-thumbnails", "jpg",
                    "-o", outputFile.toString(),
                    "--no-playlist",
                    cleanUrl
            ), DOWNLOAD_TIMEOUT_SECONDS, "yt-dlp thumbnail");
        } catch (RuntimeException e) {
            log.warn("Thumbnail lesson {} không tải được, bỏ qua", lessonId);
            return null;
        }

        Path thumbFile = lessonDir.resolve("thumbnail.jpg");
        return Files.exists(thumbFile) ? "dictation/" + lessonId + "/thumbnail.jpg" : null;
    }

    private String downloadSubtitles(String youtubeUrl, Long lessonId) {
        Path lessonDir = lessonDirectory(lessonId);
        String regular = tryDownloadSubtitles(youtubeUrl, lessonDir, false);
        if (regular != null) {
            return regular;
        }
        return tryDownloadSubtitles(youtubeUrl, lessonDir, true);
    }

    private String tryDownloadSubtitles(String youtubeUrl, Path lessonDir, boolean autoGenerated) {
        String cleanUrl = normalizeYoutubeUrl(youtubeUrl);
        List<String> args = new ArrayList<>();
        args.add(ytDlpPath);
        args.add("--encoding");
        args.add("utf-8");
        args.add("--extractor-args");
        args.add("youtube:player_client=android");
        args.add("--write-subs");
        if (autoGenerated) {
            args.add("--write-auto-sub");
        }
        args.add("--sub-lang");
        args.add("en");
        args.add("--sub-format");
        args.add("json3/srv1/vtt/srt/best");
        args.add("--skip-download");
        args.add("-o");
        args.add(lessonDir.resolve("subs.en.%(ext)s").toString());
        args.add("--no-playlist");
        args.add(cleanUrl);

        try {
            runProcess(new ProcessBuilder(args), DOWNLOAD_TIMEOUT_SECONDS, "yt-dlp subtitles");
        } catch (RuntimeException e) {
            return null;
        }

        // Chọn file theo đúng thứ tự ưu tiên --sub-format:
        // json3 (word-level chính xác) > srv1 > vtt > srt.
        Path selected = selectPreferredSubtitle(lessonDir, "subs.en");
        if (selected != null) {
            return "dictation/" + lessonDir.getFileName() + "/" + selected.getFileName();
        }
        return null;
    }

    /**
     * Chọn file phụ đề đã tải theo thứ tự ưu tiên {@code json3 > srv1 > vtt > srt}.
     * Việc duyệt thư mục không đảm bảo thứ tự nên phải tự xếp hạng.
     */
    private Path selectPreferredSubtitle(Path lessonDir, String prefix) {
        String[] priority = {".json3", ".srv1", ".vtt", ".srt"};
        List<Path> candidates = new ArrayList<>();
        try (var paths = Files.newDirectoryStream(lessonDir, prefix + ".*")) {
            for (Path path : paths) {
                String name = path.getFileName().toString().toLowerCase();
                for (String ext : priority) {
                    if (name.endsWith(ext)) {
                        candidates.add(path);
                        break;
                    }
                }
            }
        } catch (IOException e) {
            log.warn("Không đọc được thư mục subtitle lesson {}", lessonDir, e);
            return null;
        }
        for (String ext : priority) {
            for (Path path : candidates) {
                if (path.getFileName().toString().toLowerCase().endsWith(ext)) {
                    return path;
                }
            }
        }
        return null;
    }

    private List<SubtitleCue> parseSubtitles(String relativePath) {
        Path fullPath = uploadDir.getParent().resolve(relativePath).normalize();
        if (!Files.exists(fullPath)) {
            throw new IllegalStateException("Không tìm thấy subtitle " + fullPath);
        }

        try {
            String content = Files.readString(fullPath, StandardCharsets.UTF_8);
            String lower = relativePath.toLowerCase();
            if (lower.endsWith(".json3")) {
                return parseJson3(content);
            } else if (lower.endsWith(".srv1") || content.contains("<transcript")) {
                return parseSrv1(content);
            } else if (lower.endsWith(".vtt") || content.toLowerCase().startsWith("webvtt")) {
                return parseVtt(content);
            } else {
                return parseSrt(content);
            }
        } catch (IOException e) {
            throw new IllegalStateException("Không đọc được subtitle", e);
        }
    }

    private static final Pattern SRV1_TEXT_PATTERN = Pattern.compile(
            "<text\\s+start=\"([0-9.]+)\"\\s+dur=\"([0-9.]+)\"[^>]*>(.*?)</text>",
            Pattern.DOTALL
    );

    /**
     * Parse định dạng srv1 / timedtext XML của YouTube.
     *
     * <p>Lưu ý: trường {@code dur} của srv1 là thời gian hiển thị teleprompter của
     * YouTube nên thường kéo dài 3-4 giây đè sang cue kế tiếp. Vì vậy endTime được
     * cắt lại bằng {@link #normalizeClipEndTimes} để không vượt quá startTime của cue
     * sau; riêng cue cuối cùng được kiểm tra duration hợp lý để không kéo vào nhạc outro.
     */
    List<SubtitleCue> parseSrv1(String content) {
        List<SubtitleCue> cues = new ArrayList<>();
        if (content == null || content.isBlank()) {
            return cues;
        }

        var matcher = SRV1_TEXT_PATTERN.matcher(content);
        while (matcher.find()) {
            try {
                double start = Double.parseDouble(matcher.group(1));
                double dur = Double.parseDouble(matcher.group(2));
                String rawText = matcher.group(3);
                String text = cleanText(HtmlUtils.htmlUnescape(rawText));
                // Cue chỉ có nhạc/hiệu ứng bị cleanText làm rỗng nên tự động bị loại.
                if (!text.isBlank()) {
                    cues.add(new SubtitleCue(start, start + dur, text));
                }
            } catch (NumberFormatException ignored) {
            }
        }
        return normalizeClipEndTimes(cues);
    }

    /**
     * Parse định dạng JSON3 (timedtext json của YouTube, thường là bản auto-caption có
     * word-level timing). Cấu trúc:
     * {@code {"events":[{"tStartMs":..,"dDurationMs":..,"segs":[{"utf8":"..","tOffsetMs":..}]}]}}.
     *
     * <ul>
     *   <li>Bỏ event không có {@code segs}, hoặc segs chỉ chứa nhạc/hiệu ứng.</li>
     *   <li>Nối text từ {@code segs[]}. Nếu có {@code tOffsetMs} (word-level) thì dùng
     *       mốc đó; nếu không thì phân bổ theo tỉ lệ từ trong speech window.</li>
     *   <li>BẮT BUỘC chuẩn hoá: {@code cue[i].endTime} không vượt quá
     *       {@code cue[i+1].startTime}.</li>
     * </ul>
     */
    List<SubtitleCue> parseJson3(String content) {
        List<SubtitleCue> cues = new ArrayList<>();
        if (content == null || content.isBlank()) {
            return cues;
        }

        JsonNode root;
        try {
            root = OBJECT_MAPPER.readTree(content);
        } catch (IOException e) {
            log.warn("Không parse được JSON3 subtitle: {}", e.getMessage());
            return cues;
        }

        JsonNode events = root.path("events");
        if (!events.isArray()) {
            return cues;
        }

        List<Json3Event> parsed = new ArrayList<>();
        // Mốc bắt đầu của MỌI event có segs (kể cả event chỉ có nhạc/hiệu ứng). Dùng để
        // chặn endTime của câu nói cuối cùng lại ngay trước đoạn nhạc/outro thay vì kéo
        // dài tới tận cuối video (dDurationMs của YouTube rất "hào phóng" với cue cuối).
        List<Double> allEventStarts = new ArrayList<>();
        for (JsonNode event : events) {
            JsonNode segs = event.path("segs");
            if (!segs.isArray() || segs.isEmpty()) {
                continue; // event không có segs
            }
            if (event.has("tStartMs")) {
                allEventStarts.add(event.path("tStartMs").asDouble() / 1000.0);
            }

            List<String> words = new ArrayList<>();
            List<Double> offsets = new ArrayList<>();
            boolean hasOffset = false;
            for (JsonNode seg : segs) {
                String utf8 = seg.path("utf8").asText("");
                String cleaned = cleanText(utf8.replace('\n', ' '));
                if (cleaned.isBlank()) {
                    continue; // seg chỉ có nhạc/hiệu ứng
                }
                words.add(cleaned);
                if (seg.has("tOffsetMs")) {
                    offsets.add(seg.path("tOffsetMs").asDouble() / 1000.0);
                    hasOffset = true;
                } else {
                    offsets.add(null);
                }
            }
            if (words.isEmpty()) {
                continue; // event chỉ phát nhạc, không có lời nói
            }

            double start = event.has("tStartMs") ? event.path("tStartMs").asDouble() / 1000.0 : -1;
            if (start < 0) {
                for (Double off : offsets) {
                    if (off != null) {
                        start = off;
                        break;
                    }
                }
                if (start < 0) {
                    start = 0;
                }
            }

            double declaredEnd = event.has("dDurationMs") && event.path("dDurationMs").asDouble() > 0
                    ? start + event.path("dDurationMs").asDouble() / 1000.0
                    : -1;
            parsed.add(new Json3Event(start, declaredEnd, words, hasOffset ? offsets : null));
        }

        for (int i = 0; i < parsed.size(); i++) {
            Json3Event ev = parsed.get(i);
            double eventEnd = ev.declaredEnd();
            if (eventEnd <= ev.start()) {
                // Không có dDurationMs: speech window kéo tới event kế tiếp.
                eventEnd = (i + 1 < parsed.size()) ? parsed.get(i + 1).start() : -1;
            }
            if (eventEnd <= ev.start()) {
                eventEnd = ev.start() + estimateSpeechDuration(String.join(" ", ev.words()));
            }

            if (ev.offsets() != null && ev.words().size() > 1) {
                // Word-level: tOffsetMs là mốc tương đối so với tStartMs của event.
                double cursor = ev.start();
                for (int k = 0; k < ev.words().size(); k++) {
                    Double off = ev.offsets().get(k);
                    double wordStart = off != null ? ev.start() + off : cursor;
                    double wordEnd = eventEnd;
                    if (k + 1 < ev.words().size() && ev.offsets().get(k + 1) != null) {
                        wordEnd = ev.start() + ev.offsets().get(k + 1);
                    }
                    if (wordEnd <= wordStart) {
                        wordEnd = eventEnd > wordStart ? eventEnd : wordStart + MIN_CUE_DURATION_SECONDS;
                    }
                    cues.add(new SubtitleCue(wordStart, wordEnd, ev.words().get(k)));
                    cursor = wordEnd;
                }
            } else {
                // Phân bổ theo tỉ lệ từ trong speech window [start, eventEnd].
                cues.add(new SubtitleCue(ev.start(), eventEnd, String.join(" ", ev.words())));
            }
        }

        // Ranh giới cứng ngay sau câu nói cuối cùng: start của event kế tiếp (thường là
        // nhạc outro). Nếu không có thì -1 và dùng ước lượng theo tốc độ nói.
        double lastSpeechStart = parsed.isEmpty() ? -1 : parsed.get(parsed.size() - 1).start();
        double trailingBoundary = -1;
        for (double eventStart : allEventStarts) {
            if (eventStart > lastSpeechStart + 1e-6) {
                trailingBoundary = (trailingBoundary < 0) ? eventStart : Math.min(trailingBoundary, eventStart);
            }
        }

        return normalizeClipEndTimes(cues, trailingBoundary);
    }

    private record Json3Event(double start, double declaredEnd, List<String> words, List<Double> offsets) {
    }

    /**
     * Chuẩn hoá endTime cho danh sách cue:
     * <ul>
     *   <li>Mọi cue i: {@code endTime[i] = min(endTime[i], startTime[i+1])} để không đè
     *       mốc thời gian của cue kế tiếp (bỏ cue bị đè hoàn toàn).</li>
     *   <li>Cue cuối cùng không có cue sau để chặn: cắt tại ranh giới nhạc/outro nếu biết,
     *       nếu không thì giới hạn theo tốc độ nói để không kéo dài vào nhạc outro.</li>
     * </ul>
     */
    private List<SubtitleCue> normalizeClipEndTimes(List<SubtitleCue> cues) {
        return normalizeClipEndTimes(cues, -1);
    }

    private List<SubtitleCue> normalizeClipEndTimes(List<SubtitleCue> cues, double trailingBoundary) {
        List<SubtitleCue> result = new ArrayList<>();
        for (int i = 0; i < cues.size(); i++) {
            SubtitleCue cue = cues.get(i);
            double start = cue.startTime();
            double end = cue.endTime();

            if (i + 1 < cues.size()) {
                end = Math.min(end, cues.get(i + 1).startTime());
                if (end <= start) {
                    continue; // bị cue sau đè hoàn toàn / dữ liệu lỗi
                }
            } else if (trailingBoundary > start) {
                // Biết mốc event kế tiếp (nhạc/outro): cắt ngay đó.
                end = Math.min(end, trailingBoundary);
                if (end <= start) {
                    end = start + MIN_CUE_DURATION_SECONDS;
                }
            } else {
                // Không biết mốc sau: chỉ cho phép dài tối đa theo tốc độ nói thực tế
                // (cộng biên độ nhỏ), tuyệt đối không dùng mốc dDurationMs kéo vào outro.
                double speechCap = estimateSpeechDuration(cue.text()) + TRAILING_SPEECH_TOLERANCE_SECONDS;
                double cap = Math.min(MAX_TRAILING_CUE_DURATION_SECONDS, speechCap);
                end = Math.min(end, start + Math.max(cap, MIN_CUE_DURATION_SECONDS));
                if (end <= start) {
                    end = start + MIN_CUE_DURATION_SECONDS;
                }
            }
            result.add(new SubtitleCue(start, end, cue.text()));
        }
        return result;
    }

    private double estimateSpeechDuration(String text) {
        return Math.max(1.0, countWords(text) * SPEECH_RATE_SECONDS_PER_WORD);
    }

    List<SubtitleCue> parseVtt(String content) {
        String[] lines = content.split("\\r?\\n");
        List<RawCue> rawCues = new ArrayList<>();
        boolean hasInlineTimestamps = false;
        int i = 0;
        while (i < lines.length) {
            if (lines[i].contains("-->")) {
                Timing timing = parseTimingLine(lines[i].trim());
                i++;
                List<String> textLines = new ArrayList<>();
                while (i < lines.length && !lines[i].isEmpty()) {
                    if (INLINE_TIMESTAMP_PATTERN.matcher(lines[i]).find()) {
                        hasInlineTimestamps = true;
                    }
                    textLines.add(lines[i]);
                    i++;
                }
                rawCues.add(new RawCue(timing.start(), timing.end(), textLines));
            }
            i++;
        }

        List<SubtitleCue> cues = new ArrayList<>();
        if (hasInlineTimestamps) {
            String previousText = null;
            for (RawCue rawCue : rawCues) {
                boolean cueHasInlineTimestamps = rawCue.textLines().stream()
                        .anyMatch(line -> INLINE_TIMESTAMP_PATTERN.matcher(line).find());

                StringBuilder text = new StringBuilder();
                for (String raw : rawCue.textLines()) {
                    if (cueHasInlineTimestamps && !INLINE_TIMESTAMP_PATTERN.matcher(raw).find()) {
                        continue;
                    }
                    String cleaned = cleanText(raw);
                    if (!cleaned.isBlank()) {
                        if (text.length() > 0) {
                            text.append(' ');
                        }
                        text.append(cleaned);
                    }
                }
                String value = text.toString().trim();
                if (!value.isBlank() && !value.equals(previousText) && rawCue.end() > rawCue.start()) {
                    cues.add(new SubtitleCue(rawCue.start(), rawCue.end(), value));
                    previousText = value;
                }
            }
        } else {
            // Định dạng Roll-Up / nhiều dòng trong 1 cue của YouTube:
            // Mỗi cue (frame) có MỘT cặp start/end là khoảng hiển thị teleprompter và
            // các frame kề nhau thường chồng lấn thời gian. Không dùng frame.end làm mốc
            // phát âm; xem expandRollUpRows() để biết cách chia speechWindow.
            cues.addAll(expandRollUpRows(rawCues));
        }
        return cues;
    }

    /**
     * Biến chuỗi "frame" cuộn (mỗi frame nhiều dòng, thời gian hiển thị chồng lấn)
     * thành danh sách cue một-dòng với thời gian phát âm riêng.
     *
     * <p>Cốt lõi: mốc thời gian của frame là khoảng hiển thị teleprompter
     * ({@code frame.start} → {@code frame.end}) và các frame chồng lấn nhau, nên
     * {@code frame.end} KHÔNG phải mốc kết thúc phát âm. Thay vào đó, cửa sổ phát âm
     * của mỗi frame là {@code [frame.start, nextNonEmptyFrame.start)} — kết thúc khi
     * frame kế tiếp bắt đầu hiển thị. Nếu không còn frame sau thì mới dùng
     * {@code frame.end}. Các dòng mới trong frame được chia cửa sổ đó theo tỉ lệ số từ.
     * Dòng "cuộn" lặp lại từ frame trước (đã phát) sẽ bị bỏ.
     */
    private List<SubtitleCue> expandRollUpRows(List<RawCue> frames) {
        // Làm sạch text từng frame, giữ chỉ số song song để tra "frame kế tiếp".
        List<List<String>> cleanedFrames = new ArrayList<>(frames.size());
        for (RawCue frame : frames) {
            List<String> cleaned = new ArrayList<>();
            for (String raw : frame.textLines()) {
                String txt = cleanText(raw);
                if (!txt.isBlank()) cleaned.add(txt);
            }
            cleanedFrames.add(cleaned);
        }

        List<SubtitleCue> result = new ArrayList<>();
        for (int f = 0; f < frames.size(); f++) {
            List<String> rows = cleanedFrames.get(f);
            if (rows.isEmpty()) continue;

            // Bỏ các dòng cuộn lặp lại từ frame trước (so với dòng cuối đã phát).
            while (!rows.isEmpty() && isRepeatOfLastEmitted(result, rows.get(0))) {
                rows.remove(0);
            }
            if (rows.isEmpty()) continue;

            RawCue frame = frames.get(f);
            double windowStart = frame.start();

            // speechWindow = [frame.start, nextNonEmptyFrame.start); nếu hết frame thì dùng frame.end.
            int nextIndex = f + 1;
            while (nextIndex < frames.size() && cleanedFrames.get(nextIndex).isEmpty()) {
                nextIndex++;
            }
            double windowEnd = nextIndex < frames.size() ? frames.get(nextIndex).start() : frame.end();
            if (windowEnd <= windowStart) {
                // Frame kế tiếp bắt đầu không muộn hơn frame này (dữ liệu lỗi) — fallback về frame.end.
                windowEnd = frame.end();
            }
            if (windowEnd <= windowStart) continue;

            int totalWords = 0;
            for (String s : rows) totalWords += countWords(s);
            if (totalWords <= 0) continue;

            // Chia speechWindow cho các dòng mới theo tỉ lệ số từ.
            double cursor = windowStart;
            double span = windowEnd - windowStart;
            for (int k = 0; k < rows.size(); k++) {
                String text = rows.get(k);
                double dur = span * ((double) countWords(text) / totalWords);
                double rowStart = cursor;
                double rowEnd = (k == rows.size() - 1) ? windowEnd : cursor + dur;
                if (rowEnd > rowStart && rowStart >= 0) {
                    result.add(new SubtitleCue(rowStart, rowEnd, text));
                }
                cursor = rowEnd;
            }
        }
        return result;
    }

    private boolean isRepeatOfLastEmitted(List<SubtitleCue> emitted, String text) {
        if (emitted.isEmpty()) {
            return false;
        }
        return emitted.get(emitted.size() - 1).text().equalsIgnoreCase(text);
    }

    List<SubtitleCue> parseSrt(String content) {
        List<SubtitleCue> cues = new ArrayList<>();
        for (String block : content.split("\\r?\\n\\r?\\n")) {
            String[] lines = block.split("\\r?\\n");
            if (lines.length < 2) {
                continue;
            }
            String timingLine = lines[0].trim().matches("\\d+") && lines.length > 1 ? lines[1] : lines[0];
            int textStart = lines[0].trim().matches("\\d+") ? 2 : 1;
            if (!timingLine.contains("-->")) {
                continue;
            }

            Timing timing = parseTimingLine(timingLine);
            StringBuilder text = new StringBuilder();
            for (int i = textStart; i < lines.length; i++) {
                String cleaned = cleanText(lines[i]);
                if (!cleaned.isBlank()) {
                    if (text.length() > 0) {
                        text.append(' ');
                    }
                    text.append(cleaned);
                }
            }
            if (text.length() > 0) {
                cues.add(new SubtitleCue(timing.start(), timing.end(), text.toString().trim()));
            }
        }
        return cues;
    }

    List<SentenceDraft> cuesToSentenceDrafts(List<SubtitleCue> cues) {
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

        boolean documentHasPunctuation = segments.stream()
                .anyMatch(s -> s.cue() != null && hasTerminalPunctuation(cleanText(s.cue().text())));

        for (CueSegment segment : segments) {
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

            // Đổi người nói là ranh giới câu bắt buộc: đóng câu đang gom trước khi mở câu mới.
            if (segment.speakerBoundaryBefore() && buffer.length() > 0) {
                addDraft(sentences, buffer, segmentStart, lastEnd);
                buffer.setLength(0);
                words = 0;
                segmentStart = -1;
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
                    boolean isProtected = isAbbreviation(tailLastWord) || countWords(tail) < 2;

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

                        if (hasTerminalPunctuation(remainder) && !isAbbreviation(getLastWord(remainder))) {
                            addDraft(sentences, buffer, segmentStart, lastEnd);
                            buffer.setLength(0);
                            words = 0;
                            segmentStart = -1;
                        }
                        continue;
                    }
                }
            }

            // Kiểm tra khoảng lặng âm thanh tự nhiên trước cue này
            if (segmentStart >= 0 && lastEnd > 0) {
                double silenceGap = cue.startTime() - lastEnd;
                double currentAccumDuration = lastEnd - segmentStart;
                boolean hasNaturalPause = (silenceGap >= LARGE_SILENCE_GAP_SECONDS && words >= 2)
                        || (silenceGap >= SILENCE_GAP_THRESHOLD_SECONDS && (words >= MIN_SENTENCE_WORDS || currentAccumDuration >= MIN_SENTENCE_DURATION));

                if (hasNaturalPause && buffer.length() > 0) {
                    addDraft(sentences, buffer, segmentStart, lastEnd);
                    buffer.setLength(0);
                    words = 0;
                    segmentStart = -1;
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

            // 1. Kiểm tra dấu kết thúc câu chuẩn (. ! ? ...) ngoại trừ từ viết tắt (Dr., Mr.)
            if (hasTerminalPunctuation(text) && !isAbbreviation(lastWord)) {
                shouldSplit = true;
            }

            // 2. Chỉ tách theo độ dài khi văn bản KHÔNG có dấu câu, hoặc câu quá dài vượt ngưỡng cứng
            if (!shouldSplit) {
                if (!documentHasPunctuation && (words >= TARGET_MAX_WORDS || duration >= TARGET_MAX_DURATION)) {
                    String cleanWord = lastWord.toLowerCase().replaceAll("[^a-z]", "");
                    boolean isDangling = DANGLING_WORDS.contains(cleanWord);
                    if (!isDangling || words >= HARD_MAX_WORDS || duration >= HARD_MAX_DURATION) {
                        shouldSplit = true;
                    }
                } else if (words >= HARD_MAX_WORDS || duration >= HARD_MAX_DURATION) {
                    shouldSplit = true;
                }
            }

            if (shouldSplit) {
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
            result.add(new SentenceDraft(result.size() + 1, start, end, transcript));
        }
    }

    private Timing parseTimingLine(String line) {
        String[] parts = line.split("-->");
        if (parts.length < 2) {
            return new Timing(0, 0);
        }
        return new Timing(parseTimeToSeconds(firstToken(parts[0])), parseTimeToSeconds(firstToken(parts[1])));
    }

    private double parseTimeToSeconds(String value) {
        String[] hms = value.trim().replace(',', '.').split(":");
        try {
            if (hms.length == 3) {
                return Integer.parseInt(hms[0]) * 3600
                        + Integer.parseInt(hms[1]) * 60
                        + Double.parseDouble(hms[2]);
            }
            if (hms.length == 2) {
                return Integer.parseInt(hms[0]) * 60 + Double.parseDouble(hms[1]);
            }
        } catch (NumberFormatException ignored) {
            // Trả 0 như parser cũ; cue lỗi sẽ được loại khỏi kết quả hợp lệ ở bước kiểm thử.
        }
        return 0;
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

    private String firstToken(String value) {
        String trimmed = value.trim();
        int space = trimmed.indexOf(' ');
        return space >= 0 ? trimmed.substring(0, space) : trimmed;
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
        if (url == null || !YOUTUBE_URL_PATTERN.matcher(url).matches()) {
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

    private record RawCue(double start, double end, List<String> textLines) {
    }

    private record Timing(double start, double end) {
    }

    /**
     * Kết quả Groq Whisper: cue theo CÂU (nguồn transcript) + cue theo TỪ (nguồn
     * mốc thời gian để giao diện tua tới đúng từ).
     */
    record GroqTranscription(List<SubtitleCue> segmentCues, List<SubtitleCue> wordCues) {
    }

    record SubtitleCue(double startTime, double endTime, String text) {
    }

    /**
     * Mốc thời gian của MỘT cue (một từ hoặc một đoạn caption) kèm nội dung.
     * <p>Với caption json3 của YouTube, mỗi cue là đúng MỘT TỪ kèm mốc bắt đầu/kết thúc
     * — đây chính là nguồn dữ liệu để giao diện tua đến đúng một từ khi người học
     * bấm vào từ mình gõ sai.
     */
    record WordTiming(String text, double start, double end) {
    }

    record SentenceDraft(int orderIndex, double startTime, double endTime, String transcript,
                         List<WordTiming> words) {

        SentenceDraft(int orderIndex, double startTime, double endTime, String transcript) {
            this(orderIndex, startTime, endTime, transcript, List.of());
        }
    }
}
