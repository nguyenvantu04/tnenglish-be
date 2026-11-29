package com.example.tnenglish.aicore.pronunciation;

import com.example.tnenglish.aicore.core.AiErrorFormatter;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.ArrayList;
import java.util.Base64;
import java.util.List;

/**
 * Adapter gọi Azure Speech Pronunciation Assessment REST API (bật Prosody + IPA + NBestPhonemes)
 * kèm retry lỗi tạm thời (408/429/5xx) và parser hỗ trợ cả schema REST phẳng lẫn SDK lồng.
 */
public class AzurePronunciationAdapter implements PronunciationPort {

    private static final Logger log = LoggerFactory.getLogger(AzurePronunciationAdapter.class);
    private static final ObjectMapper MAPPER = new ObjectMapper();
    private static final int MAX_ATTEMPTS = 3;
    private static final long RETRY_BACKOFF_MILLIS = 1200L;
    private static final double WORD_CORRECT_THRESHOLD = 80.0;
    private static final double WORD_PARTIAL_THRESHOLD = 60.0;
    private static final double PHONEME_HEARD_AS_THRESHOLD = 75.0;

    private final HttpClient httpClient;

    public AzurePronunciationAdapter() {
        this(HttpClient.newBuilder()
                .version(HttpClient.Version.HTTP_1_1)
                .connectTimeout(Duration.ofSeconds(15))
                .build());
    }

    public AzurePronunciationAdapter(HttpClient httpClient) {
        this.httpClient = httpClient;
    }

    @Override
    public PronunciationAssessment assess(PronunciationConfig config, byte[] wav16kMonoBytes, String referenceText)
            throws IOException, InterruptedException {
        String assessmentHeader = buildPronunciationHeader(referenceText);
        String language = (config.language() == null || config.language().isBlank()) ? "en-US" : config.language();
        URI endpoint = URI.create("https://" + config.region()
                + ".stt.speech.microsoft.com/speech/recognition/conversation/"
                + "cognitiveservices/v1?language=" + language + "&format=detailed");

        IOException lastFailure = null;
        for (int attempt = 1; attempt <= MAX_ATTEMPTS; attempt++) {
            try {
                HttpRequest request = HttpRequest.newBuilder()
                        .uri(endpoint)
                        .timeout(Duration.ofSeconds(60))
                        .header("Ocp-Apim-Subscription-Key", config.subscriptionKey())
                        .header("Accept", "application/json")
                        .header("Content-Type", "audio/wav; codecs=audio/pcm; samplerate=16000")
                        .header("Pronunciation-Assessment", assessmentHeader)
                        .POST(HttpRequest.BodyPublishers.ofByteArray(wav16kMonoBytes))
                        .build();

                HttpResponse<String> response =
                        httpClient.send(request, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
                int status = response.statusCode();
                if (status < 200 || status >= 300) {
                    IOException httpEx = new IOException("Azure assessment HTTP " + status
                            + ": " + AiErrorFormatter.abbreviate(response.body(), 300));
                    boolean retryableStatus = status == 408 || status == 429 || status >= 500;
                    if (!retryableStatus || attempt == MAX_ATTEMPTS) {
                        throw httpEx;
                    }
                    lastFailure = httpEx;
                    log.warn("Azure assessment lỗi tạm thời HTTP {} (thử {}/{})", status, attempt, MAX_ATTEMPTS);
                    Thread.sleep(RETRY_BACKOFF_MILLIS * attempt);
                    continue;
                }
                return parseAssessment(response.body());
            } catch (IOException e) {
                lastFailure = e;
                String msg = e.getMessage() == null ? "" : e.getMessage();
                boolean nonRetryable = msg.contains("Azure assessment HTTP 400")
                        || msg.contains("Azure assessment HTTP 401")
                        || msg.contains("Azure assessment HTTP 403")
                        || msg.contains("Azure assessment HTTP 404")
                        || msg.contains("Azure trả RecognitionStatus=");
                if (attempt == MAX_ATTEMPTS || nonRetryable) {
                    throw e;
                }
                log.warn("Azure assessment lỗi kết nối (thử {}/{}): {}", attempt, MAX_ATTEMPTS, msg);
                Thread.sleep(RETRY_BACKOFF_MILLIS * attempt);
            }
        }
        throw lastFailure != null ? lastFailure : new IOException("Azure assessment thất bại");
    }

    public static String buildPronunciationHeader(String referenceText) {
        ObjectNode params = MAPPER.createObjectNode();
        params.put("ReferenceText", referenceText);
        params.put("GradingSystem", "HundredMark");
        params.put("Granularity", "Phoneme");
        params.put("Dimension", "Comprehensive");
        params.put("EnableMiscue", true);
        params.put("EnableProsodyAssessment", true);
        params.put("PhonemeAlphabet", "IPA");
        params.put("NBestPhonemeCount", 5);
        return Base64.getEncoder().encodeToString(params.toString().getBytes(StandardCharsets.UTF_8));
    }

    public static PronunciationAssessment parseAssessment(String json) throws IOException {
        JsonNode root = MAPPER.readTree(json);
        String status = root.path("RecognitionStatus").asText("");
        JsonNode nbest0 = root.path("NBest").path(0);
        if (!"Success".equalsIgnoreCase(status) || nbest0.isMissingNode() || !nbest0.isObject()) {
            throw new IOException("Azure trả RecognitionStatus=" + status + " — không chấm được");
        }

        JsonNode pa = nbest0.path("PronunciationAssessment").isObject()
                ? nbest0.path("PronunciationAssessment")
                : nbest0;
        boolean hasScores = pa.has("AccuracyScore") || pa.has("PronScore");
        if (!hasScores) {
            throw new IOException("Azure trả RecognitionStatus=" + status
                    + " nhưng thiếu trường điểm phát âm — không chấm được");
        }

        double accuracy = pa.path("AccuracyScore").asDouble();
        Double fluency = nullableScore(pa, "FluencyScore");
        Double completeness = nullableScore(pa, "CompletenessScore");
        Double prosody = nullableScore(pa, "ProsodyScore");
        Double pronScore = nullableScore(pa, "PronScore");

        String recognizedText = nbest0.path("Display").asText("");
        if (recognizedText.isBlank()) {
            recognizedText = root.path("DisplayText").asText("");
        }
        if (recognizedText.isBlank()) {
            recognizedText = nbest0.path("Lexical").asText("");
        }
        recognizedText = recognizedText.isBlank() ? null : recognizedText.strip();

        boolean nestedLegacySchema = nbest0.path("PronunciationAssessment").isObject();
        List<PronunciationWord> words = new ArrayList<>();
        for (JsonNode wordNode : nbest0.path("Words")) {
            String word = wordNode.path("Word").asText("");
            JsonNode wordPa = wordNode.path("PronunciationAssessment").isObject()
                    ? wordNode.path("PronunciationAssessment")
                    : wordNode;
            double wordScore = wordPa.path("AccuracyScore").asDouble(Double.NaN);
            String errorType = wordPa.path("ErrorType").asText("None");

            String detailStatus = switch (errorType) {
                case "Omission" -> PronunciationWord.STATUS_MISSING;
                case "Insertion" -> PronunciationWord.STATUS_EXTRA;
                case "Mispronunciation" -> PronunciationWord.STATUS_SUBSTITUTED;
                default -> {
                    if (Double.isNaN(wordScore) || wordScore >= WORD_CORRECT_THRESHOLD) {
                        yield PronunciationWord.STATUS_CORRECT;
                    }
                    yield wordScore >= WORD_PARTIAL_THRESHOLD
                            ? PronunciationWord.STATUS_PARTIAL
                            : PronunciationWord.STATUS_SUBSTITUTED;
                }
            };

            List<PronunciationPhoneme> phonemes = null;
            JsonNode phonemesNode = wordNode.path("Phonemes");
            if (phonemesNode.isArray() && !phonemesNode.isEmpty()) {
                List<PronunciationPhoneme> parsed = new ArrayList<>();
                for (JsonNode ph : phonemesNode) {
                    String symbol = ph.path("Phoneme").asText("");
                    if (symbol.isBlank()) {
                        continue;
                    }
                    JsonNode phPa = ph.path("PronunciationAssessment").isObject()
                            ? ph.path("PronunciationAssessment")
                            : ph;
                    double phScore = phPa.path("AccuracyScore").asDouble(Double.NaN);
                    String heardAs = extractHeardAs(ph, symbol, phScore);
                    parsed.add(new PronunciationPhoneme(
                            symbol,
                            Double.isNaN(phScore) ? null : phScore,
                            heardAs));
                }
                if (!parsed.isEmpty() && (!nestedLegacySchema || !PronunciationWord.STATUS_CORRECT.equals(detailStatus))) {
                    phonemes = parsed;
                }
            }
            words.add(new PronunciationWord(
                    word, detailStatus, Double.isNaN(wordScore) ? null : wordScore, phonemes));
        }

        return new PronunciationAssessment(accuracy, fluency, completeness, prosody, pronScore, recognizedText, words);
    }

    private static Double nullableScore(JsonNode node, String field) {
        JsonNode val = node.get(field);
        if (val == null || val.isNull() || !val.isNumber()) {
            return null;
        }
        return val.asDouble();
    }

    private static String extractHeardAs(JsonNode phNode, String targetPhoneme, double phonemeScore) {
        if (!Double.isNaN(phonemeScore) && phonemeScore >= PHONEME_HEARD_AS_THRESHOLD) {
            return null;
        }
        JsonNode nbest = phNode.path("NBestPhonemes");
        if (!nbest.isArray() || nbest.isEmpty()) {
            return null;
        }
        JsonNode top = nbest.get(0);
        String topSymbol = top.path("Phoneme").asText("").strip();
        if (topSymbol.isEmpty() || topSymbol.equalsIgnoreCase(targetPhoneme.strip())) {
            return null;
        }
        return topSymbol;
    }
}
