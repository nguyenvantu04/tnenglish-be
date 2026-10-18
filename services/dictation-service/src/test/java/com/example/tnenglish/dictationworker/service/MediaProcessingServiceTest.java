package com.example.tnenglish.dictationworker.service;

import org.junit.jupiter.api.Test;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

class MediaProcessingServiceTest {

    private static final String ROLLING_VTT = """
            WEBVTT
            Kind: captions
            Language: en

            00:00:00.880 --> 00:00:04.230 align:start position:0%
            \s
            Hi,<00:00:01.520><c> I'm</c><00:00:01.760><c> Ben.</c><00:00:02.480><c> I'm</c><00:00:02.720><c> here</c><00:00:02.879><c> to</c><00:00:03.120><c> learn</c><00:00:03.360><c> English.</c>

            00:00:04.230 --> 00:00:04.240 align:start position:0%
            Hi, I'm Ben. I'm here to learn English.

            00:00:04.240 --> 00:00:06.869 align:start position:0%
            Hi, I'm Ben. I'm here to learn English.
            &gt;&gt; And<00:00:04.480><c> I'm</c><00:00:04.640><c> Emma.</c><00:00:05.359><c> I'm</c><00:00:05.680><c> here</c><00:00:05.839><c> to</c><00:00:06.000><c> help.</c>

            00:00:06.869 --> 00:00:06.879 align:start position:0%
            &gt;&gt; And I'm Emma. I'm here to help.

            00:00:06.879 --> 00:00:08.549 align:start position:0%
            &gt;&gt; And I'm Emma. I'm here to help.
            &gt;&gt; Let's<00:00:07.200><c> learn</c><00:00:07.520><c> together.</c>

            00:00:08.549 --> 00:00:08.559 align:start position:0%
            &gt;&gt; Let's learn together.

            00:00:08.559 --> 00:00:10.670 align:start position:0%
            &gt;&gt; Let's learn together.
            &gt;&gt; Let's<00:00:08.880><c> learn</c><00:00:09.120><c> together.</c>
            """;

    @Test
    void preservesRollingYoutubeCaptionParsing() {
        MediaProcessingService service = new MediaProcessingService("target/test-uploads", "yt-dlp", "ffmpeg");

        List<MediaProcessingService.SubtitleCue> cues = service.parseVtt(ROLLING_VTT);
        List<MediaProcessingService.SentenceDraft> sentences = service.cuesToSentenceDrafts(cues);

        assertThat(sentences).extracting(MediaProcessingService.SentenceDraft::transcript)
                .containsExactly(
                        "Hi, I'm Ben. I'm here to learn English.",
                        "And I'm Emma. I'm here to help.",
                        "Let's learn together."
                );
        assertThat(sentences).allSatisfy(sentence -> {
            assertThat(sentence.endTime()).isGreaterThan(sentence.startTime());
            assertThat(sentence.endTime()).isGreaterThan(0.0);
        });
    }

    @Test
    void splitsBySilenceGapWhenNoPunctuation() {
        MediaProcessingService service = new MediaProcessingService("target/test-uploads", "yt-dlp", "ffmpeg");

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
        MediaProcessingService service = new MediaProcessingService("target/test-uploads", "yt-dlp", "ffmpeg");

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
        MediaProcessingService service = new MediaProcessingService("target/test-uploads", "yt-dlp", "ffmpeg");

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
        MediaProcessingService service = new MediaProcessingService("target/test-uploads", "yt-dlp", "ffmpeg");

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
    void handlesMixedRollingAndNormalVttCues() {
        MediaProcessingService service = new MediaProcessingService("target/test-uploads", "yt-dlp", "ffmpeg");

        String mixedVtt = """
                WEBVTT

                00:00:00.500 --> 00:00:02.000
                Hello<00:00:01.000><c> everyone</c>

                00:00:02.500 --> 00:00:04.500
                Welcome to our class today.
                """;

        List<MediaProcessingService.SubtitleCue> cues = service.parseVtt(mixedVtt);

        assertThat(cues).extracting(MediaProcessingService.SubtitleCue::text)
                .containsExactly("Hello everyone", "Welcome to our class today.");
    }

    @Test
    void ignoresInvalidAndReversedCueTimings() {
        MediaProcessingService service = new MediaProcessingService("target/test-uploads", "yt-dlp", "ffmpeg");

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
    void parsesRollUpCaptionsWithSpeakerChangeMarkers() {
        MediaProcessingService service = new MediaProcessingService("target/test-uploads", "yt-dlp", "ffmpeg");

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

        List<MediaProcessingService.SubtitleCue> cues = service.parseVtt(rollUpVtt);
        List<MediaProcessingService.SentenceDraft> sentences = service.cuesToSentenceDrafts(cues);

        assertThat(sentences).extracting(MediaProcessingService.SentenceDraft::transcript)
                .containsExactly(
                        "Unit two, let's recycle.",
                        "Hi, Jane. Have you heard about the new laws to help people recycle?",
                        "I heard about them on the news last night. I don't think I like them."
                );
    }

    @Test
    void usesNextFrameStartAsRollUpSpeechWindow() {
        MediaProcessingService service = new MediaProcessingService("target/test-uploads", "yt-dlp", "ffmpeg");

        // Frame đầu hiển thị tới 5.0s nhưng frame kế bắt đầu ở 3.0s: speechWindow phải
        // kết thúc ở 3.0s (mốc frame sau), không kéo dài tới frame.end = 5.0s.
        String vtt = """
                WEBVTT

                00:00:01.000 --> 00:00:05.000
                Alpha beta gamma

                00:00:03.000 --> 00:00:07.000
                delta epsilon
                """;

        List<MediaProcessingService.SubtitleCue> cues = service.parseVtt(vtt);

        assertThat(cues).extracting(MediaProcessingService.SubtitleCue::text)
                .containsExactly("Alpha beta gamma", "delta epsilon");
        assertThat(cues.get(0).startTime()).isEqualTo(1.0);
        assertThat(cues.get(0).endTime())
                .isCloseTo(3.0, org.assertj.core.data.Offset.offset(0.001));
        assertThat(cues.get(1).startTime()).isEqualTo(3.0);
        assertThat(cues.get(1).endTime()).isEqualTo(7.0);
    }

    @Test
    void appliesAsymmetricLeadInAndLeadOut() {
        MediaProcessingService service = new MediaProcessingService("target/test-uploads", "yt-dlp", "ffmpeg");

        List<MediaProcessingService.SubtitleCue> cues = List.of(
                new MediaProcessingService.SubtitleCue(0.0, 4.23, "Hi, I'm Ben. I'm here to learn English."),
                new MediaProcessingService.SubtitleCue(4.24, 6.87, "And I'm Emma. I'm here to help.")
        );

        List<MediaProcessingService.SentenceDraft> sentences = service.cuesToSentenceDrafts(cues);

        assertThat(sentences).hasSize(2);
        assertThat(sentences.get(1).startTime()).isEqualTo(4.24);
        assertThat(sentences.get(0).endTime())
                .isCloseTo(4.19, org.assertj.core.data.Offset.offset(0.001));
        assertThat(sentences.get(0).endTime()).isLessThan(sentences.get(1).startTime());
        assertThat(sentences.get(1).endTime()).isEqualTo(6.87);
    }
}
