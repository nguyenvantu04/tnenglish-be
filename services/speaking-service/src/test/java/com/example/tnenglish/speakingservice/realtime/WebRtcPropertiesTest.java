package com.example.tnenglish.speakingservice.realtime;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

class WebRtcPropertiesTest {
    @Test
    void acceptsTlsAndLoopbackDevServerOnly() {
        assertTrue(WebRtcProperties.acceptedUrl("wss://project.livekit.cloud"));
        assertTrue(WebRtcProperties.acceptedUrl("ws://localhost:7880"));
        assertTrue(WebRtcProperties.acceptedUrl("ws://127.0.0.1:7880"));
        assertFalse(WebRtcProperties.acceptedUrl("ws://192.168.1.10:7880"));
        assertFalse(WebRtcProperties.acceptedUrl("ws://localhost.evil.com:7880"));
        assertFalse(WebRtcProperties.acceptedUrl("ws://localhost:7880/path"));
        assertFalse(WebRtcProperties.acceptedUrl("http://localhost:7880"));
        assertFalse(WebRtcProperties.acceptedUrl(null));
    }
}
