package com.example.tnenglish.vocabularyservice.config;

import jakarta.annotation.PostConstruct;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

/** Kiểm tra credential datasource đã resolve từ cấu hình hoặc environment. Test profile không nối DB. */
@Component
@Profile("!test")
public class VocabularyStartupGuard {
    private final String username;
    private final String password;

    public VocabularyStartupGuard(
            @Value("${spring.datasource.username:}") String username,
            @Value("${spring.datasource.password:}") String password) {
        this.username = username;
        this.password = password;
    }

    @PostConstruct
    void requireDatabaseCredentials() {
        if (username == null || username.isBlank() || password == null || password.isBlank()) {
            throw new IllegalStateException(
                    "Datasource username and password are required; configure spring.datasource or VOCABULARY_DB_USERNAME/VOCABULARY_DB_PASSWORD");
        }
    }
}
