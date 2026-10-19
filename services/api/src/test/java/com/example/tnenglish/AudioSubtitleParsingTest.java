package com.example.tnenglish;

import com.example.tnenglish.dto.request.DictationSentenceRequest;
import com.example.tnenglish.service.impl.AudioProcessingImplement;
import com.example.tnenglish.service.interfaces.AudioProcessingService.SubtitleCue;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

/**
 * Kiểm tra parser phụ đề trên đúng định dạng auto-caption "cuộn" của YouTube
 * (placeholder khoảng trắng + timestamp chèn + hậu tố vị trí trên dòng timing).
 */
class AudioSubtitleParsingTest {

    // Trích từ file thật uploads/dictation/*/subs.en.en.vtt
    private static final String ROLLING_VTT = """
            WEBVTT
            Kind: captions
            Language: en

            00:00:00.880 --> 00:00:04.230 align:start position:0%
            \s
            Hi,<00:00:01.520><c> I'm</c><00:00:01.760><c> Ben.</c><00:00:02.480><c> I'm</c><00:00:02.720><c> here</c><00:00:02.879><c> to</c><00:00:03.120><c> learn</c><00:00:03.360><c> English.</c>

            00:00:04.230 --> 00:00:04.240 align:start position:0%
            Hi, I'm Ben. I'm here to learn English.
            \s

            00:00:04.240 --> 00:00:06.869 align:start position:0%
            Hi, I'm Ben. I'm here to learn English.
            &gt;&gt; And<00:00:04.480><c> I'm</c><00:00:04.640><c> Emma.</c><00:00:05.359><c> I'm</c><00:00:05.680><c> here</c><00:00:05.839><c> to</c><00:00:06.000><c> help.</c>

            00:00:06.869 --> 00:00:06.879 align:start position:0%
            &gt;&gt; And I'm Emma. I'm here to help.
            \s

            00:00:06.879 --> 00:00:08.549 align:start position:0%
            &gt;&gt; And I'm Emma. I'm here to help.
            &gt;&gt; Let's<00:00:07.200><c> learn</c><00:00:07.520><c> together.</c>

            00:00:08.549 --> 00:00:08.559 align:start position:0%
            &gt;&gt; Let's learn together.
            \s

            00:00:08.559 --> 00:00:10.670 align:start position:0%
            &gt;&gt; Let's learn together.
            &gt;&gt; Let's<00:00:08.880><c> learn</c><00:00:09.120><c> together.</c>
            """;

    private AudioProcessingImplement newService(Path uploadDir) {
        return new AudioProcessingImplement(uploadDir.toString(), "yt-dlp", "ffmpeg", "", "whisper-large-v3-turbo");
    }

    private AudioProcessingImplement newGroqService(Path uploadDir, String groqApiKey, String responseJson) {
        return new TestableAudioProcessingImplement(uploadDir, groqApiKey, responseJson);
    }

    /**
     * Service con override {@link AudioProcessingImplement#sendGroqRequest} để test cả
     * luồng {@code transcribeWithGroq} mà không cần gọi mạng thật.
     */
    private static final class TestableAudioProcessingImplement extends AudioProcessingImplement {
        private final String responseJson;
        private final boolean fail;

        TestableAudioProcessingImplement(Path uploadDir, String groqApiKey, String responseJson) {
            this(uploadDir, groqApiKey, responseJson, false);
        }

        TestableAudioProcessingImplement(Path uploadDir, String groqApiKey, String responseJson, boolean fail) {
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
    void parsesRollingYoutubeAutoCaptionsIntoSentences(@TempDir Path tmp) throws Exception {
        Path uploadDir = tmp.resolve("dictation");
        Path lessonDir = uploadDir.resolve("1");
        Files.createDirectories(lessonDir);
        Files.writeString(lessonDir.resolve("subs.en.en.vtt"), ROLLING_VTT);

        AudioProcessingImplement service = newService(uploadDir);

        List<SubtitleCue> cues = service.parseSubtitles("dictation/1/subs.en.en.vtt");
        List<DictationSentenceRequest> sentences = service.cuesToDictationSentences(cues);

        // 1) Phải ra được câu (regression cho bug "có sub mà không ra câu nào")
        assertThat(sentences).isNotEmpty();

        // 2) Mọi câu phải có thời gian hợp lệ: end > start, end != 0
        //    (regression cho bug parseTimeToSeconds trả 0 vì hậu tố "align/position")
        assertThat(sentences).allSatisfy(s -> {
            assertThat(s.endTime()).isGreaterThan(s.startTime());
            assertThat(s.endTime()).isGreaterThan(0.0);
        });

        // 3) Câu đầu phải đúng nội dung + mốc startTime của cue "mới" (0.88), không
        //    phải cue settled 10ms (4.23 -> 4.24). endTime câu trước lùi theo lead-out
        //    0.15s (4.24 - 0.15 = 4.09) để audio không lấn sang từ đầu câu sau.
        assertThat(sentences.get(0).transcript()).isEqualTo("Hi, I'm Ben. I'm here to learn English.");
        assertThat(sentences.get(0).startTime()).isCloseTo(0.88, org.assertj.core.data.Offset.offset(0.001));
        assertThat(sentences.get(0).endTime()).isCloseTo(4.09, org.assertj.core.data.Offset.offset(0.001));

        // 4) Không trùng lặp: caption cuộn lặp mỗi câu ~3 lần, parser phải khử
        List<String> transcripts = sentences.stream().map(DictationSentenceRequest::transcript).toList();
        assertThat(transcripts).doesNotHaveDuplicates();
        assertThat(transcripts).containsExactly(
                "Hi, I'm Ben. I'm here to learn English.",
                "And I'm Emma. I'm here to help.",
                "Let's learn together."
        );
    }

    @Test
    void splitsBySilenceGapWhenNoPunctuation(@TempDir Path tmp) {
        AudioProcessingImplement service = newService(tmp);

        List<SubtitleCue> cues = List.of(
                new SubtitleCue(0.0, 2.5, "welcome back to our english channel"),
                new SubtitleCue(3.6, 6.0, "today we are practicing dictation exercises")
        );

        List<DictationSentenceRequest> sentences = service.cuesToDictationSentences(cues);

        assertThat(sentences).extracting(DictationSentenceRequest::transcript)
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
    void backsOffEndTimeWhenSentencesAreAdjacent(@TempDir Path tmp) {
        AudioProcessingImplement service = newService(tmp);

        List<SubtitleCue> cues = List.of(
                new SubtitleCue(0.0, 4.23, "Hi, I'm Ben. I'm here to learn English."),
                new SubtitleCue(4.24, 6.87, "And I'm Emma. I'm here to help.")
        );

        List<DictationSentenceRequest> sentences = service.cuesToDictationSentences(cues);

        assertThat(sentences).hasSize(2);
        // Hai câu dính sát (gap 0.01s): endTime câu 1 lùi khỏi startTime câu 2 một khoảng
        // lead-out 0.15s (4.09s vs 4.24s) để audio không lấn sang từ đầu câu 2, và câu 2
        // bắt đầu đúng 4.24s
        assertThat(sentences.get(1).startTime()).isEqualTo(4.24);
        assertThat(sentences.get(0).endTime())
                .isCloseTo(4.09, org.assertj.core.data.Offset.offset(0.001));
        assertThat(sentences.get(0).endTime()).isLessThan(sentences.get(1).startTime());
        // Câu cuối không bị lùi
        assertThat(sentences.get(1).endTime()).isEqualTo(6.87);
    }

    @Test
    void protectsAbbreviationsAndDecimalNumbersFromSplitting(@TempDir Path tmp) {
        AudioProcessingImplement service = newService(tmp);

        List<SubtitleCue> cues = List.of(
                new SubtitleCue(0.0, 1.8, "Good morning Dr."),
                new SubtitleCue(1.9, 4.5, "Smith, the report costs 3.5 dollars.")
        );

        List<DictationSentenceRequest> sentences = service.cuesToDictationSentences(cues);

        assertThat(sentences).extracting(DictationSentenceRequest::transcript)
                .containsExactly("Good morning Dr. Smith, the report costs 3.5 dollars.");
        assertThat(sentences.get(0).startTime()).isEqualTo(0.0);
        assertThat(sentences.get(0).endTime()).isEqualTo(4.5);
    }

    @Test
    void protectsMrAndShortGreetingsFromSplitting(@TempDir Path tmp) {
        AudioProcessingImplement service = newService(tmp);

        List<SubtitleCue> cues = List.of(
                new SubtitleCue(0.0, 2.0, "This is Mr. Anderson speaking."),
                new SubtitleCue(2.5, 4.5, "Hi. I'm Tu, welcome to class.")
        );

        List<DictationSentenceRequest> sentences = service.cuesToDictationSentences(cues);

        assertThat(sentences).extracting(DictationSentenceRequest::transcript)
                .containsExactly(
                        "This is Mr. Anderson speaking.",
                        "Hi. I'm Tu, welcome to class."
                );
    }

    @Test
    void splitsSentenceEndingWithNumber(@TempDir Path tmp) {
        AudioProcessingImplement service = newService(tmp);

        List<SubtitleCue> cues = List.of(
                new SubtitleCue(0.0, 2.5, "The correct answer is 3."),
                new SubtitleCue(3.0, 5.0, "Let's check question 4 next.")
        );

        List<DictationSentenceRequest> sentences = service.cuesToDictationSentences(cues);

        assertThat(sentences).extracting(DictationSentenceRequest::transcript)
                .containsExactly(
                        "The correct answer is 3.",
                        "Let's check question 4 next."
                );
        assertThat(sentences.get(0).endTime()).isEqualTo(2.5);
        assertThat(sentences.get(1).startTime()).isEqualTo(3.0);
    }

    @Test
    void handlesMixedRollingAndNormalVttCues(@TempDir Path tmp) throws Exception {
        Path uploadDir = tmp.resolve("dictation");
        Path lessonDir = uploadDir.resolve("2");
        Files.createDirectories(lessonDir);

        String mixedVtt = """
                WEBVTT

                00:00:00.500 --> 00:00:02.000
                Hello<00:00:01.000><c> everyone</c>

                00:00:02.500 --> 00:00:04.500
                Welcome to our class today.
                """;

        Files.writeString(lessonDir.resolve("subs.en.vtt"), mixedVtt);

        AudioProcessingImplement service = newService(uploadDir);
        List<SubtitleCue> cues = service.parseSubtitles("dictation/2/subs.en.vtt");

        assertThat(cues).extracting(SubtitleCue::text)
                .containsExactly("Hello everyone", "Welcome to our class today.");
    }

    @Test
    void ignoresInvalidAndReversedCueTimings(@TempDir Path tmp) {
        AudioProcessingImplement service = newService(tmp);

        List<SubtitleCue> cues = List.of(
                new SubtitleCue(5.0, 3.0, "Reversed timing cue"),
                new SubtitleCue(-1.0, 2.0, "Negative start time"),
                new SubtitleCue(2.0, 2.0, "Zero duration cue"),
                new SubtitleCue(Double.NaN, 3.0, "NaN time cue"),
                new SubtitleCue(0.0, 2.5, "This is a valid sentence.")
        );

        List<DictationSentenceRequest> sentences = service.cuesToDictationSentences(cues);

        assertThat(sentences).extracting(DictationSentenceRequest::transcript)
                .containsExactly("This is a valid sentence.");
        assertThat(sentences.get(0).startTime()).isEqualTo(0.0);
        assertThat(sentences.get(0).endTime()).isEqualTo(2.5);
    }

    @Test
    void parsesRollUpCaptionsWithSpeakerChangeMarkers(@TempDir Path tmp) throws Exception {
        Path uploadDir = tmp.resolve("dictation");
        Path lessonDir = uploadDir.resolve("3");
        Files.createDirectories(lessonDir);

        String rollUpVtt = """
                WEBVTT

                00:00:06.240 --> 00:00:14.480
                Unit two, let's recycle.
                &gt;&gt; Hi, Jane. Have you heard about the new

                00:00:12.320 --> 00:00:19.760
                laws to help people recycle?
                &gt;&gt; I heard about them on the news last

                00:00:16.720 --> 00:00:24.400
                night. I don't think I like them.
                """;

        Files.writeString(lessonDir.resolve("subs.en.vtt"), rollUpVtt);

        AudioProcessingImplement service = newService(uploadDir);
        List<SubtitleCue> cues = service.parseSubtitles("dictation/3/subs.en.vtt");
        List<DictationSentenceRequest> sentences = service.cuesToDictationSentences(cues);

        assertThat(sentences).extracting(DictationSentenceRequest::transcript)
                .containsExactly(
                        "Unit two, let's recycle.",
                        "Hi, Jane. Have you heard about the new laws to help people recycle?",
                        "I heard about them on the news last night. I don't think I like them."
                );
        // Verify sentence 0 and sentence 1 do NOT have identical start times
        assertThat(sentences.get(0).startTime()).isLessThan(sentences.get(1).startTime());
        assertThat(sentences.get(0).endTime()).isLessThanOrEqualTo(sentences.get(1).startTime());
    }

    @Test
    void splitsMultiLineCueWithoutDuplicatingTimestamps(@TempDir Path tmp) throws Exception {
        Path uploadDir = tmp.resolve("dictation");
        Path lessonDir = uploadDir.resolve("10");
        Files.createDirectories(lessonDir);

        String vtt = """
                WEBVTT

                00:00:08.559 --> 00:00:16.720
                Cell phone messages.
                >> I need to check my messages.

                00:00:13.920 --> 00:00:21.439
                >> How are you going to do that?
                """;

        Files.writeString(lessonDir.resolve("subs.en.vtt"), vtt);

        AudioProcessingImplement service = newService(uploadDir);
        List<SubtitleCue> cues = service.parseSubtitles("dictation/10/subs.en.vtt");
        List<DictationSentenceRequest> sentences = service.cuesToDictationSentences(cues);

        assertThat(sentences).extracting(DictationSentenceRequest::transcript)
                .containsExactly(
                        "Cell phone messages.",
                        "I need to check my messages.",
                        "How are you going to do that?"
                );

        // Crucial: Sentence #1 and #2 must NOT share the identical 00:08 - 00:16 interval
        assertThat(sentences.get(0).startTime()).isEqualTo(8.559);
        assertThat(sentences.get(0).endTime()).isLessThan(sentences.get(1).endTime());
        assertThat(sentences.get(1).startTime()).isGreaterThan(sentences.get(0).startTime());
        // endTime câu #2 lùi khỏi startTime câu #3 (13.92s) lead-out 0.15s -> 13.77s
        assertThat(sentences.get(1).endTime())
                .isCloseTo(13.77, org.assertj.core.data.Offset.offset(0.001));
    }

    @Test
    void usesNextFrameStartAsRollUpSpeechWindow(@TempDir Path tmp) throws Exception {
        Path uploadDir = tmp.resolve("dictation");
        Path lessonDir = uploadDir.resolve("11");
        Files.createDirectories(lessonDir);

        // Frame đầu hiển thị tới 5.0s nhưng frame kế bắt đầu ở 3.0s: speechWindow phải
        // kết thúc ở 3.0s (mốc frame sau), không kéo dài tới frame.end = 5.0s.
        String vtt = """
                WEBVTT

                00:00:01.000 --> 00:00:05.000
                Alpha beta gamma

                00:00:03.000 --> 00:00:07.000
                delta epsilon
                """;

        Files.writeString(lessonDir.resolve("subs.en.vtt"), vtt);

        AudioProcessingImplement service = newService(uploadDir);
        List<SubtitleCue> cues = service.parseSubtitles("dictation/11/subs.en.vtt");

        assertThat(cues).extracting(SubtitleCue::text)
                .containsExactly("Alpha beta gamma", "delta epsilon");
        assertThat(cues.get(0).startTime()).isEqualTo(1.0);
        assertThat(cues.get(0).endTime())
                .isCloseTo(3.0, org.assertj.core.data.Offset.offset(0.001));
        assertThat(cues.get(1).startTime()).isEqualTo(3.0);
        assertThat(cues.get(1).endTime()).isEqualTo(7.0);
    }

    // ===== JSON3 + nhạc outro / câu cuối =====

    // Trích cấu trúc file json3 thật của YouTube: event không segs, event [Music],
    // các event chồng lấn (dDurationMs teleprompter lớn hơn khoảng cách tới event sau).
    private static final String JSON3_WITH_OVERLAP_AND_OUTRO = """
            {
              "wireMagic": "pb3",
              "events": [
                { "tStartMs": 0, "id": 1 },
                { "tStartMs": 320, "dDurationMs": 14260, "segs": [ { "utf8": "[Music]" } ] },
                { "tStartMs": 18800, "dDurationMs": 10319, "segs": [ { "utf8": "We're no strangers to\\nlove. You know the rules and so do" } ] },
                { "tStartMs": 25960, "dDurationMs": 8400, "segs": [ { "utf8": "I. I feel commitments from what I'm\\nthinking" } ] },
                { "tStartMs": 90000, "dDurationMs": 20000, "segs": [ { "utf8": "[Music]" } ] },
                { "tStartMs": 110000, "dDurationMs": 12000, "segs": [ { "utf8": "[Applause]" } ] }
              ]
            }
            """;

    @Test
    void parsesJson3AndClampsOverlappingEndTimes(@TempDir Path tmp) {
        AudioProcessingImplement service = newService(tmp);

        List<SubtitleCue> cues = service.parseJson3(JSON3_WITH_OVERLAP_AND_OUTRO);

        // event không có segs + event chỉ nhạc bị loại hoàn toàn
        assertThat(cues).extracting(SubtitleCue::text).containsExactly(
                "We're no strangers to love. You know the rules and so do",
                "I. I feel commitments from what I'm thinking"
        );

        // cue 0: dur teleprompter (10.319s) bị cắt bởi startTime cue kế (25.96)
        assertThat(cues.get(0).startTime()).isEqualTo(18.8);
        assertThat(cues.get(0).endTime()).isCloseTo(25.96, org.assertj.core.data.Offset.offset(0.001));
        assertThat(cues.get(1).startTime()).isEqualTo(25.96);

        // BẮT BUỘC: mọi cue endTime <= startTime cue kế tiếp
        for (int i = 0; i < cues.size() - 1; i++) {
            assertThat(cues.get(i).endTime()).isLessThanOrEqualTo(cues.get(i + 1).startTime());
        }
    }

    @Test
    void parsesJson3WordLevelOffsets(@TempDir Path tmp) {
        AudioProcessingImplement service = newService(tmp);

        String json3 = """
                {
                  "events": [
                    { "tStartMs": 10000, "dDurationMs": 2000, "segs": [
                      { "utf8": "Hello", "tOffsetMs": 0 },
                      { "utf8": " world", "tOffsetMs": 1000 }
                    ] }
                  ]
                }
                """;

        List<SubtitleCue> cues = service.parseJson3(json3);

        assertThat(cues).hasSize(2);
        assertThat(cues.get(0).text()).isEqualTo("Hello");
        assertThat(cues.get(0).startTime()).isEqualTo(10.0);
        assertThat(cues.get(0).endTime()).isEqualTo(11.0);
        assertThat(cues.get(1).text()).isEqualTo("world");
        assertThat(cues.get(1).startTime()).isEqualTo(11.0);
        assertThat(cues.get(1).endTime()).isEqualTo(12.0);
    }

    @Test
    void parseSrv1ClampsTeleprompterDurationToNextCue(@TempDir Path tmp) {
        AudioProcessingImplement service = newService(tmp);

        String srv1 = "<?xml version=\"1.0\" encoding=\"utf-8\" ?><transcript>"
                + "<text start=\"0.32\" dur=\"14.26\">[Music]</text>"
                + "<text start=\"18.8\" dur=\"7.16\">We're no strangers to</text>"
                + "<text start=\"21.8\" dur=\"7.319\">love. You know the rules</text>"
                + "</transcript>";

        List<SubtitleCue> cues = service.parseSrv1(srv1);

        assertThat(cues).hasSize(2);
        // dur của srv1 là thời gian hiển thị teleprompter → cắt tại startTime cue kế
        assertThat(cues.get(0).startTime()).isEqualTo(18.8);
        assertThat(cues.get(0).endTime()).isCloseTo(21.8, org.assertj.core.data.Offset.offset(0.001));
        assertThat(cues.get(1).startTime()).isEqualTo(21.8);
        assertThat(cues.get(1).endTime()).isGreaterThan(cues.get(1).startTime());
    }

    @Test
    void parsesJson3FileAndDropsTrailingMusicOutro(@TempDir Path tmp) throws Exception {
        Path uploadDir = tmp.resolve("dictation");
        Path lessonDir = uploadDir.resolve("20");
        Files.createDirectories(lessonDir);
        Files.writeString(lessonDir.resolve("subs.en.json3"), """
                {
                  "events": [
                    { "tStartMs": 0, "dDurationMs": 4000, "segs": [ { "utf8": "This is the first." } ] },
                    { "tStartMs": 4000, "dDurationMs": 4000, "segs": [ { "utf8": "This is the last sentence." } ] },
                    { "tStartMs": 8000, "dDurationMs": 12000, "segs": [ { "utf8": "\\n[Music]" } ] },
                    { "tStartMs": 20000, "dDurationMs": 8000, "segs": [ { "utf8": "[Applause]" } ] }
                  ]
                }
                """);

        AudioProcessingImplement service = newService(uploadDir);
        List<SubtitleCue> cues = service.parseSubtitles("dictation/20/subs.en.json3");
        List<DictationSentenceRequest> sentences = service.cuesToDictationSentences(cues);

        assertThat(sentences).extracting(DictationSentenceRequest::transcript)
                .containsExactly("This is the first.", "This is the last sentence.");
        // mốc kết thúc câu cuối không kéo vào đoạn nhạc outro (bắt đầu 8.0s)
        assertThat(sentences.get(1).endTime())
                .isCloseTo(8.0, org.assertj.core.data.Offset.offset(0.001));
    }

    @Test
    void lastSentenceNotExtendedByTrailingMusicCue(@TempDir Path tmp) {
        AudioProcessingImplement service = newService(tmp);

        List<SubtitleCue> cues = List.of(
                new SubtitleCue(0.0, 4.0, "First line of speech."),
                new SubtitleCue(4.0, 8.0, "Second is the last spoken."),
                new SubtitleCue(8.0, 20.0, "[Music]"),
                new SubtitleCue(20.0, 25.0, "[Applause]")
        );

        List<DictationSentenceRequest> sentences = service.cuesToDictationSentences(cues);

        assertThat(sentences).extracting(DictationSentenceRequest::transcript)
                .containsExactly("First line of speech.", "Second is the last spoken.");
        assertThat(sentences.get(sentences.size() - 1).endTime())
                .isCloseTo(8.0, org.assertj.core.data.Offset.offset(0.001));
    }

    // ===== Regression: file thật uploads/dictation/18/subs.en.en.json3 =====
    // YouTube auto-caption json3 nhét dấu đổi người nói ">>" vào GIỮA cue (nối nhiều
    // dòng bằng '\n'), và cue cuối bị dDurationMs kéo dài tới tận hết video (chứa nhạc
    // outro). Bug người dùng phản ánh: ">>" hiện ra, câu giới thiệu bị gộp với câu người
    // nói, và câu cuối chỉ phát nhạc.
    private static final String REAL_LESSON_18_JSON3 = """
            {
              "wireMagic": "pb3",
              "events": [
                { "tStartMs": 0, "id": 1 },
                { "tStartMs": 3020, "dDurationMs": 3079, "segs": [ { "utf8": "[Music]" } ] },
                { "tStartMs": 7440, "dDurationMs": 9280, "segs": [ { "utf8": "Unit one, a picnic by the river.\\n>> This is a good spot. Let's stop and have" } ] },
                { "tStartMs": 14400, "dDurationMs": 7039, "segs": [ { "utf8": "our picnic next to the river.\\n>> Good idea. Walking always makes me" } ] },
                { "tStartMs": 19359, "dDurationMs": 7920, "segs": [ { "utf8": "hungry. I'm ready for lunch.\\n>> We can sit here on the grass. Oh no," } ] },
                { "tStartMs": 25039, "dDurationMs": 6080, "segs": [ { "utf8": "someone forgot to throw these empty\\npaper bags away. There is litter" } ] },
                { "tStartMs": 29840, "dDurationMs": 6559, "segs": [ { "utf8": "everywhere.\\n>> Why do people always leave litter" } ] },
                { "tStartMs": 33360, "dDurationMs": 7920, "segs": [ { "utf8": "around? It's not a nice thing to do. It\\nspoils other people's picnics." } ] },
                { "tStartMs": 38640, "dDurationMs": 8480, "segs": [ { "utf8": ">> I think they are lazy. Or maybe they\\njust don't care. Look, there are some" } ] },
                { "tStartMs": 44239, "dDurationMs": 6480, "segs": [ { "utf8": "empty cans and glass bottles under that\\ntree, too." } ] },
                { "tStartMs": 48320, "dDurationMs": 7919, "segs": [ { "utf8": ">> People should clean up before they leave\\nand not leave litter lying around." } ] },
                { "tStartMs": 53199, "dDurationMs": 7520, "segs": [ { "utf8": ">> That's right. Well, after our picnic,\\nlet's pick up all the litter we can and" } ] },
                { "tStartMs": 59039, "dDurationMs": 6480, "segs": [ { "utf8": "take it out of here.\\n>> Okay. And next week, let's come back" } ] },
                { "tStartMs": 63120, "dDurationMs": 11759, "segs": [ { "utf8": "with friends and pick up some more.\\n>> Good idea." } ] },
                { "tStartMs": 68300, "dDurationMs": 6579, "segs": [ { "utf8": "[Music]" } ] }
              ]
            }
            """;

    @Test
    void stripsSpeakerChangeMarkerAndSeparatesIntroFromSpeaker(@TempDir Path tmp) {
        AudioProcessingImplement service = newService(tmp);

        List<SubtitleCue> cues = service.parseJson3(REAL_LESSON_18_JSON3);
        List<DictationSentenceRequest> sentences = service.cuesToDictationSentences(cues);
        List<String> transcripts = sentences.stream().map(DictationSentenceRequest::transcript).toList();

        // (1) Học sinh không bao giờ gõ '>>', nên nó tuyệt đối không được lọt vào transcript.
        assertThat(transcripts).allSatisfy(t -> assertThat(t).doesNotContain(">>"));

        // (2) Câu giới thiệu bài và câu người nói KHÔNG được gộp chung.
        assertThat(transcripts.get(0)).isEqualTo("Unit one, a picnic by the river.");
        assertThat(transcripts.get(1)).startsWith("This is a good spot.");
        assertThat(transcripts.get(1)).endsWith("our picnic next to the river.");
    }

    @Test
    void lastSentenceDoesNotSwallowTrailingMusicOutro(@TempDir Path tmp) {
        AudioProcessingImplement service = newService(tmp);

        List<SubtitleCue> cues = service.parseJson3(REAL_LESSON_18_JSON3);
        List<DictationSentenceRequest> sentences = service.cuesToDictationSentences(cues);

        DictationSentenceRequest last = sentences.get(sentences.size() - 1);
        DictationSentenceRequest secondLast = sentences.get(sentences.size() - 2);

        // Nhạc outro bắt đầu ở 68.3s: câu cuối "Good idea." phải kết thúc TRƯỚC đó.
        assertThat(last.transcript()).isEqualTo("Good idea.");
        assertThat(last.endTime()).isGreaterThan(last.startTime());
        assertThat(last.endTime()).isLessThan(68.3);

        // Câu áp chót không được nuốt khoảng thời gian phát của câu cuối.
        assertThat(secondLast.endTime()).isLessThanOrEqualTo(last.startTime());
        assertThat(secondLast.endTime()).isLessThan(68.3);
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

    @Test
    void parsesGroqWhisperSegmentsIntoSentences(@TempDir Path tmp) throws Exception {
        Path audioFile = tmp.resolve("full.mp3");
        Files.write(audioFile, new byte[]{1, 2, 3});

        AudioProcessingImplement service = newGroqService(tmp, "test-key", GROQ_VERBOSE_JSON);

        List<SubtitleCue> cues = service.transcribeWithGroq(audioFile);
        assertThat(cues).isNotNull();
        List<DictationSentenceRequest> sentences = service.cuesToDictationSentences(cues);

        assertThat(sentences).extracting(DictationSentenceRequest::transcript)
                .containsExactly("Hello everyone.", "Welcome to our class.");
        assertThat(sentences.get(0).startTime()).isEqualTo(0.0);
        assertThat(sentences.get(1).startTime()).isEqualTo(2.5);
    }

    @Test
    void groqParserDropsMusicNoiseAndInvalidSegments(@TempDir Path tmp) {
        AudioProcessingImplement service = newService(tmp);

        List<SubtitleCue> cues = service.parseGroqResponse(GROQ_VERBOSE_JSON);

        assertThat(cues).extracting(SubtitleCue::text)
                .containsExactly("Hello everyone.", "Welcome to our class.");
        assertThat(cues.get(0).startTime()).isEqualTo(0.0);
        assertThat(cues.get(0).endTime()).isEqualTo(2.4);
    }

    @Test
    void groqFallsBackWhenApiKeyBlank(@TempDir Path tmp) throws Exception {
        Path audioFile = tmp.resolve("full.mp3");
        Files.write(audioFile, new byte[]{1, 2, 3});

        AudioProcessingImplement service = newGroqService(tmp, "", GROQ_VERBOSE_JSON);

        assertThat(service.transcribeWithGroq(audioFile)).isNull();
    }

    @Test
    void groqFallsBackWhenRequestFails(@TempDir Path tmp) throws Exception {
        Path audioFile = tmp.resolve("full.mp3");
        Files.write(audioFile, new byte[]{1, 2, 3});

        AudioProcessingImplement service = new TestableAudioProcessingImplement(tmp, "test-key", null, true);

        assertThat(service.transcribeWithGroq(audioFile)).isNull();
    }

    @Test
    void groqFallsBackWhenAudioFileMissing(@TempDir Path tmp) {
        AudioProcessingImplement service = newGroqService(tmp, "test-key", GROQ_VERBOSE_JSON);

        assertThat(service.transcribeWithGroq(tmp.resolve("missing.mp3"))).isNull();
    }
}
