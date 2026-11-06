package com.example.tnenglish.vocabularyservice.catalog.application;

/** Lỗi đọc catalog/stats. Không được biến thành số 0. */
public class CatalogReadException extends RuntimeException {
    public CatalogReadException(String message, Throwable cause) {
        super(message, cause);
    }

    public CatalogReadException(String message) {
        super(message);
    }
}
