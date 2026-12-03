package com.example.tnenglish.listening.service;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.listening.dto.DictationSentenceClientDto;
import com.example.tnenglish.listening.exception.ShadowingErrorCode;
import com.example.tnenglish.listening.exception.DictationErrorCode;
import org.springframework.stereotype.Component;

/** Compatibility facade for existing callers; resolves trusted content locally, never over loopback HTTP. */
@Component
public class DictationApiClient {
    private final DictationService dictation;

    public DictationApiClient(DictationService dictation) {
        this.dictation = dictation;
    }

    public DictationSentenceClientDto fetchSentence(long sentenceId) {
        try {
            var sentence = dictation.getSentenceForShadowing(sentenceId);
            if (sentence == null || sentence.id() == null)
                throw new AppException(ShadowingErrorCode.SENTENCE_NOT_FOUND);
            return new DictationSentenceClientDto(sentence.id(), sentence.lessonId(), sentence.orderIndex(),
                    sentence.startTime(), sentence.endTime(), sentence.transcript(), sentence.lessonStatus());
        } catch (AppException error) {
            if (error.getErrorCode() == DictationErrorCode.DICTATION_SENTENCE_NOT_FOUND)
                throw new AppException(ShadowingErrorCode.SENTENCE_NOT_FOUND);
            throw error;
        } catch (org.springframework.dao.DataAccessException error) {
            throw new AppException(ShadowingErrorCode.API_DICTATION_UNAVAILABLE);
        }
    }
}
