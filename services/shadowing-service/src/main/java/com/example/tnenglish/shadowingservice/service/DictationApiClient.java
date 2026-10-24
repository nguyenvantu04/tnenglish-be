package com.example.tnenglish.shadowingservice.service;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.shadowingservice.dto.DictationSentenceClientDto;
import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.shadowingservice.exception.ShadowingErrorCode;
import com.fasterxml.jackson.databind.DeserializationFeature;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClientException;
import org.springframework.web.client.RestTemplate;

/**
 * Gọi api (public REST, không cần auth) để lấy transcript câu dictation
 * làm đề bài chấm điểm. Nguồn sự thật về nội dung luôn là api — client KHÔNG
 * bao giờ gửi transcript lên (tránh tin tưởng dữ liệu từ client).
 */
@Component
@Slf4j
public class DictationApiClient {

    private final RestTemplate restTemplate;
    private final String apiBaseUrl;
    private final ObjectMapper mapper;

    public DictationApiClient(@Value("${app.dictation.base-url:http://localhost:8084}") String dictationBaseUrl) {
        this.apiBaseUrl = dictationBaseUrl;
        this.restTemplate = new RestTemplate();
        this.mapper = new ObjectMapper()
                .configure(DeserializationFeature.FAIL_ON_UNKNOWN_PROPERTIES, false);
    }

    /**
     * @return DTO chứa transcript + trạng thái bài học ({@code lessonStatus=PUBLISHED}
     * mới được luyện), hoặc throw {@link ShadowingErrorCode#SENTENCE_NOT_FOUND}.
     */
    public DictationSentenceClientDto fetchSentence(long sentenceId) {
        String url = apiBaseUrl + "/dictation-lessons/sentences/" + sentenceId;
        try {
            String body = restTemplate.getForObject(url, String.class);
            JsonNode data = mapper.readTree(body == null ? "{}" : body).path("data");
            DictationSentenceClientDto dto = mapper.treeToValue(data, DictationSentenceClientDto.class);
            if (dto == null || dto.id() == null) {
                throw new AppException(ShadowingErrorCode.SENTENCE_NOT_FOUND);
            }
            return dto;
        } catch (AppException e) {
            throw e;
        } catch (RestClientException | com.fasterxml.jackson.core.JsonProcessingException e) {
            // Phân biệt 2 lỗi: api trả 404 (câu không tồn tại) vs api không phản hồi (502).
            if (e.getMessage() != null && e.getMessage().contains(": 404")) {
                throw new AppException(ShadowingErrorCode.SENTENCE_NOT_FOUND);
            }
            log.warn("Lấy câu {} từ api thất bại: {}", sentenceId, e.getMessage());
            throw new AppException(ShadowingErrorCode.API_DICTATION_UNAVAILABLE);
        }
    }
}
