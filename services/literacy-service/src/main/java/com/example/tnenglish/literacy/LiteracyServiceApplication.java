package com.example.tnenglish.literacy;

import com.example.tnenglish.common.autoconfigure.AiRegistryAutoConfiguration;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;

/** Reading and Writing share one ordinary Spring Boot service and one database. */
@SpringBootApplication(exclude = AiRegistryAutoConfiguration.class)
public class LiteracyServiceApplication {
    public static void main(String[] args) {
        SpringApplication.run(LiteracyServiceApplication.class, args);
    }
}
