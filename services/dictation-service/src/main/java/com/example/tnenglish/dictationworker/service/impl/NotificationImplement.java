package com.example.tnenglish.dictationworker.service.impl;

import com.example.tnenglish.dictationworker.dto.response.VideoNotificationResponse;
import com.example.tnenglish.dictationworker.service.interfaces.NotificationService;
import lombok.RequiredArgsConstructor;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.stereotype.Service;

@Service
@RequiredArgsConstructor
public class NotificationImplement implements NotificationService {
    private final SimpMessagingTemplate messagingTemplate;

    @Override
    public void sendVideoNotification(String userId, VideoNotificationResponse message) {
        messagingTemplate.convertAndSendToUser(userId, "/queue/video", message);
    }
}
