package com.example.tnenglish.aicore.realtime;

import java.time.Instant;

/** Port xin ephemeral auth token cho phiên hội thoại giọng nói realtime. */
public interface RealtimeGrantPort {
    RealtimeGrant issueGrant(RealtimeGrantConfig config, String instruction, Instant expireAt,
                             String resumeHandle, String voiceName);
}
