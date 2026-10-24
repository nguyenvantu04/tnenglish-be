package com.example.tnenglish.shadowingservice.service;

import com.example.tnenglish.shadowingservice.dto.ShadowingWordDetails;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.io.IOException;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/** Parse JSON phản hồi mẫu của Azure Pronunciation Assessment (REST short-audio). */
class AzurePronunciationAssessorTest {

    private final AzurePronunciationAssessor assessor =
            new AzurePronunciationAssessor("southeastasia", "");

    @Test
    @DisplayName("JSON chuẩn: đủ 4 điểm tổng hợp + từng từ + phoneme")
    void parsesSuccessfulAssessment() throws IOException {
        String json = """
                {
                  "RecognitionStatus": "Success",
                  "NBest": [{
                    "PronunciationAssessment": {
                      "AccuracyScore": 87.5,
                      "FluencyScore": 91.0,
                      "CompletenessScore": 100.0,
                      "ProsodyScore": 85.0
                    },
                    "Words": [
                      {
                        "Word": "the",
                        "PronunciationAssessment": {"AccuracyScore": 95.0, "ErrorType": "None"},
                        "Phonemes": [
                          {"Phoneme": "DH", "PronunciationAssessment": {"AccuracyScore": 98.0}},
                          {"Phoneme": "AH", "PronunciationAssessment": {"AccuracyScore": 93.0}}
                        ]
                      },
                      {
                        "Word": "kat",
                        "PronunciationAssessment": {"AccuracyScore": 42.0, "ErrorType": "Mispronunciation"},
                        "Phonemes": [
                          {"Phoneme": "K", "PronunciationAssessment": {"AccuracyScore": 91.0}},
                          {"Phoneme": "AE", "PronunciationAssessment": {"AccuracyScore": 30.0}}
                        ]
                      },
                      {
                        "Word": "sat",
                        "PronunciationAssessment": {"AccuracyScore": 0.0, "ErrorType": "Omission"}
                      }
                    ]
                  }]
                }
                """;

        AzurePronunciationAssessor.Assessment assessment = AzurePronunciationAssessor.parseAssessment(json);

        assertThat(assessment.accuracyScore()).isEqualTo(87.5);
        assertThat(assessment.fluencyScore()).isEqualTo(91.0);
        assertThat(assessment.completenessScore()).isEqualTo(100.0);
        assertThat(assessment.prosodyScore()).isEqualTo(85.0);

        List<ShadowingWordDetails.WordDetail> words = assessment.words();
        assertThat(words).hasSize(3);

        // Từ đúng: không kèm phoneme (đã đủ chuẩn).
        assertThat(words.get(0).status()).isEqualTo("correct");
        assertThat(words.get(0).phonemes()).isNull();

        // Từ phát âm sai: SUBSTITUTED + kèm phoneme yếu nhất.
        assertThat(words.get(1).status()).isEqualTo("substituted");
        assertThat(words.get(1).accuracyScore()).isEqualTo(42.0);
        assertThat(words.get(1).phonemes()).hasSize(2);
        assertThat(words.get(1).phonemes().get(1).phoneme()).isEqualTo("AE");

        // Từ bị bỏ sót.
        assertThat(words.get(2).status()).isEqualTo("missing");
    }

    @Test
    @DisplayName("RecognitionStatus khác Success → throw (không chấm được)")
    void rejectsNonSuccessStatus() {
        String json = """
                {"RecognitionStatus": "NoMatch", "NBest": [{"PronunciationAssessment": {"AccuracyScore": 0}}]}
                """;

        assertThatThrownBy(() -> AzurePronunciationAssessor.parseAssessment(json))
                .isInstanceOf(IOException.class)
                .hasMessageContaining("NoMatch");
    }

    @Test
    @DisplayName("isConfigured=false khi key rỗng (fallback whisper)")
    void blankKeyMeansNotConfigured() {
        assertThat(new AzurePronunciationAssessor("x", "").isConfigured()).isFalse();
        assertThat(new AzurePronunciationAssessor("x", "some-key").isConfigured()).isTrue();
    }
}
