package com.example.tnenglish.mediacore;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

import static org.assertj.core.api.Assertions.assertThat;

class SpokenTextNormalizerTest {
    @ParameterizedTest
    @CsvSource(delimiter='|', value={
            "$10.|TEN DOLLARS", "US $ 10|TEN DOLLARS", "10 USD|TEN DOLLARS",
            "£1|ONE POUND", "€2|TWO EUROS", "¥500|FIVE HUNDRED YEN",
            "3.14|THREE POINT ONE FOUR", "25%|TWENTY FIVE PERCENT", "5 kg|FIVE KILOGRAMS",
            "1 lb|ONE POUND", "21st|TWENTY FIRST", "1/2|ONE HALF", "3–5|THREE TO FIVE",
            "10 : 30 PM|TEN THIRTY P M", "Dr.|DOCTOR", "U.S.|U S", "don't|DON'T", "café|CAFE"
    })
    void includesTheWholeSpokenExpression(String display,String expected) {
        var spans=SpokenTextNormalizer.spans(display);
        assertThat(spans).hasSize(1);
        assertThat(spans.getFirst().supported()).isTrue();
        assertThat(spans.getFirst().readings()).contains(expected);
        assertThat(spans.getFirst().display()).isEqualTo(display);
    }

    @Test void preservesMultiTokenOwnershipAndDisplayText() {
        var spans=SpokenTextNormalizer.spans("It costs US $ 10 today.");
        assertThat(spans).extracting(SpokenTextNormalizer.Span::display).containsExactly("It","costs","US $ 10","today.");
        assertThat(spans.get(2).firstWord()).isEqualTo(2);
        assertThat(spans.get(2).endWord()).isEqualTo(5);
        assertThat(spans.get(2).readings()).containsExactly("TEN DOLLARS");
    }

    @Test void retainsPronunciationAmbiguityRatherThanChoosingFromSpelling() {
        assertThat(SpokenTextNormalizer.spans("2014").getFirst().readings())
                .contains("TWO THOUSAND FOURTEEN","TWENTY FOURTEEN","TWO ZERO ONE FOUR");
        assertThat(SpokenTextNormalizer.spans("3/4").getFirst().readings())
                .contains("THREE QUARTERS","MARCH FOURTH","THE THIRD OF APRIL");
        assertThat(SpokenTextNormalizer.spans("£13.60").getFirst().readings())
                .contains("THIRTEEN POUNDS AND SIXTY PENCE","THIRTEEN SIXTY");
    }

    @ParameterizedTest
    @org.junit.jupiter.params.provider.ValueSource(strings={"A320", "東京", "$", "%", "€?", "12:99", "£1.234", "99999999999999999999", "1,23", "1e5"})
    void unsupportedExpressionsCannotDisappearSilently(String display) {
        assertThat(SpokenTextNormalizer.spans(display)).anyMatch(s->!s.supported());
    }

    @Test void punctuationOnlyDoesNotInventSpeech() {
        assertThat(SpokenTextNormalizer.spans(", . !")).allMatch(SpokenTextNormalizer.Span::supported);
        assertThat(SpokenTextNormalizer.spans(", . !")).allMatch(s->s.readings().isEmpty());
    }
}
