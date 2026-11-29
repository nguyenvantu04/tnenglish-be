package com.example.tnenglish.speakingservice.integration;

import com.example.tnenglish.aicore.stt.OpenAiCompatibleSttAdapter;
import com.example.tnenglish.aicore.stt.SttConfig;
import com.example.tnenglish.aicore.stt.SttPort;
import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import com.example.tnenglish.speakingservice.SpeakingProperties;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.stereotype.Component;

/** Gateway nhận dạng giọng nói theo lượt (Groq Whisper), uỷ quyền cho {@code tnenglish-ai-core}. */
@Component
public class SpeakingSttGateway {

    private com.example.tnenglish.common.ai.AiConnectionRegistry registry;
    @org.springframework.beans.factory.annotation.Autowired
    void useRegistry(com.example.tnenglish.common.ai.AiConnectionRegistry registry) { this.registry=registry; }
    private final SpeakingProperties properties;
    private final SttPort sttPort;

    public SpeakingSttGateway(SpeakingProperties properties, ObjectMapper mapper) {
        this.properties = properties;
        this.sttPort = new OpenAiCompatibleSttAdapter(mapper);
    }

    public String transcribe(byte[] audio, String mime) {
        var selected=registry==null?null:registry.resolve("speaking.stt");
        if (selected==null && !properties.groqConfigured()) {
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        }
        SttConfig config = new SttConfig(
                selected==null?SttConfig.DEFAULT_GROQ_URL:selected.baseUrl()+"/audio/transcriptions",
                selected==null?properties.groqApiKey():selected.apiKey(),
                selected==null?properties.groqModel():selected.model(),
                null,
                1,
                0L,
                25
        );
        try {
            return sttPort.transcribeText(config, audio, "turn.webm", mime);
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        } catch (Exception ex) {
            throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        }
    }
}
