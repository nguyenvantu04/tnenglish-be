package com.example.tnenglish.aicore.probe;

import com.example.tnenglish.aicore.core.AiWavUtils;
import com.example.tnenglish.aicore.pronunciation.AzurePronunciationAdapter;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;

/** Bộ kiểm thử kết nối 2 bước tới Azure Speech Pronunciation Assessment (STS token + PA thật). */
public class AzureSpeechProber {

    private static final ObjectMapper MAPPER = new ObjectMapper();
    private static final byte[] PROBE_WAV_BYTES = AiWavUtils.buildSilentWav(16000, 500);

    private final HttpClient httpClient;

    public AzureSpeechProber() {
        this(HttpClient.newBuilder()
                .version(HttpClient.Version.HTTP_1_1)
                .connectTimeout(Duration.ofSeconds(10))
                .build());
    }

    public AzureSpeechProber(HttpClient httpClient) {
        this.httpClient = httpClient;
    }

    public AzureProbeResult testAzureSpeech(String region, String apiKey) {
        long t0 = System.currentTimeMillis();
        if (apiKey == null || apiKey.isBlank()) {
            return new AzureProbeResult(false, 0, 0, region, "Vui lòng nhập API Key Azure Speech.", "MISSING_KEY");
        }
        String key = apiKey.strip();
        try {
            HttpRequest tokenReq = HttpRequest.newBuilder()
                    .uri(URI.create("https://" + region + ".api.cognitive.microsoft.com/sts/v1.0/issueToken"))
                    .timeout(Duration.ofSeconds(12))
                    .header("Ocp-Apim-Subscription-Key", key)
                    .POST(HttpRequest.BodyPublishers.ofByteArray(new byte[0]))
                    .build();
            HttpResponse<String> tokenRes = httpClient.send(tokenReq, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
            if (tokenRes.statusCode() < 200 || tokenRes.statusCode() >= 300) {
                long latency = System.currentTimeMillis() - t0;
                String msg = tokenRes.statusCode() == 401 || tokenRes.statusCode() == 403
                        ? "API Key không hợp lệ hoặc không khớp với vùng " + region + "."
                        : "Không thể xác thực Azure Speech tại vùng " + region + " (HTTP " + tokenRes.statusCode() + ").";
                return new AzureProbeResult(false, tokenRes.statusCode(), latency, region, msg, "HTTP_" + tokenRes.statusCode());
            }

            String assessmentHeader = AzurePronunciationAdapter.buildPronunciationHeader("hello");
            HttpRequest paReq = HttpRequest.newBuilder()
                    .uri(URI.create("https://" + region
                            + ".stt.speech.microsoft.com/speech/recognition/conversation/cognitiveservices/v1?language=en-US&format=detailed"))
                    .timeout(Duration.ofSeconds(20))
                    .header("Ocp-Apim-Subscription-Key", key)
                    .header("Accept", "application/json")
                    .header("Content-Type", "audio/wav; codecs=audio/pcm; samplerate=16000")
                    .header("Pronunciation-Assessment", assessmentHeader)
                    .POST(HttpRequest.BodyPublishers.ofByteArray(PROBE_WAV_BYTES))
                    .build();
            HttpResponse<String> paRes = httpClient.send(paReq, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
            long latency = System.currentTimeMillis() - t0;
            if (paRes.statusCode() < 200 || paRes.statusCode() >= 300) {
                return new AzureProbeResult(false, paRes.statusCode(), latency, region,
                        "Vùng " + region + " từ chối yêu cầu chấm phát âm (HTTP " + paRes.statusCode() + ").",
                        "PA_HTTP_" + paRes.statusCode());
            }

            JsonNode root = MAPPER.readTree(paRes.body());
            if (!root.has("RecognitionStatus")) {
                return new AzureProbeResult(false, paRes.statusCode(), latency, region,
                        "Phản hồi từ Azure Speech không đúng định dạng chấm phát âm.", "INVALID_RESPONSE");
            }
            return new AzureProbeResult(true, paRes.statusCode(), latency, region,
                    "Kết nối thành công và sẵn sàng chấm phát âm chuyên sâu tại vùng " + region + ".", "");
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return new AzureProbeResult(false, 0, System.currentTimeMillis() - t0, region,
                    "Yêu cầu kiểm tra bị ngắt.", "INTERRUPTED");
        } catch (Exception e) {
            String msg = e.getMessage() == null || e.getMessage().isBlank() ? e.getClass().getSimpleName() : e.getMessage();
            return new AzureProbeResult(false, 0, System.currentTimeMillis() - t0, region,
                    "Không kết nối được tới máy chủ Azure vùng " + region + ": " + msg, "CONNECTION_ERROR");
        }
    }
}
