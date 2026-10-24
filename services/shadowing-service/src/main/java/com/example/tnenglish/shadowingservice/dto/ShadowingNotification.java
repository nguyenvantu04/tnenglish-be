package com.example.tnenglish.shadowingservice.dto;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;

/**
 * Payload push qua STOMP {@code /user/queue/shadowing} khi chấm xong một attempt.
 * FE nhận thông báo rồi refetch attempt — giữ payload gọn, tránh lệch trạng thái.
 */
public record ShadowingNotification(
        Long attemptId,
        Long sentenceId,
        /** COMPLETED | FAILED. */
        String status,
        String message) {

    public static final String STATUS_COMPLETED = "COMPLETED";
    public static final String STATUS_FAILED = "FAILED";
}
