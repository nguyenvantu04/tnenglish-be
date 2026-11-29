package com.example.tnenglish.mediacore;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import java.util.List;
import static org.assertj.core.api.Assertions.*;

class ExpressionSplitProtectionTest {
    @ParameterizedTest
    @CsvSource(delimiter='|',value={"It costs US|$ 10 today.","It costs US $|10 today.","The weight is 5|kg today.","Meet at 10 :|30 PM tomorrow.","Meet at 10 : 30|PM tomorrow."})
    void cueBoundaryCannotBisectExpression(String left,String right) {
        assertThat(SpokenTextNormalizer.canSplitBetween(left,right)).isFalse();
    }
    @Test void naturalBoundaryOutsideExpressionRemainsAvailable() {
        assertThat(SpokenTextNormalizer.canSplitBetween("It costs US $ 10.","Next item.")).isTrue();
        assertThat(SpokenTextNormalizer.canSplitBetween("First sentence.","Second sentence.")).isTrue();
    }
    @Test void realCueBuilderDoesNotSplitCurrencyAtLargeSttGap() {
        try(var pipeline=new MediaAudioPipeline()) {
            var result=pipeline.cuesToSentenceDrafts(List.of(
                    new MediaAudioPipeline.SubtitleCue(0,2,"The total price is US $"),
                    new MediaAudioPipeline.SubtitleCue(4,6,"10 today.")));
            assertThat(result).extracting(MediaAudioPipeline.SentenceDraft::transcript)
                    .containsExactly("The total price is US $ 10 today.");
        }
    }
    @Test void chunkFenceCannotCutAnExpression() throws Exception {
        var head=Wav2Vec2Aligner.class.getDeclaredMethod("headWords",String.class,int.class);head.setAccessible(true);
        var tail=Wav2Vec2Aligner.class.getDeclaredMethod("tailWords",String.class,int.class);tail.setAccessible(true);
        assertThat(head.invoke(null,"It costs US $ 10 today.",3)).isEqualTo(List.of("It","costs","US","$","10"));
        assertThat(tail.invoke(null,"It costs US $ 10 today.",3)).isEqualTo(List.of("US","$","10","today."));
    }
    @Test void wordPauseSplitterDoesNotSeparateMultiTokenExpression() throws Exception {
        try(var pipeline=new MediaAudioPipeline()) {
            String[] words="Here are several ordinary words before the current total price US $ 10 for everyone today.".split(" ");
            var cues=new java.util.ArrayList<MediaWordTiming>();double time=0;
            for(String word:words) {cues.add(new MediaWordTiming(word,time,time+.15));time+=word.equals("US")||word.equals("$")?1.1:.2;}
            var sentence=new MediaSentence(0,0,time,String.join(" ",words),cues);
            var method=MediaAudioPipeline.class.getDeclaredMethod("splitLongSentencesAtWordPauses",List.class,boolean.class);
            method.setAccessible(true);
            @SuppressWarnings("unchecked") var result=(List<MediaSentence>)method.invoke(pipeline,List.of(sentence),true);
            assertThat(result).anyMatch(s->s.transcript().contains("US $ 10"));
            assertThat(result).noneMatch(s->s.transcript().endsWith("US")||s.transcript().endsWith("$"));
        }
    }
}
