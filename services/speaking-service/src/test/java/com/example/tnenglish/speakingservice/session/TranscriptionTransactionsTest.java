package com.example.tnenglish.speakingservice.session;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotEquals;

class TranscriptionTransactionsTest {
    @Test
    void unchangedServerTranscriptKeepsVoiceProvenance() {
        assertEquals("VOICE", TranscriptionTransactions.trustedMode("VOICE", "I would like a latte", "I would like a latte"));
    }

    @Test
    void editedOrMissingTranscriptIsDowngradedToText() {
        assertEquals("TEXT", TranscriptionTransactions.trustedMode("VOICE", "I would like a latte", "I would like a large latte"));
        assertEquals("TEXT", TranscriptionTransactions.trustedMode("VOICE", null, "I would like a latte"));
        assertEquals("TEXT", TranscriptionTransactions.trustedMode("TEXT", "I would like a latte", "I would like a latte"));
    }

    @Test
    void requestHashBindsAudioAndMimeType() {
        byte[] audio = {1, 2, 3};
        String hash = TranscriptionTransactions.requestHash(audio, "audio/webm");
        assertEquals(hash, TranscriptionTransactions.requestHash(new byte[]{1, 2, 3}, "audio/webm"));
        assertNotEquals(hash, TranscriptionTransactions.requestHash(new byte[]{1, 2, 4}, "audio/webm"));
        assertNotEquals(hash, TranscriptionTransactions.requestHash(audio, "audio/ogg"));
    }
}
