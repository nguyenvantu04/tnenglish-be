package com.example.tnenglish.service.interfaces;

import com.example.tnenglish.enums.DictationStatus;
import com.example.tnenglish.rabbitmq.message.DictationProcessingCompletedMessage;
import com.example.tnenglish.rabbitmq.message.DictationProcessingResult;
import com.example.tnenglish.rabbitmq.message.DictationVideoDownloadMessage;

public interface DictationProcessingService {

    DictationStatus processVideoDownload(DictationVideoDownloadMessage message);

    /**
     * Lưu kết quả xử lý vào DB trong transaction riêng,
     * tách biệt khỏi bước tải file (yt-dlp/ffmpeg) để tránh giữ connection quá lâu.
     */
    DictationStatus saveProcessedResults(DictationProcessingResult result);

    /**
     * Lưu completion event từ media worker tách rời mà không phụ thuộc JPA entity của worker.
     */
    DictationStatus saveProcessedResults(DictationProcessingCompletedMessage message);
}
