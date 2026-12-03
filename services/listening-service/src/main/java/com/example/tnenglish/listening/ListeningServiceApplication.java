package com.example.tnenglish.listening;

import com.example.tnenglish.common.autoconfigure.AiRegistryAutoConfiguration;
import com.example.tnenglish.common.autoconfigure.CatalogCacheAutoConfiguration;
import com.example.tnenglish.common.autoconfigure.TnEnglishWebSocketAutoConfiguration;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;

/** Listening is one standard Spring Boot application, persistence unit and HTTP server. */
@SpringBootApplication(exclude = {AiRegistryAutoConfiguration.class,
        CatalogCacheAutoConfiguration.class, TnEnglishWebSocketAutoConfiguration.class})
public class ListeningServiceApplication {
    public static void main(String[] args) {
        SpringApplication.run(ListeningServiceApplication.class, args);
    }
}
