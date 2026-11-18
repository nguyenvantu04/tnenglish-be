package com.example.tnenglish.vocabularyservice;

import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Import;

/** Cửa public để test ở package con dùng chung bộ bean in-memory của VocabularySecurityWebTest. */
@TestConfiguration
@Import(VocabularySecurityWebTest.VocabularyTestBeans.class)
public class VocabularySecurityWebTestBeans {
}
