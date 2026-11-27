package com.example.tnenglish.shadowingservice;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.scheduling.annotation.EnableScheduling;

/**
 * Microservice Shadowing — luyện phát âm theo phương pháp shadowing:
 * nghe câu gốc (kho Shadowing đã xuất bản) → ghi âm giọng mình → chấm điểm phát âm.
 *
 * <p>Service tự sở hữu vòng đời của mình: REST {@code /shadowing/**}, bảng
 * {@code shadowing_attempts}, thư mục file ghi âm riêng, queue RabbitMQ riêng
 * (tự publish - tự consume để tách HTTP khỏi phần AI), STOMP broker riêng
 * {@code /ws-shadow}. Bài, câu, danh mục và media biên soạn thuộc kho riêng;
 * transcript chấm điểm được đọc trong DB Shadowing, không phụ thuộc catalog Dictation.
 */
@SpringBootApplication
@EnableScheduling
public class ShadowingServiceApplication {

    public static void main(String[] args) {
        SpringApplication.run(ShadowingServiceApplication.class, args);
    }
}
