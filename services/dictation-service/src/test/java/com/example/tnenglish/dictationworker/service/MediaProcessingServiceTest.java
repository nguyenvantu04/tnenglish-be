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
}
