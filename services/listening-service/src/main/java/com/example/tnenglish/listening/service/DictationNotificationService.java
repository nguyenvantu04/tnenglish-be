package com.example.tnenglish.listening.service;

import com.example.tnenglish.listening.dto.response.VideoNotificationResponse;

public interface DictationNotificationService {
    public void sendVideoNotification(String userId, VideoNotificationResponse message);
}
