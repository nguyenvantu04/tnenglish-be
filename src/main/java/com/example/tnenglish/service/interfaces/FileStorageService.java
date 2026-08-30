package com.example.tnenglish.service.interfaces;

import com.example.tnenglish.dto.response.FileUploadResponse;
import org.springframework.web.multipart.MultipartFile;

public interface FileStorageService {

    FileUploadResponse store(MultipartFile file, String subfolder);

    void delete(String relativePath);
}
