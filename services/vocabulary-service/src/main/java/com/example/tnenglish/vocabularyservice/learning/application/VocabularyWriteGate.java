package com.example.tnenglish.vocabularyservice.learning.application;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

@Component
public class VocabularyWriteGate {
    private final boolean enabled;

    public VocabularyWriteGate(@Value("${app.vocabulary.writes-enabled:false}") boolean enabled) {
        this.enabled = enabled;
    }

    public void assertEnabled() {
        if (!enabled) {
            throw new AppException(VocabularyErrorCode.WRITES_DISABLED);
        }
    }

    public boolean enabled() {
        return enabled;
    }
}
