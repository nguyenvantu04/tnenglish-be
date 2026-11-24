package com.example.tnenglish.speakingservice;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.scheduling.annotation.EnableScheduling;

/** Microservice Speaking. Schema thuộc tnenglish_speaking; không ghi bảng user/topic của service khác. */
@SpringBootApplication
@EnableScheduling
public class SpeakingServiceApplication {
    public static void main(String[] args) {
        SpringApplication.run(SpeakingServiceApplication.class, args);
    }
}
