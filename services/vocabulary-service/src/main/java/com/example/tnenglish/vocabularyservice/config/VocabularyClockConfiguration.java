package com.example.tnenglish.vocabularyservice.config;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.time.Clock;

@Configuration
public class VocabularyClockConfiguration {
    @Bean
    Clock vocabularyClock() {
        return Clock.systemUTC();
    }
}
