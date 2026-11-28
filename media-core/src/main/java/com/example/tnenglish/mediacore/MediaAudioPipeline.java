package com.example.tnenglish.mediacore;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.web.util.HtmlUtils;

import java.io.BufferedReader;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStreamReader;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Pipeline xử lý âm thanh & căn chỉnh học liệu DÙNG CHUNG cho cả Dictation và Shadowing:
 * <ol>
 *   <li>Tải audio/thumbnail YouTube chống chặn ({@code yt-dlp + deno + fallback client}) hoặc nhận audio upload;</li>
 *   <li>Mã hoá sang <b>CBR MP3 thuần</b> ({@code -b:a 96k -write_xing 0}) để trình duyệt seek chính xác từng khung;</li>
 *   <li>Nhận dạng giọng nói qua provider STT chuẩn OpenAI-compatible ({@code verbose_json + segments + words});</li>
 *   <li>Gom/tách câu tự nhiên theo dấu câu và khoảng nghỉ thật giữa các từ;</li>
 *   <li>Giải mã PCM 16 kHz 1 lần duy nhất → <b>Wav2Vec2 CTC Forced Alignment</b> (kèm 3 từ rào chặn 2 đầu)
 *       → <b>Silero VAD (hysteresis 100 ms) + RMS Energy Valley</b> → lọc câu ảo giác outro.</li>
 * </ol>
 */
public class MediaAudioPipeline implements AutoCloseable {

    private static final Logger log = LoggerFactory.getLogger(MediaAudioPipeline.class);
    private static final ObjectMapper OBJECT_MAPPER = new ObjectMapper();

    private static final int MAX_HALLUCINATION_WORDS = 6;
    private static final double MIN_HALLUCINATION_SILENCE_SECONDS = 1.5;
    private static final int STT_MAX_ATTEMPTS = 3;
    private static final long STT_RETRY_BACKOFF_MILLIS = 1500;
    private static final long DOWNLOAD_TIMEOUT_SECONDS = 300;
    private static final long TITLE_TIMEOUT_SECONDS = 45;
    private static final long STT_TIMEOUT_SECONDS = 180;
    private static final double STT_MAX_NO_SPEECH_PROB = 0.6;
    private static final double STT_MIN_AVG_LOGPROB = -1.0;
    private static final int ERROR_BODY_MAX_CHARS = 300;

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
    private static final Pattern SPEAKER_CHANGE_PATTERN = Pattern.compile("\\s*(?:>{2,}|\\u00bb)\\s*");

    private static final double MIN_CUE_DURATION_SECONDS = 0.05;
    private static final double SPEECH_RATE_SECONDS_PER_WORD = 0.40;
    private static final double SILENCE_GAP_THRESHOLD_SECONDS = 0.75;
    private static final double LARGE_SILENCE_GAP_SECONDS = 1.4;
    private static final int MIN_SENTENCE_WORDS = 3;
    private static final double MIN_SENTENCE_DURATION = 2.0;
    private static final int TARGET_MAX_WORDS = 26;
    private static final int HARD_MAX_WORDS = 36;
    private static final double TARGET_MAX_DURATION = 14.0;
    private static final double HARD_MAX_DURATION = 18.0;
    private static final double MIN_TRIMMED_SENTENCE_DURATION = 0.30;
    private static final double SENTENCE_BOUNDARY_SAFETY_GAP_SECONDS = 0.15;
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

    private final ExecutorService processOutputExecutor = Executors.newCachedThreadPool();
    private final HttpClient httpClient = HttpClient.newBuilder()
            .version(HttpClient.Version.HTTP_1_1)
            .connectTimeout(Duration.ofSeconds(10))
            .build();
    private final Object alignerLock = new Object();
    private volatile Wav2Vec2Aligner cachedAligner;
    private volatile Path cachedAlignerModelPath;

    public record YoutubeDownloadResult(Path audioFile, Path thumbnailFile) {
    }

    public record SubtitleCue(double startTime, double endTime, String text) {
    }

    public record TranscriptionResult(List<SubtitleCue> segmentCues, List<SubtitleCue> wordCues) {
    }

    public record SentenceDraft(int orderIndex, double startTime, double endTime, String transcript) {
    }

    private record CueSegment(SubtitleCue cue, boolean speakerBoundaryBefore) {
    }

    public static boolean isValidYoutubeUrl(String url) {
        return url != null && YOUTUBE_URL_PATTERN.matcher(url.trim()).matches();
    }

    public static String extractYoutubeVideoId(String url) {
        if (url == null) return null;
        Matcher m = YOUTUBE_VIDEO_ID_PATTERN.matcher(url.trim());
        return m.find() ? m.group(1) : null;
    }

    public static String normalizeYoutubeUrl(String url) {
        if (url == null) return null;
        String videoId = extractYoutubeVideoId(url);
        return videoId != null ? "https://www.youtube.com/watch?v=" + videoId : url.trim();
    }

    /** Lấy tiêu đề video YouTube: ưu tiên YouTube oEmbed (~150 ms, không bị bot-check), fallback sang yt-dlp. */
    public String fetchYoutubeTitle(String youtubeUrl, MediaPipelineConfig config) {
        String cleanUrl = normalizeYoutubeUrl(youtubeUrl);
        if (!isValidYoutubeUrl(cleanUrl)) {
            throw new IllegalArgumentException("URL YouTube không hợp lệ");
        }
        String oEmbedTitle = fetchTitleViaOEmbed(cleanUrl);
        if (oEmbedTitle != null) {
            return oEmbedTitle;
        }
        List<String> cmd = config.buildYtDlpBaseCommand(null);
        cmd.add("--skip-download");
        cmd.add("--quiet");
        cmd.add("--no-warnings");
        cmd.add("--print");
        cmd.add("title");
        cmd.add(cleanUrl);

        ProcessBuilder pb = new ProcessBuilder(cmd);
        pb.environment().put("PYTHONIOENCODING", "utf-8");
        pb.redirectErrorStream(true);
        try {
            Process process = pb.start();
            if (!process.waitFor(TITLE_TIMEOUT_SECONDS, TimeUnit.SECONDS)) {
                process.destroyForcibly();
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
                return null;
            }
            String title = cleanText(output.toString());
            return title.isBlank() ? null : title;
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return null;
        } catch (Exception e) {
            log.warn("Không lấy được tiêu đề YouTube bằng yt-dlp: {}", e.getMessage());
            return null;
        }
    }

    private String fetchTitleViaOEmbed(String cleanUrl) {
        try {
            String encoded = URLEncoder.encode(cleanUrl, StandardCharsets.UTF_8);
            HttpRequest req = HttpRequest.newBuilder()
                    .uri(URI.create("https://www.youtube.com/oembed?url=" + encoded + "&format=json"))
                    .timeout(Duration.ofSeconds(8))
                    .GET()
                    .build();
            HttpResponse<String> res = httpClient.send(req, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
            if (res.statusCode() < 200 || res.statusCode() >= 300) {
                return null;
            }
            JsonNode root = OBJECT_MAPPER.readTree(res.body());
            String title = cleanText(root.path("title").asText(""));
            return title.isBlank() ? null : title;
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return null;
        } catch (Exception e) {
            return null;
        }
    }

    /**
     * Tải luồng audio gốc từ YouTube (qua chuỗi fallback chống bot của {@code yt-dlp}) rồi tự mã hoá
     * sang <b>CBR MP3 thuần</b> ({@code -b:a 96k -write_xing 0}) để trình duyệt seek chính xác từng khung.
     */
    public YoutubeDownloadResult downloadYoutubeAudioAndThumbnail(
            String youtubeUrl,
            Path workDir,
            String audioFileName,
            String thumbFileName,
            MediaPipelineConfig config
    ) {
        String cleanUrl = normalizeYoutubeUrl(youtubeUrl);
        if (!isValidYoutubeUrl(cleanUrl)) {
            throw new IllegalArgumentException("URL YouTube không hợp lệ");
        }
        try {
            Files.createDirectories(workDir);
        } catch (IOException e) {
            throw new IllegalStateException("Không tạo được thư mục lưu media: " + workDir, e);
        }

        Path audioOutput = workDir.resolve(audioFileName).normalize();
        Path thumbOutput = workDir.resolve(thumbFileName).normalize();
        String rawPrefix = "yt-raw-" + System.nanoTime();
        String thumbStem = thumbFileName.endsWith(".jpg")
                ? thumbFileName.substring(0, thumbFileName.length() - 4)
                : thumbFileName;

        RuntimeException lastError = null;
        List<String> strategies = config.clientStrategies();

        for (int attempt = 0; attempt < strategies.size(); attempt++) {
            String clientStrategy = strategies.get(attempt);
            String label = clientStrategy.isEmpty() ? "default+deno" : clientStrategy;
            cleanupPrefix(workDir, rawPrefix);
            try {
                Files.deleteIfExists(audioOutput);
            } catch (IOException ignored) {
                // ignore stale file
            }

            List<String> cmd = config.buildYtDlpBaseCommand(clientStrategy);
            String ffmpeg = config.effectiveFfmpegPath();
            if (!"ffmpeg".equals(ffmpeg)) {
                cmd.add("--ffmpeg-location");
                cmd.add(ffmpeg);
            }
            cmd.add("-f");
            cmd.add("bestaudio/best");
            cmd.add("--write-thumbnail");
            cmd.add("--convert-thumbnails");
            cmd.add("jpg");
            cmd.add("-o");
            cmd.add(workDir.resolve(rawPrefix + ".%(ext)s").toString());
            cmd.add("-o");
            cmd.add("thumbnail:" + workDir.resolve(thumbStem + ".%(ext)s").toString());
            cmd.add(cleanUrl);

            ProcessBuilder pb = new ProcessBuilder(cmd);
            pb.environment().put("PYTHONIOENCODING", "utf-8");

            try {
                runProcess(pb, DOWNLOAD_TIMEOUT_SECONDS, "yt-dlp download (" + label + ")");
                Path rawDownloaded = findRawDownload(workDir, rawPrefix);
                if (rawDownloaded != null && Files.size(rawDownloaded) > 0) {
                    encodeToTrueCbrMp3(rawDownloaded, audioOutput, ffmpeg, "encode youtube audio to CBR MP3");
                    if (Files.isRegularFile(audioOutput) && Files.size(audioOutput) > 0) {
                        Path resolvedThumb = ensureThumbnailFromCdnIfMissing(cleanUrl, thumbOutput);
                        return new YoutubeDownloadResult(audioOutput, resolvedThumb);
                    }
                }
            } catch (RuntimeException | IOException e) {
                lastError = (e instanceof RuntimeException re) ? re : new IllegalStateException(e);
                log.warn("yt-dlp chiến lược '{}' thất bại ({}/{}) — thử tiếp: {}",
                        label, attempt + 1, strategies.size(), e.getMessage());
            } finally {
                cleanupPrefix(workDir, rawPrefix);
            }
        }

        String detail = lastError == null ? "không tạo được file audio" : lastError.getMessage();
        throw new IllegalStateException(
                "Không tải được audio từ YouTube sau " + strategies.size() + " chiến lược (" + detail + ").");
    }

    /** Mã hoá bất kỳ file audio nào sang CBR MP3 thuần (-write_xing 0, <= 24 MB cho Whisper). */
    public void encodeToTrueCbrMp3(Path source, Path output, String ffmpegPath, String label) {
        String ffmpeg = (ffmpegPath == null || ffmpegPath.isBlank()) ? "ffmpeg" : ffmpegPath.trim();
        runProcess(new ProcessBuilder(
                ffmpeg, "-nostdin", "-y", "-protocol_whitelist", "file,pipe",
                "-i", source.toString(),
                "-vn", "-c:a", "libmp3lame", "-b:a", "96k", "-write_xing", "0", "-ac", "1", "-ar", "44100",
                output.toString()), DOWNLOAD_TIMEOUT_SECONDS, label);
        try {
            if (!Files.exists(output) || Files.size(output) == 0) {
                throw new IllegalArgumentException("Audio sau chuẩn hóa không hợp lệ");
            }
            if (Files.size(output) > 24L * 1024 * 1024) {
                runProcess(new ProcessBuilder(
                        ffmpeg, "-nostdin", "-y", "-protocol_whitelist", "file,pipe",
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

    /** Chạy toàn bộ chuỗi nhận dạng và căn chỉnh mốc thời gian cho 1 file audio CBR MP3. */
    public List<MediaSentence> transcribeAndAlign(Path audioFile, MediaPipelineConfig config, boolean keepIntro) {
        TranscriptionResult stt = transcribeWithStt(audioFile, config);
        if (stt == null || stt.segmentCues().isEmpty()) {
            throw new IllegalStateException(
                    "Không nhận dạng được audio bằng Whisper. Kiểm tra cấu hình STT và thử lại.");
        }

        List<MediaSentence> sentences = buildSentencesFromCues(stt.segmentCues(), stt.wordCues(), keepIntro);

        float[] pcm16k = safeDecodePcm16k(audioFile, config.effectiveFfmpegPath());
        if (config.forcedAlignmentEnabled() && pcm16k.length > 0 && !sentences.isEmpty()) {
            Wav2Vec2Aligner aligner = getOrInitAligner(config);
            sentences = aligner.align(sentences, pcm16k, keepIntro);
        }

        List<SilenceSnapper.Silence> silences = safeDetectSilences(pcm16k);
        sentences = snapToSilence(sentences, silences, pcm16k, keepIntro);
        sentences = dropHallucinatedTail(sentences, silences);
        return reindex(sentences);
    }

    public double probeDurationSeconds(Path audioFile, String ffmpegPath) {
        float[] pcm = safeDecodePcm16k(audioFile, ffmpegPath);
        if (pcm.length == 0) return 0.0;
        return Math.round(((double) pcm.length / 16000.0) * 1000.0) / 1000.0;
    }

    public float[] safeDecodePcm16k(Path audioFile, String ffmpegPath) {
        try {
            return decodePcm16k(audioFile, ffmpegPath);
        } catch (Exception e) {
            log.warn("Giải mã PCM 16 kHz thất bại ({}): {}", audioFile, e.getMessage());
            return new float[0];
        }
    }

    private float[] decodePcm16k(Path audioFile, String ffmpegPath) throws Exception {
        if (audioFile == null || !Files.exists(audioFile)) {
            return new float[0];
        }
        String ffmpeg = (ffmpegPath == null || ffmpegPath.isBlank()) ? "ffmpeg" : ffmpegPath.trim();
        ProcessBuilder pb = new ProcessBuilder(
                ffmpeg, "-hide_banner", "-nostdin", "-v", "error",
                "-i", audioFile.toString(), "-f", "s16le", "-ac", "1", "-ar", "16000", "-");
        pb.redirectError(ProcessBuilder.Redirect.DISCARD);
        Process process = pb.start();
        byte[] raw = drainAndWait(process, 300, "ffmpeg giải mã");
        if (raw.length < 4) return new float[0];
        int count = raw.length / 2;
        float[] samples = new float[count];
        for (int i = 0; i < count; i++) {
            short s = (short) (((raw[2 * i + 1] & 0xFF) << 8) | (raw[2 * i] & 0xFF));
            samples[i] = s / 32768f;
        }
        return samples;
    }

    private TranscriptionResult transcribeWithStt(Path audioFile, MediaPipelineConfig config) {
        String url = config.effectiveSttUrl();
        String apiKey = config.sttApiKey();
        if ((apiKey == null || apiKey.isBlank()) && !OpenAiSttProber.isLocalBaseUrl(url)) {
            log.warn("STT API key chưa cấu hình cho {}", url);
            return null;
        }
        if (audioFile == null || !Files.isRegularFile(audioFile)) {
            return null;
        }
        try {
            String json = sendSttRequest(audioFile, url, apiKey, config.effectiveSttModel());
            List<SubtitleCue> segments = parseSttSegments(json);
            if (segments.isEmpty()) return null;
            List<SubtitleCue> words = parseSttWords(json);
            log.info("STT ({}) trả về {} segment + {} từ cho {}",
                    config.effectiveSttModel(), segments.size(), words.size(), audioFile.getFileName());
            return new TranscriptionResult(segments, words);
        } catch (Exception e) {
            log.warn("Gọi STT thất bại: {}", e.getMessage());
            return null;
        }
    }

    private String sendSttRequest(Path audioFile, String url, String apiKey, String model)
            throws IOException, InterruptedException {
        byte[] fileBytes = Files.readAllBytes(audioFile);
        String boundary = "----TnEnglishMediaCore" + System.nanoTime();
        byte[] body = buildMultipartBody(boundary, model, audioFile.getFileName().toString(), fileBytes);

        IOException last = null;
        for (int attempt = 1; attempt <= STT_MAX_ATTEMPTS; attempt++) {
            try {
                HttpRequest.Builder builder = HttpRequest.newBuilder()
                        .uri(URI.create(url))
                        .timeout(Duration.ofSeconds(STT_TIMEOUT_SECONDS))
                        .header("Content-Type", "multipart/form-data; boundary=" + boundary)
                        .POST(HttpRequest.BodyPublishers.ofByteArray(body));
                if (apiKey != null && !apiKey.isBlank()) {
                    builder.header("Authorization", "Bearer " + apiKey.trim());
                }
                HttpResponse<String> response = httpClient.send(
                        builder.build(), HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
                if (response.statusCode() < 200 || response.statusCode() >= 300) {
                    throw new IOException("STT HTTP " + response.statusCode() + ": " + abbreviate(response.body()));
                }
                return response.body();
            } catch (IOException e) {
                last = e;
                String lower = e.getMessage() == null ? "" : e.getMessage().toLowerCase(Locale.ROOT);
                boolean retryable = !lower.contains("http 4") || lower.contains("http 429");
                if (attempt == STT_MAX_ATTEMPTS || !retryable) {
                    throw e;
                }
                Thread.sleep(STT_RETRY_BACKOFF_MILLIS * attempt);
            }
        }
        throw last;
    }

    private static byte[] buildMultipartBody(String boundary, String model, String fileName, byte[] fileBytes)
            throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        writeFormField(out, boundary, "model", model);
        writeFormField(out, boundary, "response_format", "verbose_json");
        writeFormField(out, boundary, "language", "en");
        writeFormField(out, boundary, "timestamp_granularities[]", "word");
        writeFormField(out, boundary, "timestamp_granularities[]", "segment");

        out.write(("--" + boundary + "\r\n").getBytes(StandardCharsets.UTF_8));
        out.write(("Content-Disposition: form-data; name=\"file\"; filename=\"" + fileName + "\"\r\n")
                .getBytes(StandardCharsets.UTF_8));
        out.write("Content-Type: audio/mpeg\r\n\r\n".getBytes(StandardCharsets.UTF_8));
        out.write(fileBytes);
        out.write("\r\n".getBytes(StandardCharsets.UTF_8));
        out.write(("--" + boundary + "--\r\n").getBytes(StandardCharsets.UTF_8));
        return out.toByteArray();
    }

    private static void writeFormField(ByteArrayOutputStream out, String boundary, String name, String value)
            throws IOException {
        out.write(("--" + boundary + "\r\n").getBytes(StandardCharsets.UTF_8));
        out.write(("Content-Disposition: form-data; name=\"" + name + "\"\r\n\r\n").getBytes(StandardCharsets.UTF_8));
        out.write(value.getBytes(StandardCharsets.UTF_8));
        out.write("\r\n".getBytes(StandardCharsets.UTF_8));
    }

    public List<SubtitleCue> parseSttSegments(String json) {
        List<SubtitleCue> cues = new ArrayList<>();
        if (json == null || json.isBlank()) return cues;
        try {
            JsonNode segments = OBJECT_MAPPER.readTree(json).path("segments");
            if (!segments.isArray()) return cues;
            for (JsonNode seg : segments) {
                if (seg.path("no_speech_prob").asDouble(0.0) > STT_MAX_NO_SPEECH_PROB) continue;
                if (seg.has("avg_logprob") && seg.path("avg_logprob").asDouble(0.0) < STT_MIN_AVG_LOGPROB) continue;
                double start = seg.path("start").asDouble(-1);
                double end = seg.path("end").asDouble(-1);
                String text = cleanText(seg.path("text").asText(""));
                if (!text.isBlank() && start >= 0 && end > start) {
                    cues.add(new SubtitleCue(start, end, text));
                }
            }
        } catch (IOException e) {
            log.warn("Không parse được segments STT: {}", e.getMessage());
        }
        return cues;
    }

    public List<SubtitleCue> parseSttWords(String json) {
        List<SubtitleCue> cues = new ArrayList<>();
        if (json == null || json.isBlank()) return cues;
        try {
            JsonNode words = OBJECT_MAPPER.readTree(json).path("words");
            if (!words.isArray()) return cues;
            for (JsonNode w : words) {
                double start = w.path("start").asDouble(-1);
                double end = w.path("end").asDouble(-1);
                String text = w.path("word").asText("").trim();
                if (!text.isBlank() && start >= 0 && end > start) {
                    cues.add(new SubtitleCue(start, end, text));
                }
            }
        } catch (IOException e) {
            log.warn("Không parse được words STT: {}", e.getMessage());
        }
        return cues;
    }

    public List<MediaSentence> buildSentencesFromCues(
            List<SubtitleCue> cues, List<SubtitleCue> wordCues, boolean keepIntro
    ) {
        List<SentenceDraft> drafts = cuesToSentenceDrafts(cues);
        if (drafts.isEmpty()) return List.of();

        List<SubtitleCue> timingSource = (wordCues != null && !wordCues.isEmpty()) ? wordCues : cues;
        List<String> transcripts = drafts.stream().map(SentenceDraft::transcript).toList();
        List<Double> fallbackStarts = drafts.stream().map(SentenceDraft::startTime).toList();
        List<Double> fallbackEnds = drafts.stream().map(SentenceDraft::endTime).toList();

        List<SentenceAligner.WordTiming> globalWords = new ArrayList<>();
        for (SubtitleCue cue : timingSource) {
            if (cue == null || cue.text() == null || cue.text().isBlank() || !(cue.endTime() > cue.startTime())) {
                continue;
            }
            globalWords.add(new SentenceAligner.WordTiming(cue.text(), cue.startTime(), cue.endTime()));
        }

        SentenceAligner.Result refined = SentenceAligner.refine(
                transcripts, globalWords, fallbackStarts, fallbackEnds, keepIntro);

        List<MediaSentence> result = new ArrayList<>(drafts.size());
        for (int i = 0; i < drafts.size(); i++) {
            SentenceDraft draft = drafts.get(i);
            SentenceAligner.Bounds bounds = refined.bounds().get(i);
            List<MediaWordTiming> wts = refined.wordTimingsPerSentence().get(i).stream()
                    .map(w -> new MediaWordTiming(w.text(), w.start(), w.end()))
                    .toList();
            result.add(new MediaSentence(i, bounds.start(), bounds.end(), draft.transcript(), wts));
        }
        return splitLongSentencesAtWordPauses(result, keepIntro);
    }

    private List<MediaSentence> splitLongSentencesAtWordPauses(List<MediaSentence> sentences, boolean keepIntro) {
        if (sentences == null || sentences.isEmpty()) return sentences;
        List<MediaSentence> out = new ArrayList<>(sentences.size());
        for (int si = 0; si < sentences.size(); si++) {
            MediaSentence s = sentences.get(si);
            List<MediaWordTiming> wt = s.wordTimings();
            String transcript = s.transcript() == null ? "" : s.transcript().trim();
            String[] words = transcript.isEmpty() ? new String[0] : transcript.split("\\s+");
            double dur = s.endTime() - s.startTime();

            boolean needsSplit = (words.length >= 15 || dur >= 9.0) && wt != null && wt.size() == words.length;
            if (!needsSplit) {
                out.add(new MediaSentence(out.size(), s.startTime(), s.endTime(), transcript, wt));
                continue;
            }
            int chunkStart = 0;
            for (int w = 0; w + 1 < words.length; w++) {
                double wEnd = wt.get(w).end() != null ? wt.get(w).end() : 0.0;
                double nextStart = wt.get(w + 1).start() != null ? wt.get(w + 1).start() : wEnd;
                double gap = nextStart - wEnd;
                int chunkWords = w - chunkStart + 1;
                int remainingWords = words.length - (w + 1);
                boolean endsPunct = hasTerminalPunctuation(words[w]) && !isAbbreviation(words[w]);

                boolean splitHere = (endsPunct && gap >= 0.35 && chunkWords >= 2 && remainingWords >= 2)
                        || (gap >= 0.65 && chunkWords >= 4 && remainingWords >= 3)
                        || (gap >= 0.45 && chunkWords >= 10 && remainingWords >= 3);
                if (splitHere) {
                    emitSubSentence(out, keepIntro && si == 0 && chunkStart == 0, s, words, wt, chunkStart, w + 1);
                    chunkStart = w + 1;
                }
            }
            emitSubSentence(out, keepIntro && si == 0 && chunkStart == 0, s, words, wt, chunkStart, words.length);
        }
        return out;
    }

    private void emitSubSentence(
            List<MediaSentence> out, boolean keepIntroStart, MediaSentence original,
            String[] words, List<MediaWordTiming> wt, int from, int to
    ) {
        if (to <= from) return;
        StringBuilder sb = new StringBuilder();
        for (int i = from; i < to; i++) {
            if (i > from) sb.append(' ');
            sb.append(words[i]);
        }
        List<MediaWordTiming> sub = new ArrayList<>(wt.subList(from, to));
        double start = keepIntroStart
                ? 0.0
                : (sub.get(0).start() != null ? sub.get(0).start() : original.startTime());
        double end = sub.get(sub.size() - 1).end() != null ? sub.get(sub.size() - 1).end() : original.endTime();
        if (end <= start) end = start + 0.1;
        out.add(new MediaSentence(out.size(), start, end, sb.toString(), sub));
    }

    public List<SentenceDraft> cuesToSentenceDrafts(List<SubtitleCue> cues) {
        List<SentenceDraft> sentences = new ArrayList<>();
        if (cues == null || cues.isEmpty()) return sentences;

        List<SubtitleCue> speech = new ArrayList<>();
        for (SubtitleCue cue : cues) {
            if (cue != null && !cleanText(cue.text()).isBlank()) speech.add(cue);
        }
        if (speech.isEmpty()) return sentences;

        List<CueSegment> segments = splitAtSpeakerChanges(speech);
        StringBuilder buffer = new StringBuilder();
        double segmentStart = -1;
        double lastEnd = 0;
        int words = 0;
        boolean documentHasPunctuation = segments.stream()
                .anyMatch(s -> s.cue() != null && hasTerminalPunctuation(cleanText(s.cue().text())));

        for (CueSegment segment : segments) {
            SubtitleCue cue = segment.cue();
            if (cue == null || !Double.isFinite(cue.startTime()) || !Double.isFinite(cue.endTime())
                    || cue.startTime() < 0 || cue.endTime() <= cue.startTime()) {
                continue;
            }
            String text = cleanText(cue.text());
            int cueWords = countWords(text);
            if (cueWords == 0) continue;

            if (segment.speakerBoundaryBefore() && buffer.length() > 0) {
                addDraft(sentences, buffer, segmentStart, lastEnd);
                buffer.setLength(0);
                words = 0;
                segmentStart = -1;
            }

            if (buffer.length() > 0) {
                String[] parts = INTERNAL_SENTENCE_BOUNDARY.split(text);
                if (parts.length > 1) {
                    String tail = parts[0].trim();
                    boolean isProtected = isAbbreviation(getLastWord(tail)) || countWords(tail) < 2;
                    if (!isProtected) {
                        buffer.append(' ').append(tail);
                        double span = cue.endTime() - cue.startTime();
                        double splitTime = cue.startTime() + span * ((double) countWords(tail) / cueWords);
                        addDraft(sentences, buffer, segmentStart, splitTime);
                        buffer.setLength(0);
                        words = 0;

                        String remainder = text.substring(parts[0].length()).trim();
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

            if (segmentStart >= 0 && lastEnd > 0) {
                double gap = cue.startTime() - lastEnd;
                double accum = lastEnd - segmentStart;
                boolean naturalPause = (gap >= LARGE_SILENCE_GAP_SECONDS && words >= 2)
                        || (gap >= SILENCE_GAP_THRESHOLD_SECONDS && (words >= MIN_SENTENCE_WORDS || accum >= MIN_SENTENCE_DURATION));
                if (naturalPause && buffer.length() > 0) {
                    addDraft(sentences, buffer, segmentStart, lastEnd);
                    buffer.setLength(0);
                    words = 0;
                    segmentStart = -1;
                }
            }

            if (segmentStart < 0) segmentStart = cue.startTime();
            if (buffer.length() > 0) buffer.append(' ');
            buffer.append(text);
            words += cueWords;
            lastEnd = cue.endTime();
            double duration = lastEnd - segmentStart;

            String lastWord = getLastWord(text);
            boolean shouldSplit = hasTerminalPunctuation(text) && !isAbbreviation(lastWord);
            if (!shouldSplit) {
                if (!documentHasPunctuation && (words >= TARGET_MAX_WORDS || duration >= TARGET_MAX_DURATION)) {
                    String cleanWord = lastWord.toLowerCase(Locale.ROOT).replaceAll("[^a-z]", "");
                    if (!DANGLING_WORDS.contains(cleanWord) || words >= HARD_MAX_WORDS || duration >= HARD_MAX_DURATION) {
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

    private List<SilenceSnapper.Silence> safeDetectSilences(float[] pcm16k) {
        if (pcm16k == null || pcm16k.length == 0) return List.of();
        try {
            return SileroVadEngine.detect(pcm16k);
        } catch (Exception e) {
            log.warn("Silero VAD thất bại: {}", e.getMessage());
            return List.of();
        }
    }

    private List<MediaSentence> snapToSilence(
            List<MediaSentence> sentences, List<SilenceSnapper.Silence> silences, float[] pcm16k, boolean keepIntro
    ) {
        if (sentences == null || sentences.size() < 2 || (silences.isEmpty() && (pcm16k == null || pcm16k.length == 0))) {
            return sentences;
        }
        List<SilenceSnapper.Bounds> input = sentences.stream()
                .map(s -> new SilenceSnapper.Bounds(s.startTime(), s.endTime()))
                .toList();
        List<SilenceSnapper.Bounds> snapped = SilenceSnapper.snap(input, silences, pcm16k, keepIntro);
        List<MediaSentence> out = new ArrayList<>(sentences.size());
        for (int i = 0; i < sentences.size(); i++) {
            MediaSentence s = sentences.get(i);
            out.add(new MediaSentence(s.orderIndex(), snapped.get(i).start(), snapped.get(i).end(),
                    s.transcript(), s.wordTimings()));
        }
        return out;
    }

    private List<MediaSentence> dropHallucinatedTail(List<MediaSentence> sentences, List<SilenceSnapper.Silence> silences) {
        if (sentences == null || sentences.size() < 2 || silences.isEmpty()) return sentences;
        int end = sentences.size();
        while (end > 1) {
            MediaSentence last = sentences.get(end - 1);
            String text = last.transcript() == null ? "" : last.transcript().trim();
            if (text.isEmpty() || text.split("\\s+").length > MAX_HALLUCINATION_WORDS) break;
            boolean insideLongSilence = false;
            for (SilenceSnapper.Silence s : silences) {
                if (s.end() - s.start() >= MIN_HALLUCINATION_SILENCE_SECONDS
                        && s.start() <= last.startTime() + 0.05
                        && s.end() >= last.endTime() - 0.05) {
                    insideLongSilence = true;
                    break;
                }
            }
            if (!insideLongSilence) break;
            end--;
        }
        return end == sentences.size() ? sentences : new ArrayList<>(sentences.subList(0, end));
    }

    private static List<MediaSentence> reindex(List<MediaSentence> sentences) {
        List<MediaSentence> out = new ArrayList<>(sentences.size());
        for (int i = 0; i < sentences.size(); i++) {
            MediaSentence s = sentences.get(i);
            out.add(new MediaSentence(i, s.startTime(), s.endTime(), s.transcript(), s.wordTimings()));
        }
        return out;
    }

    private Wav2Vec2Aligner getOrInitAligner(MediaPipelineConfig config) {
        Path requestedPath = config.forcedAlignmentModelPath() != null
                ? config.forcedAlignmentModelPath().toAbsolutePath().normalize()
                : Path.of("./models/wav2vec2-base-960h-quantized.onnx").toAbsolutePath().normalize();
        Wav2Vec2Aligner current = this.cachedAligner;
        if (current != null && requestedPath.equals(this.cachedAlignerModelPath)) {
            return current;
        }
        synchronized (alignerLock) {
            if (this.cachedAligner != null && requestedPath.equals(this.cachedAlignerModelPath)) {
                return this.cachedAligner;
            }
            if (this.cachedAligner != null) {
                this.cachedAligner.close();
            }
            this.cachedAligner = new Wav2Vec2Aligner(requestedPath, true, config.forcedAlignmentAutoDownload());
            this.cachedAlignerModelPath = requestedPath;
            return this.cachedAligner;
        }
    }

    private Path ensureThumbnailFromCdnIfMissing(String cleanUrl, Path thumbOutput) {
        if (Files.isRegularFile(thumbOutput)) {
            return thumbOutput;
        }
        String videoId = extractYoutubeVideoId(cleanUrl);
        if (videoId == null) return null;
        try {
            HttpRequest req = HttpRequest.newBuilder()
                    .uri(URI.create("https://i.ytimg.com/vi/" + videoId + "/hqdefault.jpg"))
                    .timeout(Duration.ofSeconds(10))
                    .GET()
                    .build();
            HttpResponse<byte[]> res = httpClient.send(req, HttpResponse.BodyHandlers.ofByteArray());
            if (res.statusCode() >= 200 && res.statusCode() < 300 && res.body().length > 0) {
                Files.write(thumbOutput, res.body());
                return thumbOutput;
            }
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        } catch (Exception ignored) {
            // thumbnail is optional
        }
        return null;
    }

    private List<CueSegment> splitAtSpeakerChanges(List<SubtitleCue> cues) {
        List<CueSegment> segments = new ArrayList<>();
        for (SubtitleCue cue : cues) {
            String raw = cue.text();
            if (raw == null || raw.isBlank() || !SPEAKER_CHANGE_PATTERN.matcher(raw).find()) {
                segments.add(new CueSegment(cue, false));
                continue;
            }
            List<String> parts = new ArrayList<>();
            for (String p : SPEAKER_CHANGE_PATTERN.split(raw)) {
                if (!p.isBlank()) parts.add(p.trim());
            }
            if (parts.isEmpty()) continue;
            if (parts.size() == 1) {
                segments.add(new CueSegment(new SubtitleCue(cue.startTime(), cue.endTime(), parts.get(0)), false));
                continue;
            }
            double span = cue.endTime() - cue.startTime();
            double totalSpeech = 0;
            for (String p : parts) totalSpeech += Math.max(1.0, countWords(p) * SPEECH_RATE_SECONDS_PER_WORD);
            double scale = totalSpeech > 0 ? Math.min(1.0, span / totalSpeech) : 1.0;
            double gap = Math.min(SPEAKER_CHANGE_GAP_SECONDS, Math.max(0, span - totalSpeech * scale) / (parts.size() - 1));
            double cursor = cue.startTime();
            for (int k = 0; k < parts.size(); k++) {
                double dur = Math.max(1.0, countWords(parts.get(k)) * SPEECH_RATE_SECONDS_PER_WORD) * scale;
                double end = Math.min(cue.endTime(), cursor + dur);
                if (end <= cursor) end = Math.min(cue.endTime(), cursor + MIN_CUE_DURATION_SECONDS);
                segments.add(new CueSegment(new SubtitleCue(cursor, end, parts.get(k)), k > 0));
                cursor = end + gap;
            }
        }
        return segments;
    }

    private static void normalizeBoundaries(List<SentenceDraft> sentences) {
        for (int i = 0; i < sentences.size() - 1; i++) {
            SentenceDraft cur = sentences.get(i);
            SentenceDraft nxt = sentences.get(i + 1);
            if (cur.endTime() > nxt.startTime() - SENTENCE_BOUNDARY_SAFETY_GAP_SECONDS) {
                double safeEnd = nxt.startTime() - SENTENCE_BOUNDARY_SAFETY_GAP_SECONDS;
                if (safeEnd > cur.startTime() + MIN_TRIMMED_SENTENCE_DURATION) {
                    sentences.set(i, new SentenceDraft(cur.orderIndex(), cur.startTime(), safeEnd, cur.transcript()));
                }
            }
        }
    }

    private static void addDraft(List<SentenceDraft> result, StringBuilder buffer, double start, double end) {
        if (end <= start || start < 0) return;
        String transcript = buffer.toString().replaceAll("\\s+", " ").trim();
        if (!transcript.isBlank()) {
            result.add(new SentenceDraft(result.size(), start, end, transcript));
        }
    }

    public static String cleanText(String text) {
        if (text == null) return "";
        String cleaned = SOUND_EVENT_PATTERN.matcher(text).replaceAll("");
        cleaned = HtmlUtils.htmlUnescape(cleaned);
        cleaned = cleaned.replace('\u00A0', ' ');
        cleaned = HTML_TAG_PATTERN.matcher(cleaned).replaceAll("");
        cleaned = LEADING_CAPTION_MARKER_PATTERN.matcher(cleaned).replaceAll("");
        cleaned = WHITESPACE_PATTERN.matcher(cleaned).replaceAll(" ").trim();
        return cleaned.matches(".*[\\p{L}\\p{N}].*") ? cleaned : "";
    }

    private static boolean hasTerminalPunctuation(String text) {
        return text != null && TERMINAL_PUNCTUATION_PATTERN.matcher(text.trim()).matches();
    }

    private static boolean isAbbreviation(String word) {
        if (word == null || word.isBlank()) return false;
        String lower = word.toLowerCase(Locale.ROOT).replaceAll("^[^a-z.]+|[^a-z.]+$", "");
        return ABBREVIATIONS.contains(lower);
    }

    private static int countWords(String text) {
        if (text == null || text.isBlank()) return 0;
        return text.trim().split("\\s+").length;
    }

    private static String getLastWord(String text) {
        if (text == null || text.isBlank()) return "";
        String[] tokens = text.trim().split("\\s+");
        return tokens[tokens.length - 1];
    }

    private static Path findRawDownload(Path dir, String prefix) throws IOException {
        try (var stream = Files.newDirectoryStream(dir, prefix + ".*")) {
            for (Path p : stream) {
                String name = p.getFileName().toString().toLowerCase(Locale.ROOT);
                if (name.endsWith(".part") || name.endsWith(".ytdl")
                        || name.endsWith(".jpg") || name.endsWith(".jpeg")
                        || name.endsWith(".png") || name.endsWith(".webp")) {
                    continue;
                }
                if (Files.isRegularFile(p)) return p;
            }
        }
        return null;
    }

    private static void cleanupPrefix(Path dir, String prefix) {
        try (var stream = Files.newDirectoryStream(dir, prefix + ".*")) {
            for (Path p : stream) {
                try {
                    Files.deleteIfExists(p);
                } catch (IOException ignored) {
                    // ignore
                }
            }
        } catch (IOException ignored) {
            // ignore
        }
    }

    private void runProcess(ProcessBuilder pb, long timeoutSeconds, String taskName) {
        pb.redirectErrorStream(true);
        try {
            Process process = pb.start();
            Future<String> output = processOutputExecutor.submit(() -> {
                StringBuilder sb = new StringBuilder();
                try (BufferedReader reader = new BufferedReader(
                        new InputStreamReader(process.getInputStream(), StandardCharsets.UTF_8))) {
                    String line;
                    while ((line = reader.readLine()) != null) {
                        sb.append(line).append('\n');
                    }
                }
                return sb.toString();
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

    private static byte[] drainAndWait(Process process, long timeoutSeconds, String label) throws IOException {
        ByteArrayOutputStream sink = new ByteArrayOutputStream();
        Thread drainer = new Thread(() -> {
            try (var in = process.getInputStream()) {
                in.transferTo(sink);
            } catch (IOException ignored) {
                // ignore
            }
        }, "media-core-drain");
        drainer.setDaemon(true);
        drainer.start();
        try {
            if (!process.waitFor(timeoutSeconds, TimeUnit.SECONDS)) {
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

    private static String abbreviate(String value) {
        if (value == null) return "";
        return value.length() > ERROR_BODY_MAX_CHARS ? value.substring(0, ERROR_BODY_MAX_CHARS) : value;
    }

    @Override
    public void close() {
        synchronized (alignerLock) {
            if (cachedAligner != null) {
                cachedAligner.close();
                cachedAligner = null;
            }
        }
        processOutputExecutor.shutdownNow();
    }
}
