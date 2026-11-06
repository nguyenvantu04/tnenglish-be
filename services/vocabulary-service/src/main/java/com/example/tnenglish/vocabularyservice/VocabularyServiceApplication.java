package com.example.tnenglish.vocabularyservice;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;

/**
 * Vocabulary bounded context. Không scan entity/repository của api.
 * Checkpoint này sở hữu catalog đọc và policy quyền; chưa nhận review write.
 */
@SpringBootApplication
public class VocabularyServiceApplication {

    public static void main(String[] args) {
        SpringApplication.run(VocabularyServiceApplication.class, args);
    }
}
