package com.example.tnenglish.speakingservice.session;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.speakingservice.SpeakingProperties;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;

class ConversationPolicyTest {
    private final ObjectMapper mapper = new ObjectMapper();

    private JsonNode pinnedSnapshot(SpeakingProperties properties) {
        var root = mapper.createObjectNode();
        root.set("conversationPolicy", mapper.valueToTree(ConversationPolicy.pin(properties, "livekit-gemini", "gemini-live-x")));
        return root;
    }

    @Test
    void pinStoresIdentifiersWithoutSecretsOrFullUrls() {
        var properties = new SpeakingProperties();
        properties.setTextModel("text-model-a");
        properties.setTextBaseUrl("https://user:pass@llm.example.com/v1?key=secret");
        properties.setGroqModel("stt-model-a");
        JsonNode policy = pinnedSnapshot(properties).path("conversationPolicy");
        assertEquals("llm.example.com", policy.path("textEndpointHost").asText());
        assertEquals("stt-model-a", policy.path("sttModel").asText());
        assertEquals("livekit-gemini", policy.path("realtimeProvider").asText());
        assertEquals("elevenlabs", policy.path("ttsProvider").asText());
        assertEquals(com.example.tnenglish.speakingservice.integration.ProviderClients.TTS_MODEL, policy.path("ttsModel").asText());
        assertFalse(policy.toString().contains("secret"));
        assertFalse(policy.toString().contains("pass"));
    }

    @Test
    void pinnedModelMustMatchCurrentConfiguration() {
        var properties = new SpeakingProperties();
        properties.setGroqModel("stt-model-a");
        JsonNode snapshot = pinnedSnapshot(properties);
        assertDoesNotThrow(() -> ConversationPolicy.requireSameModel(snapshot, "sttModel", "stt-model-a"));
        assertThrows(AppException.class, () -> ConversationPolicy.requireSameModel(snapshot, "sttModel", "stt-model-b"));
        assertThrows(AppException.class, () -> ConversationPolicy.requireSameModel(snapshot, "textModel", "anything"));
    }

    @Test
    void legacySnapshotUsesCurrentConfigAndBuiltInTemplate() {
        JsonNode legacy = mapper.createObjectNode();
        assertDoesNotThrow(() -> ConversationPolicy.requireSameModel(legacy, "sttModel", "stt-model-b"));
        assertEquals(ConversationPolicy.TEMPLATE, ConversationPolicy.template(legacy));
    }

    @Test
    void pinnedTemplateIsUsedForPinnedSessions() {
        var root = mapper.createObjectNode();
        root.putObject("conversationPolicy").put("template", "Pinned %s");
        assertEquals("Pinned %s", ConversationPolicy.template(root));
    }
}
