package com.example.tnenglish.shadowingservice.operations;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;
import org.springframework.stereotype.Service;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Base64;

/**
 * Kiểm tra kết nối thực tế tới Azure Speech Pronunciation Assessment:
 * 1) Xác thực vùng + khóa qua endpoint cấp token của Azure Speech;
 * 2) Gửi mẫu âm thanh 0.5 giây thật kèm tiêu đề Pronunciation-Assessment để xác nhận vùng hỗ trợ chấm phát âm.
 */
@Service
public class ShadowingAzureProbeService {

    private static final ObjectMapper MAPPER = new ObjectMapper();
    private static final byte[] PROBE_WAV_BYTES = buildSilentWav(16000, 500);

    private final HttpClient httpClient = HttpClient.newBuilder()
            .version(HttpClient.Version.HTTP_1_1)
            .connectTimeout(Duration.ofSeconds(10))
            .build();

    public record AzureProbeResult(
            boolean ok,
            int statusCode,
            long latencyMs,
            String region,
            String message,
            String errorCode
    ) {}

    public AzureProbeResult testAzureSpeech(String rawRegionOrUrl, String apiKey) {
        long t0 = System.currentTimeMillis();
        String region;
        try {
            region = ShadowingRuntimeSettingsService.parseAzureRegion(rawRegionOrUrl);
        } catch (Exception ex) {
            return new AzureProbeResult(false, 0, 0, "", ex.getMessage(), "INVALID_REGION");
        }
        if (apiKey == null || apiKey.isBlank()) {
            return new AzureProbeResult(false, 0, 0, region, "Vui lòng nhập API Key Azure Speech.", "MISSING_KEY");
        }
        String key = apiKey.strip();

        // Bước 1: Kiểm tra khóa & vùng qua STS issueToken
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

            // Bước 2: Kiểm tra năng lực Pronunciation Assessment thật với mẫu WAV 0.5 giây
            ObjectNode params = MAPPER.createObjectNode();
            params.put("ReferenceText", "hello");
            params.put("GradingSystem", "HundredMark");
            params.put("Granularity", "Phoneme");
            params.put("Dimension", "Comprehensive");
            params.put("EnableMiscue", true);
            String assessmentHeader = Base64.getEncoder()
                    .encodeToString(params.toString().getBytes(StandardCharsets.UTF_8));

            HttpRequest paReq = HttpRequest.newBuilder()
                    .uri(URI.create("https://" + region
                            + ".stt.speech.microsoft.com/speech/recognition/conversation/cognitiveservices/v1?language=en-US"))
                    .timeout(Duration.ofSeconds(20))
                    .header("Ocp-Apim-Subscription-Key", key)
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

    private static byte[] buildSilentWav(int sampleRate, int durationMs) {
        int numSamples = (sampleRate * durationMs) / 1000;
        int dataSize = numSamples * 2;
        ByteBuffer buf = ByteBuffer.allocate(44 + dataSize).order(ByteOrder.LITTLE_ENDIAN);
        buf.put("RIFF".getBytes(StandardCharsets.US_ASCII));
        buf.putInt(36 + dataSize);
        buf.put("WAVE".getBytes(StandardCharsets.US_ASCII));
        buf.put("fmt ".getBytes(StandardCharsets.US_ASCII));
        buf.putInt(16);
        buf.putShort((short) 1);
        buf.putShort((short) 1);
        buf.putInt(sampleRate);
        buf.putInt(sampleRate * 2);
        buf.putShort((short) 2);
        buf.putShort((short) 16);
        buf.put("data".getBytes(StandardCharsets.US_ASCII));
        buf.putInt(dataSize);
        for (int i = 0; i < numSamples; i++) {
            buf.putShort((short) 0);
        }
        return buf.array();
    }
}
