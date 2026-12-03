package com.example.tnenglish.dictationworker.service;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

class MediaProcessingServiceTest {

    @Test
    void splitsBySilenceGapWhenNoPunctuation() {
        MediaProcessingService service = new MediaProcessingService(
                "target/test-uploads", "yt-dlp", "ffmpeg", "", "whisper-large-v3-turbo");

        List<MediaProcessingService.SubtitleCue> cues = List.of(
                new MediaProcessingService.SubtitleCue(0.0, 2.5, "welcome back to our english channel"),
                new MediaProcessingService.SubtitleCue(3.6, 6.0, "today we are practicing dictation exercises")
        );

        List<MediaProcessingService.SentenceDraft> sentences = service.cuesToSentenceDrafts(cues);

        assertThat(sentences).extracting(MediaProcessingService.SentenceDraft::transcript)
                .containsExactly(
                        "welcome back to our english channel",
                        "today we are practicing dictation exercises"
                );
        assertThat(sentences.get(0).startTime()).isEqualTo(0.0);
        assertThat(sentences.get(0).endTime()).isEqualTo(2.5);
        assertThat(sentences.get(1).startTime()).isEqualTo(3.6);
        assertThat(sentences.get(1).endTime()).isEqualTo(6.0);
    }

    @Test
    void protectsAbbreviationsAndDecimalNumbersFromSplitting() {
        MediaProcessingService service = new MediaProcessingService(
                "target/test-uploads", "yt-dlp", "ffmpeg", "", "whisper-large-v3-turbo");

        List<MediaProcessingService.SubtitleCue> cues = List.of(
                new MediaProcessingService.SubtitleCue(0.0, 1.8, "Good morning Dr."),
                new MediaProcessingService.SubtitleCue(1.9, 4.5, "Smith, the report costs 3.5 dollars.")
        );

        List<MediaProcessingService.SentenceDraft> sentences = service.cuesToSentenceDrafts(cues);

        assertThat(sentences).extracting(MediaProcessingService.SentenceDraft::transcript)
                .containsExactly("Good morning Dr. Smith, the report costs 3.5 dollars.");
        assertThat(sentences.get(0).startTime()).isEqualTo(0.0);
        assertThat(sentences.get(0).endTime()).isEqualTo(4.5);
    }

    @Test
    void cleansSoundEventsAndHtmlEntities() {
        MediaProcessingService service = new MediaProcessingService(
                "target/test-uploads", "yt-dlp", "ffmpeg", "", "whisper-large-v3-turbo");

        String cleaned = service.cleanText("[Music] &lt;b&gt;Welcome&lt;/b&gt; to Tom &amp; Jerry&#39;s show [Applause]");
        assertThat(cleaned).isEqualTo("Welcome to Tom & Jerry's show");

        // Standalone sound event with punctuation should become empty and not emit a sentence
        String standalone = service.cleanText("[Music].");
        assertThat(standalone).isEmpty();

        // Non-breaking space should be normalized to standard space
        String withNbsp = service.cleanText("Hello&nbsp;world.");
        assertThat(withNbsp).isEqualTo("Hello world.");
    }

    @Test
    void splitsSentenceEndingWithNumber() {
        MediaProcessingService service = new MediaProcessingService(
                "target/test-uploads", "yt-dlp", "ffmpeg", "", "whisper-large-v3-turbo");

        List<MediaProcessingService.SubtitleCue> cues = List.of(
                new MediaProcessingService.SubtitleCue(0.0, 2.5, "The correct answer is 3."),
                new MediaProcessingService.SubtitleCue(3.0, 5.0, "Let's check question 4 next.")
        );

        List<MediaProcessingService.SentenceDraft> sentences = service.cuesToSentenceDrafts(cues);

        assertThat(sentences).extracting(MediaProcessingService.SentenceDraft::transcript)
                .containsExactly(
                        "The correct answer is 3.",
                        "Let's check question 4 next."
                );
        assertThat(sentences.get(0).endTime()).isEqualTo(2.5);
        assertThat(sentences.get(1).startTime()).isEqualTo(3.0);
    }

    @Test
    void ignoresInvalidAndReversedCueTimings() {
        MediaProcessingService service = new MediaProcessingService(
                "target/test-uploads", "yt-dlp", "ffmpeg", "", "whisper-large-v3-turbo");

        List<MediaProcessingService.SubtitleCue> cues = List.of(
                new MediaProcessingService.SubtitleCue(5.0, 3.0, "Reversed timing cue"),
                new MediaProcessingService.SubtitleCue(-1.0, 2.0, "Negative start time"),
                new MediaProcessingService.SubtitleCue(2.0, 2.0, "Zero duration cue"),
                new MediaProcessingService.SubtitleCue(Double.NaN, 3.0, "NaN time cue"),
                new MediaProcessingService.SubtitleCue(0.0, 2.5, "This is a valid sentence.")
        );

        List<MediaProcessingService.SentenceDraft> sentences = service.cuesToSentenceDrafts(cues);

        assertThat(sentences).extracting(MediaProcessingService.SentenceDraft::transcript)
                .containsExactly("This is a valid sentence.");
        assertThat(sentences.get(0).startTime()).isEqualTo(0.0);
        assertThat(sentences.get(0).endTime()).isEqualTo(2.5);
    }

    @Test
    void appliesLeadOutWithoutMovingNextStart() {
        MediaProcessingService service = new MediaProcessingService(
                "target/test-uploads", "yt-dlp", "ffmpeg", "", "whisper-large-v3-turbo");

        List<MediaProcessingService.SubtitleCue> cues = List.of(
                new MediaProcessingService.SubtitleCue(0.0, 4.23, "Hi, I'm Ben. I'm here to learn English."),
                new MediaProcessingService.SubtitleCue(4.24, 6.87, "And I'm Emma. I'm here to help.")
        );

        List<MediaProcessingService.SentenceDraft> sentences = service.cuesToSentenceDrafts(cues);

        assertThat(sentences).hasSize(2);
        // startTime câu sau giữ nguyên 4.24; endTime câu trước lùi lead-out 0.15s -> 4.09
        assertThat(sentences.get(1).startTime()).isEqualTo(4.24);
        assertThat(sentences.get(0).endTime())
                .isCloseTo(4.09, org.assertj.core.data.Offset.offset(0.001));
        assertThat(sentences.get(0).endTime()).isLessThan(sentences.get(1).startTime());
        assertThat(sentences.get(1).endTime()).isEqualTo(6.87);
    }

    @Test
    void lastSentenceNotExtendedByTrailingMusicCue() {
        MediaProcessingService service = new MediaProcessingService(
                "target/test-uploads", "yt-dlp", "ffmpeg", "", "whisper-large-v3-turbo");

        List<MediaProcessingService.SubtitleCue> cues = List.of(
                new MediaProcessingService.SubtitleCue(0.0, 4.0, "First line of speech."),
                new MediaProcessingService.SubtitleCue(4.0, 8.0, "Second is the last spoken."),
                new MediaProcessingService.SubtitleCue(8.0, 20.0, "[Music]"),
                new MediaProcessingService.SubtitleCue(20.0, 25.0, "[Applause]")
        );

        List<MediaProcessingService.SentenceDraft> sentences = service.cuesToSentenceDrafts(cues);

        assertThat(sentences).extracting(MediaProcessingService.SentenceDraft::transcript)
                .containsExactly("First line of speech.", "Second is the last spoken.");
        assertThat(sentences.get(sentences.size() - 1).endTime())
                .isCloseTo(8.0, org.assertj.core.data.Offset.offset(0.001));
    }

    // ===== Groq Cloud Whisper =====

    private static final String GROQ_VERBOSE_JSON = """
            {
              "task": "transcribe",
              "language": "english",
              "duration": 12.5,
              "text": "Hello everyone. Welcome to our class. [Music]",
              "segments": [
                { "id": 0, "start": 0.0, "end": 2.4, "text": " Hello everyone.", "no_speech_prob": 0.01, "avg_logprob": -0.2 },
                { "id": 1, "start": 2.5, "end": 5.9, "text": " Welcome to our class.", "no_speech_prob": 0.02, "avg_logprob": -0.25 },
                { "id": 2, "start": 6.0, "end": 8.0, "text": " [Music]", "no_speech_prob": 0.05, "avg_logprob": -0.3 },
                { "id": 3, "start": 2.0, "end": 1.0, "text": " bad timing", "no_speech_prob": 0.01, "avg_logprob": -0.2 },
                { "id": 4, "start": 8.5, "end": 9.5, "text": " mmm", "no_speech_prob": 0.9, "avg_logprob": -0.2 }
              ]
            }
            """;
    private static final String GROQ_VERBOSE_JSON_WITH_WORDS = """
            {
              "task": "transcribe",
              "language": "english",
              "duration": 12.5,
              "text": "Hello everyone. Welcome to our class.",
              "segments": [
                { "id": 0, "start": 0.0, "end": 2.4, "text": " Hello everyone.", "no_speech_prob": 0.01, "avg_logprob": -0.2 },
                { "id": 1, "start": 2.5, "end": 5.9, "text": " Welcome to our class.", "no_speech_prob": 0.02, "avg_logprob": -0.25 }
              ],
              "words": [
                { "word": "Hello", "start": 0.0, "end": 0.4 },
                { "word": "everyone.", "start": 0.4, "end": 2.4 },
                { "word": "Welcome", "start": 2.5, "end": 3.1 },
                { "word": "to", "start": 3.1, "end": 3.3 },
                { "word": "our", "start": 3.3, "end": 3.5 },
                { "word": "class.", "start": 3.5, "end": 5.9 }
              ]
            }
            """;

    private static MediaProcessingService newGroqService(Path uploadDir, String groqApiKey, String responseJson) {
        return new TestableMediaProcessingService(uploadDir, groqApiKey, responseJson, false);
    }

    /**
     * Service con override {@link MediaProcessingService#sendGroqRequest} để test cả luồng
     * {@code transcribeWithGroq} mà không cần gọi mạng thật.
     */
    private static final class TestableMediaProcessingService extends MediaProcessingService {
        private final String responseJson;
        private final boolean fail;

        TestableMediaProcessingService(Path uploadDir, String groqApiKey, String responseJson, boolean fail) {
            super(uploadDir.toString(), "yt-dlp", "ffmpeg", groqApiKey, "whisper-large-v3-turbo");
            this.responseJson = responseJson;
            this.fail = fail;
        }

        @Override
        protected String sendGroqRequest(Path audioFile) throws java.io.IOException {
            if (fail) {
                throw new java.io.IOException("Groq API HTTP 401: invalid api key");
            }
            return responseJson;
        }
    }

    @Test
    void parsesGroqWhisperSegmentsIntoSentences(@TempDir Path tmp) throws Exception {
        Path audioFile = tmp.resolve("full.mp3");
        Files.write(audioFile, new byte[]{1, 2, 3});

        MediaProcessingService service = newGroqService(tmp, "test-key", GROQ_VERBOSE_JSON);

        List<MediaProcessingService.SubtitleCue> cues = service.transcribeWithGroq(audioFile);
        assertThat(cues).isNotNull();
        List<MediaProcessingService.SentenceDraft> sentences = service.cuesToSentenceDrafts(cues);

        assertThat(sentences).extracting(MediaProcessingService.SentenceDraft::transcript)
                .containsExactly("Hello everyone.", "Welcome to our class.");
        assertThat(sentences.get(0).startTime()).isEqualTo(0.0);
        assertThat(sentences.get(1).startTime()).isEqualTo(2.5);
    }

    @Test
    void groqParserDropsMusicNoiseAndInvalidSegments() {
        MediaProcessingService service = new MediaProcessingService(
                "target/test-uploads", "yt-dlp", "ffmpeg", "", "whisper-large-v3-turbo");

        List<MediaProcessingService.SubtitleCue> cues = service.parseGroqResponse(GROQ_VERBOSE_JSON);

        assertThat(cues).extracting(MediaProcessingService.SubtitleCue::text)
                .containsExactly("Hello everyone.", "Welcome to our class.");
        assertThat(cues.get(0).startTime()).isEqualTo(0.0);
        assertThat(cues.get(0).endTime()).isEqualTo(2.4);
    }

    @Test
    void groqFallsBackWhenApiKeyBlank(@TempDir Path tmp) throws Exception {
        Path audioFile = tmp.resolve("full.mp3");
        Files.write(audioFile, new byte[]{1, 2, 3});

        MediaProcessingService service = newGroqService(tmp, "", GROQ_VERBOSE_JSON);

        assertThat(service.transcribeWithGroq(audioFile)).isNull();
    }

    @Test
    void groqFallsBackWhenRequestFails(@TempDir Path tmp) throws Exception {
        Path audioFile = tmp.resolve("full.mp3");
        Files.write(audioFile, new byte[]{1, 2, 3});

        MediaProcessingService service = new TestableMediaProcessingService(tmp, "test-key", null, true);

        assertThat(service.transcribeWithGroq(audioFile)).isNull();
    }

    @Test
    void groqFallsBackWhenAudioFileMissing(@TempDir Path tmp) {
        MediaProcessingService service = newGroqService(tmp, "test-key", GROQ_VERBOSE_JSON);

        assertThat(service.transcribeWithGroq(tmp.resolve("missing.mp3"))).isNull();
    }

    @Test
    void parsesGroqWordLevelTimestamps() {
        MediaProcessingService service = new MediaProcessingService(
                "target/test-uploads", "yt-dlp", "ffmpeg", "", "whisper-large-v3-turbo");

        List<MediaProcessingService.SubtitleCue> wordCues =
                service.parseGroqWordCues(GROQ_VERBOSE_JSON_WITH_WORDS);

        assertThat(wordCues).extracting(MediaProcessingService.SubtitleCue::text)
                .containsExactly("Hello", "everyone.", "Welcome", "to", "our", "class.");
        assertThat(wordCues.get(0).startTime()).isEqualTo(0.0);
        assertThat(wordCues.get(0).endTime()).isEqualTo(0.4);
        assertThat(wordCues.get(5).endTime()).isEqualTo(5.9);
    }

    @Test
    void groqWordCuesAreEmptyWhenApiDoesNotReturnWords() {
        MediaProcessingService service = new MediaProcessingService(
                "target/test-uploads", "yt-dlp", "ffmpeg", "", "whisper-large-v3-turbo");

        assertThat(service.parseGroqWordCues(GROQ_VERBOSE_JSON)).isEmpty();
        assertThat(service.parseGroqWordCues(null)).isEmpty();
    }

    @Test
    void groqDetailedTranscriptionCarriesBothSegmentAndWordCues(@TempDir Path tmp) throws Exception {
        Path audioFile = tmp.resolve("full.mp3");
        Files.write(audioFile, new byte[]{1, 2, 3});

        MediaProcessingService service = newGroqService(tmp, "test-key", GROQ_VERBOSE_JSON_WITH_WORDS);

        MediaProcessingService.GroqTranscription result =
                service.transcribeWithGroqDetailed(audioFile);

        assertThat(result).isNotNull();
        assertThat(result.segmentCues()).isNotEmpty();
        assertThat(result.wordCues()).hasSize(6);
    }

    /**
     * Request tới Groq phải xin CẢ {@code word} LẪN {@code segment}.
     * Đã kiểm chứng bằng request thật: nếu chỉ xin {@code word} thì Groq trả về
     * {@code segments = null} ⇒ {@code parseGroqResponse} rỗng ⇒
     * {@code transcribeWithGroqDetailed} trả null ⇒ toàn bộ bài rơi về phụ đề
     * YouTube (nguồn có độ lệch thời gian lớn hơn nhiều).
     */
    @Test
    void groqRequestAsksForBothWordAndSegmentTimestamps() throws Exception {
        MediaProcessingService service = new MediaProcessingService(
                "target/test-uploads", "yt-dlp", "ffmpeg", "test-key", "whisper-large-v3-turbo");

        java.lang.reflect.Method method = MediaProcessingService.class.getDeclaredMethod(
                "buildGroqMultipartBody", String.class, String.class, byte[].class);
        method.setAccessible(true);
        byte[] body = (byte[]) method.invoke(service, "----Boundary", "audio.mp3", new byte[]{1, 2, 3});
        String raw = new String(body, java.nio.charset.StandardCharsets.ISO_8859_1);

        assertThat(raw).contains("name=\"timestamp_granularities[]\"");
        assertThat(raw).contains("word");
        assertThat(raw).contains("segment");
        // Đúng 2 trường granularity: word + segment.
        assertThat(raw.split("timestamp_granularities\\[\\]", -1)).hasSize(3);
    }
}
