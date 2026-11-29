package com.example.tnenglish.shadowingservice.service;

import com.example.tnenglish.aicore.pronunciation.AzurePronunciationAdapter;
import com.example.tnenglish.aicore.pronunciation.PronunciationAssessment;
import com.example.tnenglish.aicore.pronunciation.PronunciationConfig;
import com.example.tnenglish.aicore.pronunciation.PronunciationPort;
import com.example.tnenglish.aicore.pronunciation.PronunciationWord;
import com.example.tnenglish.shadowingservice.dto.ShadowingWordDetails;
import com.example.tnenglish.shadowingservice.operations.ShadowingRuntimeSettingsService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.lang.Nullable;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;

/**
 * Adapter chấm phát âm Azure Speech cho shadowing-service — uỷ quyền toàn bộ HTTP/retry/JSON parser
 * cho {@link AzurePronunciationAdapter} trong {@code tnenglish-ai-core}.
 */
@Component
public class AzurePronunciationAssessor {

    private final String region;
    private final String subscriptionKey;
    @Nullable
    private final ShadowingRuntimeSettingsService runtimeSettings;
    private final PronunciationPort pronunciationPort;

    public AzurePronunciationAssessor(String region, String subscriptionKey) {
        this(region, subscriptionKey, null);
    }

    @Autowired
    public AzurePronunciationAssessor(
            @Value("${app.shadowing.azure-region:southeastasia}") String region,
            @Value("${app.shadowing.azure-speech-key:}") String subscriptionKey,
            @Autowired(required = false) @Nullable ShadowingRuntimeSettingsService runtimeSettings) {
        this.region = region;
        this.subscriptionKey = subscriptionKey;
        this.runtimeSettings = runtimeSettings;
        this.pronunciationPort = new AzurePronunciationAdapter();
    }

    private String effectiveRegion() {
        return runtimeSettings != null ? runtimeSettings.azureRegion() : region;
    }

    private String effectiveKey() {
        return runtimeSettings != null ? runtimeSettings.azureSpeechKey() : subscriptionKey;
    }

    public boolean isConfigured() {
        String key = effectiveKey();
        return key != null && !key.isBlank();
    }

    public Assessment assess(Path wavFile, String referenceText) throws IOException, InterruptedException {
        byte[] audio = Files.readAllBytes(wavFile);
        PronunciationAssessment result = pronunciationPort.assess(
                PronunciationConfig.enUs(effectiveRegion(), effectiveKey()),
                audio,
                referenceText);
        return toAssessment(result);
    }

    static Assessment parseAssessment(String json) throws IOException {
        return toAssessment(AzurePronunciationAdapter.parseAssessment(json));
    }

    private static Assessment toAssessment(PronunciationAssessment result) {
        List<ShadowingWordDetails.WordDetail> words = result.words().stream()
                .map(AzurePronunciationAssessor::toWordDetail)
                .toList();
        return new Assessment(
                result.accuracyScore(),
                result.fluencyScore() != null ? result.fluencyScore() : 0.0,
                result.completenessScore() != null ? result.completenessScore() : 0.0,
                result.prosodyScore() != null ? result.prosodyScore() : 0.0,
                words,
                result.fluencyScore(),
                result.completenessScore(),
                result.prosodyScore(),
                result.pronScore(),
                result.recognizedText());
    }

    private static ShadowingWordDetails.WordDetail toWordDetail(PronunciationWord w) {
        List<ShadowingWordDetails.WordPhoneme> phonemes = w.phonemes() == null ? null
                : w.phonemes().stream()
                        .map(ph -> new ShadowingWordDetails.WordPhoneme(ph.phoneme(), ph.accuracyScore(), ph.heardAs()))
                        .toList();
        return new ShadowingWordDetails.WordDetail(w.word(), w.status(), w.accuracyScore(), phonemes);
    }

    public record Assessment(
            double accuracyScore,
            double fluencyScore,
            double completenessScore,
            double prosodyScore,
            List<ShadowingWordDetails.WordDetail> words,
            @Nullable Double fluencyNullable,
            @Nullable Double completenessNullable,
            @Nullable Double prosodyNullable,
            @Nullable Double pronScore,
            @Nullable String recognizedText) {

        public Assessment(
                double accuracyScore,
                double fluencyScore,
                double completenessScore,
                double prosodyScore,
                List<ShadowingWordDetails.WordDetail> words) {
            this(accuracyScore, fluencyScore, completenessScore, prosodyScore, words,
                    fluencyScore, completenessScore, prosodyScore, null, null);
        }
    }
}
