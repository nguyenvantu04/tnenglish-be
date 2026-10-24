package com.example.tnenglish.dictationworker.service.interfaces;

import com.example.tnenglish.dictationworker.dto.response.VideoNotificationResponse;

public interface NotificationService {
    public void sendVideoNotification(String userId, VideoNotificationResponse message);
}
