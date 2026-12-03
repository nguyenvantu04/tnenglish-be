package com.example.tnenglish.listening.config;

import com.example.tnenglish.common.audio.SharedPracticeContent;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.PlatformTransactionManager;

@Configuration
public class ShadowingSharedPracticeConfiguration {
    @Bean("shadowingSharedPracticeContent")
    SharedPracticeContent sharedPracticeContent(@org.springframework.beans.factory.annotation.Qualifier("shadowingJdbc") JdbcTemplate jdbc, ObjectMapper mapper, @org.springframework.beans.factory.annotation.Qualifier("shadowingTransactions") PlatformTransactionManager manager,
            @Value("${app.shared-practice.dictation-root:${app.dictation.upload-dir:./uploads/dictation}}") String dictationRoot,
            @Value("${app.shared-practice.shadowing-root:${app.shadowing.catalog-media-dir:./uploads/shadowing/catalog}}") String shadowingRoot,
            @Value("${app.shared-practice.vault:./private-media/practice-content}") String vault) {
        return new SharedPracticeContent(jdbc, mapper, manager, dictationRoot, shadowingRoot, vault);
    }
}
