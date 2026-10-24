package com.example.tnenglish.shadowingservice;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.scheduling.annotation.EnableScheduling;

/**
 * Microservice Shadowing — luyện phát âm theo phương pháp shadowing:
 * nghe câu gốc (bài dictation đã publish) → ghi âm giọng mình → chấm điểm phát âm.
 *
 * <p>Service tự sở hữu vòng đời của mình: REST {@code /shadowing/**}, bảng
 * {@code shadowing_attempts}, thư mục file ghi âm riêng, queue RabbitMQ riêng
 * (tự publish - tự consume để tách HTTP khỏi phần AI), STOMP broker riêng
 * {@code /ws-shadow}. Chỉ phụ thuộc api ở MỘT điểm đọc: lấy transcript câu qua
 * REST public {@code GET /dictation-lessons/sentences/{id}} khi người dùng submit.
 */
@SpringBootApplication
@EnableScheduling
public class ShadowingServiceApplication {

    public static void main(String[] args) {
        SpringApplication.run(ShadowingServiceApplication.class, args);
    }
}
