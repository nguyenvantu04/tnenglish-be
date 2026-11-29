package com.example.tnenglish.aicore.probe;

import java.util.List;

/** Kết quả tải danh sách model nhận dạng giọng nói (STT) từ endpoint /models. */
public record SttModelListResult(
        boolean ok,
        int statusCode,
        long latencyMs,
        String host,
        List<String> models,
        int totalModelsCount,
        String errorCode,
        String errorMessage
) {
}
