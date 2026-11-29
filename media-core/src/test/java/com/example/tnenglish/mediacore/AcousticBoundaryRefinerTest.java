package com.example.tnenglish.mediacore;

import org.junit.jupiter.api.Test;
import java.util.List;
import static org.assertj.core.api.Assertions.*;

class AcousticBoundaryRefinerTest {
    private static void speech(float[] pcm,double from,double to) {
        for(int i=(int)(from*16000);i<(int)(to*16000);i++) pcm[i]=(float)(.25*Math.sin(i*.13));
    }
    @Test void amountTailIsRetainedWithoutIncludingNextOnset() {
        float[] pcm=new float[64000]; speech(pcm,.4,2.0);speech(pcm,2.35,3.3);
        var left=new MediaSentence(0,0,1.75,"$10.",List.of(new MediaWordTiming("$10.",.5,1.8)));
        var right=new MediaSentence(1,2.3,3.5,"Next.",List.of(new MediaWordTiming("Next.",2.35,3.3)));
        var out=AcousticBoundaryRefiner.refine(List.of(left,right),pcm);
        assertThat(out.getFirst().endTime()).isBetween(2.02,2.30);
        assertThat(out.get(1).startTime()).isBetween(out.getFirst().endTime(),2.35);
        assertThat(out.getFirst().transcript()).isEqualTo(left.transcript());
        assertThat(out.getFirst().wordTimings()).isEqualTo(left.wordTimings());
    }
    @Test void noSafePauseDoesNotBecomeUnlimitedPadding() {
        float[] pcm=new float[64000];speech(pcm,.4,3.3);
        var left=new MediaSentence(0,0,1.75,"Left.",List.of(new MediaWordTiming("Left.",.5,1.8)));
        var right=new MediaSentence(1,2.0,3.5,"Right.",List.of(new MediaWordTiming("Right.",2.1,3.3)));
        assertThat(AcousticBoundaryRefiner.refine(List.of(left,right),pcm).getFirst()).isEqualTo(left);
    }
    @Test void singleFinalSentenceRetainsTailWithinLocalBudget() {
        float[] pcm=new float[48000];speech(pcm,.4,1.7);
        var source=new MediaSentence(0,0,1.5,"Final.",List.of(new MediaWordTiming("Final.",.5,1.6)));
        assertThat(AcousticBoundaryRefiner.refine(List.of(source),pcm).getFirst().endTime()).isBetween(1.73,2.0);
    }
}
