package com.example.tnenglish.common.ai;

import java.util.List;

/** Non-secret, task-specific allowlist. Absence (managed=false) preserves the module's legacy voices. */
public record AiVoicePolicy(boolean managed, String connectionId, long revision, String defaultVoice,
                            List<Voice> voices) {
    public record Voice(String id, String name, String language) {}
    public static AiVoicePolicy legacy() { return new AiVoicePolicy(false,"",0,"",List.of()); }
}
