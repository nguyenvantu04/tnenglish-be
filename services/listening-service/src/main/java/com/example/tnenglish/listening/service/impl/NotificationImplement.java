package com.example.tnenglish.listening.service.impl;

import com.example.tnenglish.listening.dto.response.VideoNotificationResponse;
import com.example.tnenglish.listening.service.DictationNotificationService;
import lombok.RequiredArgsConstructor;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.stereotype.Service;

@Service
@RequiredArgsConstructor
public class NotificationImplement implements DictationNotificationService {
    private final SimpMessagingTemplate messagingTemplate;

    @Override
    public void sendVideoNotification(String userId, VideoNotificationResponse message) {
        messagingTemplate.convertAndSendToUser(userId, "/queue/video", message);
    }
}
