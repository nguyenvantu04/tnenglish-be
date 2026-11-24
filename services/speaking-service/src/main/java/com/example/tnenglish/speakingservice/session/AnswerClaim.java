package com.example.tnenglish.speakingservice.session;

import java.util.UUID;

public record AnswerClaim(UUID id, UUID token, UUID userTurnId, int order, boolean duplicate, String assistantText, UUID assistantTurnId, int conversationVersion) {
}
