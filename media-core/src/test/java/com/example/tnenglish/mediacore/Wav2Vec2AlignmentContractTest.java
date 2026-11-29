package com.example.tnenglish.mediacore;

import org.junit.jupiter.api.Test;
import java.lang.reflect.Method;
import java.nio.file.Path;
import java.util.*;
import static org.assertj.core.api.Assertions.*;

class Wav2Vec2AlignmentContractTest {
    @Test void unavailableOrDisabledAlignmentIsVisibleNotSuccess() {
        var sentences=List.of(new MediaSentence(0,0,1,"hello",List.of()));
        try(var disabled=new Wav2Vec2Aligner(Path.of("does-not-exist.onnx"),false,false)) {
            assertThat(disabled.alignDetailed(sentences,new float[32000],true).problems()).contains("ALIGNMENT_UNAVAILABLE");
        }
        try(var missing=new Wav2Vec2Aligner(Path.of("does-not-exist.onnx"),true,false)) {
            assertThat(missing.alignDetailed(sentences,new float[32000],true).problems()).contains("ALIGNMENT_MODEL_UNAVAILABLE");
        }
    }
    @Test void amountTokensContainCurrencyNotJustNumber() {
        assertThat(Wav2Vec2Aligner.wordToTokenIds("$10.")).containsExactly(6,5,9,4,14,8,15,15,7,13,12);
    }
    @Test void repeatedCtcCharactersNeedAnInterveningBlank() {
        float[][] frames=frames(3);
        frames[0][15]=0;frames[1][0]=0;frames[2][15]=0;
        assertThat(Wav2Vec2Aligner.ctcForcedAlign(frames,new int[]{15,15})).isNotNull();
        assertThat(Wav2Vec2Aligner.ctcForcedAlign(frames(2),new int[]{15,15})).isNull();
    }
    @Test void audioCandidateMarginAndTiesStayExplicit() throws Exception {
        List<String> problems=new ArrayList<>();
        float[][] audio=frames(4);for(var frame:audio){frame[0]=-1;frame[7]=0;frame[24]=-7;}
        assertThat(choose(audio,problems)).containsExactly(0);
        assertThat(problems).isEmpty();
        problems.clear();float[][] tied=frames(4);for(var frame:tied){frame[0]=-1;frame[7]=-1;frame[24]=-1;}
        choose(tied,problems);
        assertThat(problems).anyMatch(p->p.startsWith("AMBIGUOUS_SPOKEN_FORM"));
    }
    @Test void nonExhaustiveJointReadingSearchIsVisible() throws Exception {
        Class<?> type=Arrays.stream(Wav2Vec2Aligner.class.getDeclaredClasses()).filter(c->c.getSimpleName().equals("Expression")).findFirst().orElseThrow();
        var constructor=type.getDeclaredConstructors()[0];constructor.setAccessible(true);
        Object first=constructor.newInstance(0,new SpokenTextNormalizer.Span(0,1,"one",List.of("A","B"),null));
        Object second=constructor.newInstance(0,new SpokenTextNormalizer.Span(1,2,"two",List.of("A","B"),null));
        Method choose=Wav2Vec2Aligner.class.getDeclaredMethod("chooseReadings",List.class,float[][].class,List.class);choose.setAccessible(true);
        List<String> problems=new ArrayList<>();choose.invoke(null,List.of(first,second),frames(12),problems);
        assertThat(problems).contains("JOINT_READING_SEARCH_REQUIRES_REVIEW");
    }
    private static float[][] frames(int count) {float[][] frames=new float[count][32];for(var f:frames)Arrays.fill(f,-10);return frames;}
    // Exercise the actual bounded candidate-selection implementation, not a duplicate test algorithm.
    private static int[] choose(float[][] audio,List<String> problems) throws Exception {
        Class<?> type=Arrays.stream(Wav2Vec2Aligner.class.getDeclaredClasses()).filter(c->c.getSimpleName().equals("Expression")).findFirst().orElseThrow();
        var constructor=type.getDeclaredConstructors()[0];constructor.setAccessible(true);
        var span=new SpokenTextNormalizer.Span(0,1,"ambiguous",List.of("A","B"),null);
        Object expression=constructor.newInstance(0,span);
        Method choose=Wav2Vec2Aligner.class.getDeclaredMethod("chooseReadings",List.class,float[][].class,List.class);choose.setAccessible(true);
        return (int[])choose.invoke(null,List.of(expression),audio,problems);
    }
}
