package com.example.tnenglish.vocabularyservice.learning.config;

import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class LearningConfiguration {
    @Bean
    SessionEngine sessionEngine() {
        return new SessionEngine();
    }
}
