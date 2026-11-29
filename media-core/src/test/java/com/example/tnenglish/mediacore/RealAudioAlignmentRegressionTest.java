package com.example.tnenglish.mediacore;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Assumptions;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import static org.assertj.core.api.Assertions.*;

/** Opt-in LOCAL real-media fixtures. No downloads, STT, database, HTTP or lesson writes.
 * Acoustic checks establish bounded quiet cuts, NOT completeness of every phoneme. */
class RealAudioAlignmentRegressionTest {
    @ParameterizedTest(name="existing real audio fixture {0}")
    @ValueSource(ints={-1,0,1,2,3})
    void preservesTranscriptAndScreensRealAudioWithoutSilentlyCertifyingWeakAlignment(int fixture) throws Exception {
        String configured=System.getProperty("tnenglish.audioRegressionRoot");
        Assumptions.assumeTrue(configured!=null && !configured.isBlank(),"Opt in with -Dtnenglish.audioRegressionRoot=<local fixture directory>");
        Path root=Path.of(configured);
        String stem=fixture<0?"lesson49":"four-flow-"+fixture;
        JsonNode saved=new ObjectMapper().readTree(root.resolve(stem+".json").toFile());
        byte[] bytes=Files.readAllBytes(root.resolve(stem+".f32"));
        var buffer=ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN).asFloatBuffer();
        float[] pcm=new float[buffer.remaining()];buffer.get(pcm);
        List<MediaSentence> source=new ArrayList<>();
        for(JsonNode s:saved.path("sentences")) {
            List<MediaWordTiming> words=new ArrayList<>();
            for(JsonNode w:s.path("word_timings"))words.add(new MediaWordTiming(w.path("text").asText(),w.path("start").asDouble(),w.path("end").asDouble()));
            source.add(new MediaSentence(s.path("order_index").asInt(),s.path("start_time").asDouble(),s.path("end_time").asDouble(),s.path("transcript").asText(),words));
        }
        Path repository=Path.of(System.getProperty("tnenglish.audioRepositoryRoot","..")).toAbsolutePath().normalize();
        String[] files={"uploads/dictation/47/full.mp3","uploads/dictation/48/full.mp3",
                "uploads/shadowing/catalog/lesson-46/full.mp3","uploads/shadowing/catalog/lesson-47/full.mp3"};
        Path media=repository.resolve(fixture<0?"uploads/dictation/49/full.mp3":files[fixture]);
        Path model=repository.resolve("models/wav2vec2-base-960h-quantized.onnx");
        try(var aligner=new Wav2Vec2Aligner(model,true,false)) {
            var alignment=aligner.alignDetailed(source,pcm,true);
            var vad=SileroVadEngine.detectChecked(pcm);
            assertThat(vad.problems()).isEmpty();
            assertThat(alignment.sentences()).hasSize(source.size());
            assertThat(alignment.sentences()).extracting(MediaSentence::transcript)
                    .containsExactlyElementsOf(source.stream().map(MediaSentence::transcript).toList());
            var bounds=SilenceSnapper.snap(alignment.sentences().stream().map(s->new SilenceSnapper.Bounds(s.startTime(),s.endTime())).toList(),vad.silences(),pcm,true);
            List<MediaSentence> proposal=new ArrayList<>();
            for(int i=0;i<bounds.size();i++) {
                var s=alignment.sentences().get(i);var b=bounds.get(i);
                proposal.add(new MediaSentence(s.orderIndex(),b.start(),b.end(),s.transcript(),s.wordTimings()));
            }
            proposal=AcousticBoundaryRefiner.refine(proposal,pcm);
            for(var sentence:proposal) {
                double endDbfs=20*Math.log10(Math.max(1e-8,AudioBoundaryQuality.rms(pcm,sentence.endTime())));
                assertThat(endDbfs).as("%s end %.3f",sentence.transcript(),sentence.endTime()).isLessThan(-40);
            }
            var quality=AudioBoundaryQuality.inspect(proposal,pcm,media,alignment.problems());
            // These controls contain known weak/discontinuous words: never lower thresholds to force PASS.
            assertThat(alignment.problems()).isNotEmpty();assertThat(quality.passed()).isFalse();
            assertThat(quality.status()).isEqualTo("NEEDS_REVIEW");
            if(fixture<0) {
                var amount=proposal.stream().filter(s->s.transcript().contains("$10")).findFirst().orElseThrow();
                var cue=amount.wordTimings().stream().filter(w->w.text().contains("$10")).findFirst().orElseThrow();
                assertThat(cue.end()).isGreaterThan(58.7); // spoken DOLLARS is included, not just TEN
                assertThat(amount.endTime()).isBetween(59.03,59.23);
                assertThat(AudioBoundaryQuality.rms(pcm,amount.endTime())).isLessThan(.001);
                assertThat(AudioBoundaryQuality.inspectStored(source,alignment,pcm,media).passed()).isFalse();
            }
        }
    }
}
