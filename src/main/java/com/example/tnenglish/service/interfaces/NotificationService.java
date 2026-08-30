package com.example.tnenglish.service.interfaces;

import com.example.tnenglish.dto.response.VideoNotificationResponse;

public interface NotificationService {
    public void sendVideoNotification(String userId, VideoNotificationResponse message);
}
