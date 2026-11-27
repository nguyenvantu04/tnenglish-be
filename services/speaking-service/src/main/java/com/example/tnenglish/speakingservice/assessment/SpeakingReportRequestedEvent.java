package com.example.tnenglish.speakingservice.assessment;

import java.util.UUID;

/** Published when a speaking session seals a report job so background AI coaching starts right after commit. */
public record SpeakingReportRequestedEvent(UUID sessionId) {}
