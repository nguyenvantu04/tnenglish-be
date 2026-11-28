package com.example.tnenglish.shadowingservice.service;

import com.example.tnenglish.shadowingservice.dto.ShadowingWordDetails;
import com.example.tnenglish.shadowingservice.operations.ShadowingRuntimeSettingsService;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.lang.Nullable;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.time.Duration;
import java.util.ArrayList;
import java.util.Base64;
import java.util.List;

/**
 * Gọi Azure Speech Pronunciation Assessment qua REST (không dùng Speech SDK để
 * tránh kéo native binaries nặng vào máy 8GB).
 *
 * <p>Endpoint (đã kiểm chứng learn.microsoft.com rest-speech-to-text-short):
 * {@code POST https://{REGION}.stt.speech.microsoft.com/speech/recognition/conversation/
 * cognitiveservices/v1?language=en-US} với header {@code Pronunciation-Assessment}
 * = base64 JSON config, audio bắt buộc WAV/PCM 16kHz 16-bit mono.
 *
 * <p>Trả về điểm AccuracyScore/FluencyScore/CompletenessScore/ProsodyScore tổng
 * hợp + điểm từng từ và từng PHONEME — mức feedback chuẩn ELSA-style.
 */
@Component
@Slf4j
public class AzurePronunciationAssessor {

    private static final ObjectMapper MAPPER = new ObjectMapper();

    private final String region;
    private final String subscriptionKey;
    @Nullable
    private final ShadowingRuntimeSettingsService runtimeSettings;
    private final HttpClient httpClient;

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
        this.httpClient = HttpClient.newBuilder()
                .version(HttpClient.Version.HTTP_1_1)
                .connectTimeout(Duration.ofSeconds(15))
                .build();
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

    /**
     * @param wavFile       bản ghi đã chuyển wav 16kHz mono 16-bit.
     * @param referenceText transcript câu gốc làm chuẩn đối chiếu.
     */
    public Assessment assess(Path wavFile, String referenceText) throws IOException, InterruptedException {
        byte[] audio = java.nio.file.Files.readAllBytes(wavFile);

        ObjectNode params = MAPPER.createObjectNode();
        params.put("ReferenceText", referenceText);
        params.put("GradingSystem", "HundredMark");
        params.put("Granularity", "Phoneme");
        params.put("Dimension", "Comprehensive");
        params.put("EnableMiscue", true);
        String assessmentHeader = Base64.getEncoder()
                .encodeToString(params.toString().getBytes(StandardCharsets.UTF_8));

        HttpRequest request = HttpRequest.newBuilder()
                .uri(URI.create("https://" + effectiveRegion()
                        + ".stt.speech.microsoft.com/speech/recognition/conversation/"
                        + "cognitiveservices/v1?language=en-US"))
                .timeout(Duration.ofSeconds(60))
                .header("Ocp-Apim-Subscription-Key", effectiveKey())
                .header("Content-Type", "audio/wav; codecs=audio/pcm; samplerate=16000")
                .header("Pronunciation-Assessment", assessmentHeader)
                .POST(HttpRequest.BodyPublishers.ofByteArray(audio))
                .build();

        HttpResponse<String> response =
                httpClient.send(request, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
        if (response.statusCode() < 200 || response.statusCode() >= 300) {
            throw new IOException("Azure assessment HTTP " + response.statusCode()
                    + ": " + abbreviate(response.body()));
        }
        return parseAssessment(response.body());
    }

    /** Tách riêng để test feed JSON mẫu mà không cần mạng/key thật. */
    static Assessment parseAssessment(String json) throws IOException {
        JsonNode root = MAPPER.readTree(json);
        String status = root.path("RecognitionStatus").asText("");
        JsonNode nbest0 = root.path("NBest").path(0);
        JsonNode pa = nbest0.path("PronunciationAssessment");
        if (!"Success".equalsIgnoreCase(status) || pa.isMissingNode()) {
            throw new IOException("Azure trả RecognitionStatus=" + status + " — không chấm được");
        }

        double accuracy = pa.path("AccuracyScore").asDouble();
        double fluency = pa.path("FluencyScore").asDouble();
        double completeness = pa.path("CompletenessScore").asDouble();
        double prosody = pa.path("ProsodyScore").asDouble();

        List<ShadowingWordDetails.WordDetail> words = new ArrayList<>();
        for (JsonNode wordNode : nbest0.path("Words")) {
            String word = wordNode.path("Word").asText("");
            JsonNode wordPa = wordNode.path("PronunciationAssessment");
            double wordScore = wordPa.path("AccuracyScore").asDouble(Double.NaN);
            String errorType = wordPa.path("ErrorType").asText("None");

            String detailStatus = switch (errorType) {
                case "Omission" -> ShadowingWordDetails.STATUS_MISSING;
                case "Insertion" -> ShadowingWordDetails.STATUS_EXTRA;
                case "Mispronunciation" -> ShadowingWordDetails.STATUS_SUBSTITUTED;
                default -> wordScore >= 60 ? ShadowingWordDetails.STATUS_CORRECT
                        : ShadowingWordDetails.STATUS_PARTIAL;
            };

            // Phoneme chỉ cần khi từ chưa chuẩn — giảm kích thước word_details.
            List<ShadowingWordDetails.WordPhoneme> phonemes = null;
            if (!ShadowingWordDetails.STATUS_CORRECT.equals(detailStatus)) {
                phonemes = new ArrayList<>();
                for (JsonNode ph : wordNode.path("Phonemes")) {
                    phonemes.add(new ShadowingWordDetails.WordPhoneme(
                            ph.path("Phoneme").asText(""),
                            ph.path("PronunciationAssessment").path("AccuracyScore").asDouble(Double.NaN)));
                }
            }
            words.add(new ShadowingWordDetails.WordDetail(
                    word, detailStatus, Double.isNaN(wordScore) ? null : wordScore, phonemes));
        }

        return new Assessment(accuracy, fluency, completeness, prosody, words);
    }

    private static String abbreviate(String s) {
        if (s == null) {
            return "";
        }
        return s.length() > 300 ? s.substring(0, 300) : s;
    }

    /**
     * @param accuracyScore     điểm phát âm tổng hợp 0-100.
     * @param fluencyScore      trôi chảy.
     * @param completenessScore đầy đủ nội dung (phát hiện bỏ sót từ).
     * @param prosodyScore      ngữ điệu.
     * @param words             chi tiết từng từ (+ phoneme với từ chưa chuẩn).
     */
    public record Assessment(
            double accuracyScore,
            double fluencyScore,
            double completenessScore,
            double prosodyScore,
            List<ShadowingWordDetails.WordDetail> words) {
    }
}
