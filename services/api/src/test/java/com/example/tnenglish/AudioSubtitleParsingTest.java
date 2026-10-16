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
        return new AudioProcessingImplement(uploadDir.toString(), "yt-dlp", "ffmpeg");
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

        // 3) Câu đầu phải đúng nội dung + mốc thời gian của cue "mới" (0.88 -> 4.23),
        //    không phải cue settled 10ms (4.23 -> 4.24)
        assertThat(sentences.get(0).transcript()).isEqualTo("Hi, I'm Ben. I'm here to learn English.");
        assertThat(sentences.get(0).startTime()).isCloseTo(0.88, org.assertj.core.data.Offset.offset(0.001));
        assertThat(sentences.get(0).endTime()).isCloseTo(4.23, org.assertj.core.data.Offset.offset(0.001));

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
    }
}
