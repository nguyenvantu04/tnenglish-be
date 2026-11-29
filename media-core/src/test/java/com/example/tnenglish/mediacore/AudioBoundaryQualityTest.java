package com.example.tnenglish.mediacore;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;

import static org.assertj.core.api.Assertions.*;

class AudioBoundaryQualityTest {
    @TempDir Path temp;
    private static MediaSentence sentence(double start,double end,String text,MediaWordTiming... words) {
        return new MediaSentence(0,start,end,text,List.of(words));
    }
    private Path media() throws Exception { return Files.write(temp.resolve("source.bin"),new byte[]{1,2,3}); }
    private static float[] signal() {
        float[] pcm=new float[48000];
        for(int i=8000;i<24000;i++) pcm[i]=(float)(.3*Math.sin(i*.1));
        return pcm;
    }
    @Test void safeBoundsAndCompleteWordsProduceVersionedRoundTrippableReport() throws Exception {
        var sentences=List.of(sentence(0,1.7,"Hello.",new MediaWordTiming("Hello.",.5,1.5)));
        Path path=media();var report=AudioBoundaryQuality.inspect(sentences,signal(),path,List.of());
        assertThat(report.passed()).isTrue();
        var decoded=AudioBoundaryQuality.fromJson(AudioBoundaryQuality.toJson(report));
        assertThat(decoded).isEqualTo(report);
        assertThatCode(()->AudioBoundaryQuality.requirePublishable(AudioBoundaryQuality.toJson(report),sentences,path)).doesNotThrowAnyException();
    }
    @Test void quietTimingAloneCannotCertifyFallbackOrMissingDisplayWords() throws Exception {
        var incomplete=List.of(sentence(0,1.7,"Hello world.",new MediaWordTiming("Hello",.5,1.5)));
        assertThat(AudioBoundaryQuality.inspect(incomplete,signal(),media(),List.of()).passed()).isFalse();
        var complete=List.of(sentence(0,1.7,"Hello.",new MediaWordTiming("Hello.",.5,1.5)));
        assertThat(AudioBoundaryQuality.inspect(complete,signal(),media(),List.of("ALIGNMENT_MODEL_UNAVAILABLE")).passed()).isFalse();
        assertThat(AudioBoundaryQuality.inspect(complete,signal(),media(),null).passed()).isFalse();
    }
    @Test void continuousSpeechAndNoAudioRequireReview() throws Exception {
        var sentences=List.of(sentence(0,1.2,"Hello.",new MediaWordTiming("Hello.",.5,1.0)));
        assertThat(AudioBoundaryQuality.inspect(sentences,signal(),media(),List.of()).issues())
                .extracting(AudioBoundaryQuality.Issue::code).contains("ACTIVE_AUDIO_AT_END");
        assertThat(AudioBoundaryQuality.inspect(sentences,new float[48000],media(),List.of()).passed()).isFalse();
        assertThat(AudioBoundaryQuality.inspect(sentences,new float[0],media(),List.of()).passed()).isFalse();
    }
    @Test void editsAndMediaReplacementInvalidatePassingReport() throws Exception {
        Path path=media();var source=List.of(sentence(0,1.7,"Hello.",new MediaWordTiming("Hello.",.5,1.5)));
        String report=AudioBoundaryQuality.toJson(AudioBoundaryQuality.inspect(source,signal(),path,List.of()));
        var changed=List.of(sentence(0,1.8,"Hello.",new MediaWordTiming("Hello.",.5,1.5)));
        assertThatThrownBy(()->AudioBoundaryQuality.requirePublishable(report,changed,path)).isInstanceOf(IllegalStateException.class);
        Files.write(path,new byte[]{9,9});
        assertThatThrownBy(()->AudioBoundaryQuality.requirePublishable(report,source,path)).isInstanceOf(IllegalStateException.class);
        assertThatThrownBy(()->AudioBoundaryQuality.requirePublishable(null,source,path)).isInstanceOf(IllegalStateException.class);
    }
    @Test void recheckDoesNotCertifyProposalInsteadOfStoredCues() throws Exception {
        var stored=List.of(sentence(0,1.7,"$10.",new MediaWordTiming("$10.",.5,.8)));
        var prediction=List.of(sentence(0,1.5,"$10.",new MediaWordTiming("$10.",.5,1.5)));
        var report=AudioBoundaryQuality.inspectStored(stored,new Wav2Vec2Aligner.AlignmentResult(prediction,List.of()),signal(),media());
        assertThat(report.passed()).isFalse();
        assertThat(report.issues()).anyMatch(i->i.detail().contains("STORED_WORD_TIMING_INCOMPLETE"));
    }
    @Test void punctuationOnlyCannotBeCertifiedAsSpokenContent() throws Exception {
        var source=List.of(sentence(0,1.7,"...",new MediaWordTiming("...",.5,1.5)));
        assertThat(AudioBoundaryQuality.inspect(source,signal(),media(),List.of()).issues())
                .extracting(AudioBoundaryQuality.Issue::code).contains("NO_SPOKEN_CONTENT");
    }
    @Test void repeatedDisplayedWordsMustMatchTheirOwnStoredOccurrence() throws Exception {
        var source=List.of(sentence(0,1.7,"go go",new MediaWordTiming("go",.5,.55),new MediaWordTiming("go",1.2,1.5)));
        var predicted=List.of(sentence(0,1.7,"go go",new MediaWordTiming("go",.5,1d),new MediaWordTiming("go",1.2,1.5)));
        var report=AudioBoundaryQuality.inspectStored(source,new Wav2Vec2Aligner.AlignmentResult(predicted,List.of()),signal(),media());
        assertThat(report.issues()).anyMatch(i->i.detail().contains("STORED_WORD_TIMING_INCOMPLETE"));
    }
    @Test void multiTokenExpressionUsesWholeStoredSpanWithoutInventingSubwordTimes() throws Exception {
        var source=List.of(sentence(0,1.7,"US $ 10",new MediaWordTiming("US",.5,.6),new MediaWordTiming("$",.6,.7),new MediaWordTiming("10",.7,1.5)));
        var predicted=List.of(sentence(0,1.7,"US $ 10",new MediaWordTiming("US $ 10",.5,1.5)));
        assertThat(AudioBoundaryQuality.inspectStored(source,new Wav2Vec2Aligner.AlignmentResult(predicted,List.of()),signal(),media()).passed()).isTrue();
    }
    @Test void malformedLegacyReportCannotPassOrCrashPublicationSummary() throws Exception {
        var report=AudioBoundaryQuality.fromJson("{\"status\":\"NEEDS_REVIEW\"}");
        assertThat(report.passed()).isFalse();
        assertThatCode(report::summary).doesNotThrowAnyException();
        assertThatThrownBy(()->AudioBoundaryQuality.requirePublishable("{\"status\":\"NEEDS_REVIEW\"}",List.of(),media()))
                .isInstanceOf(IllegalStateException.class);
    }
}
