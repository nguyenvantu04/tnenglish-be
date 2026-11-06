package com.example.tnenglish.vocabularyservice.catalog.application;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;

public record PageBounds(int page, int size) {
    public static PageBounds parse(Integer page, Integer size) {
        int resolvedPage = page == null ? 0 : page;
        int resolvedSize = size == null ? 20 : size;
        if (resolvedPage < 0 || resolvedSize < 1 || resolvedSize > 50) {
            throw new AppException(VocabularyErrorCode.INVALID_PAGE);
        }
        return new PageBounds(resolvedPage, resolvedSize);
    }
}
