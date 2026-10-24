package com.example.tnenglish.shadowingservice.dto;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;

/**
 * Parse response từ api {@code GET /dictation-lessons/sentences/{sentenceId}}
 * và {@code GET /dictation-lessons/{id}/shadowing-content}.
 * Chỉ lấy những field shadowing cần — bỏ qua phần còn lại của api DTO.
 */
@JsonIgnoreProperties(ignoreUnknown = true)
public record DictationSentenceClientDto(
        Long id,
        Long lessonId,
        Integer orderIndex,
        Double startTime,
        Double endTime,
        String transcript,
        String lessonStatus) {

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record SentenceWrapper(Long id, Integer orderIndex, Double startTime, Double endTime, String transcript) {
    }
}
