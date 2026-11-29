package com.example.tnenglish.shadowingservice.service.scoring;

import com.example.tnenglish.shadowingservice.dto.ShadowingWordDetails;
import com.example.tnenglish.shadowingservice.entity.ShadowingAttempt;
import com.example.tnenglish.shadowingservice.rabbitmq.ShadowingScoringMessage;
import com.example.tnenglish.shadowingservice.service.AudioTranscoder;
import com.example.tnenglish.shadowingservice.service.AzurePronunciationAssessor;
import org.springframework.stereotype.Component;

import java.nio.file.Files;
import java.nio.file.Path;

/** Strategy chấm phát âm chuyên sâu theo từng âm vị IPA bằng Azure Speech (gói Premium). */
@Component
public class AzurePronunciationScorer implements PronunciationScorer {

    private final AudioTranscoder transcoder;
    private final AzurePronunciationAssessor azureAssessor;

    public AzurePronunciationScorer(AudioTranscoder transcoder, AzurePronunciationAssessor azureAssessor) {
        this.transcoder = transcoder;
        this.azureAssessor = azureAssessor;
    }

    @Override
    public String engineKey() {
        return ShadowingAttempt.SCORER_AZURE;
    }

    @Override
    public boolean isAvailable() {
        return azureAssessor.isConfigured();
    }

    @Override
    public boolean requiresPremium() {
        return true;
    }

    @Override
    public ShadowingWordDetails score(
            ShadowingAttempt attempt,
            ShadowingScoringMessage message,
            Path originalAudio,
            Path playableAudio) throws Exception {
        Path wav = AudioTranscoder.tempWav(originalAudio);
        try {
            transcoder.toWav16kMono(originalAudio, wav);
            AzurePronunciationAssessor.Assessment assessment =
                    azureAssessor.assess(wav, message.transcript());

            attempt.setScorer(ShadowingAttempt.SCORER_AZURE);
            attempt.setAccuracyScore(assessment.accuracyScore());
            attempt.setFluencyScore(assessment.fluencyNullable());
            attempt.setCompletenessScore(assessment.completenessNullable());
            attempt.setProsodyScore(assessment.prosodyNullable());
            attempt.setTranscribedText(abbreviate(assessment.recognizedText()));
            return new ShadowingWordDetails(
                    ShadowingAttempt.SCORER_AZURE,
                    assessment.words(),
                    null,
                    null,
                    assessment.pronScore(),
                    "IPA");
        } finally {
            Files.deleteIfExists(wav);
        }
    }

    private static String abbreviate(String s) {
        if (s == null) return null;
        return s.length() > 450 ? s.substring(0, 450) : s;
    }
}
