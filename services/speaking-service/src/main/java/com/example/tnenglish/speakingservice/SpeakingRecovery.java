package com.example.tnenglish.speakingservice;

import com.example.tnenglish.speakingservice.session.SessionService;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

@Component
public class SpeakingRecovery {
    private final SessionService sessions;
    public SpeakingRecovery(SessionService sessions) { this.sessions = sessions; }

    @Scheduled(fixedDelay = 15000)
    public void recover() { sessions.recover(); }
}
