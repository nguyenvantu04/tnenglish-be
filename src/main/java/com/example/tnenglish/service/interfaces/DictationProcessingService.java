package com.example.tnenglish.service.interfaces;

import com.example.tnenglish.enums.DictationStatus;
import com.example.tnenglish.rabbitmq.message.DictationVideoDownloadMessage;

public interface DictationProcessingService {

    DictationStatus processVideoDownload(DictationVideoDownloadMessage message);
}
