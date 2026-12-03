package com.example.tnenglish.listening.service;

import com.example.tnenglish.listening.dto.ShadowingNotification;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.stereotype.Service;

/** Push kết quả chấm điểm tới FE qua STOMP {@code /user/queue/shadowing}. */
@Service
@RequiredArgsConstructor
@Slf4j
public class ShadowingNotificationService {

    private final SimpMessagingTemplate messagingTemplate;

    public void sendShadowingNotification(String userId, ShadowingNotification notification) {
        try {
            messagingTemplate.convertAndSendToUser(userId, "/queue/shadowing", notification);
        } catch (Exception e) {
            // Thông báo thất bại không làm hỏng pipeline — FE vẫn refetch được qua REST.
            log.warn("Gửi STOMP shadowing tới user {} thất bại: {}", userId, e.getMessage());
        }
    }
}
