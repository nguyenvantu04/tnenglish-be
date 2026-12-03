package com.example.tnenglish.service.impl;

import com.example.tnenglish.dto.response.FileUploadResponse;
import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.exception.AppException;
import com.example.tnenglish.service.interfaces.FileStorageService;
import jakarta.annotation.PostConstruct;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardCopyOption;
import java.util.Set;
import java.util.UUID;

@Service
@Slf4j
public class FileStorageImplement implements FileStorageService {

    private final Path rootDir;
    private final Set<String> allowedTypes;

    public FileStorageImplement(
            @Value("${app.upload.dir:./uploads}") String uploadDir,
            @Value("${app.upload.allowed-types}") String allowedTypesStr) {
        this.rootDir = Paths.get(uploadDir).toAbsolutePath().normalize();
        this.allowedTypes = Set.of(allowedTypesStr.split(","));
    }

    @PostConstruct
    void init() {
        try {
            Files.createDirectories(rootDir);
        } catch (IOException e) {
            throw new RuntimeException("Không thể tạo thư mục upload: " + rootDir, e);
        }
    }

    @Override
    public FileUploadResponse store(MultipartFile file, String subfolder) {
        if (file.isEmpty()) {
            throw new AppException(ErrorCode.FILE_EMPTY);
        }

        String contentType = file.getContentType();
        if (contentType == null || !allowedTypes.contains(contentType)) {
            throw new AppException(ErrorCode.FILE_TYPE_NOT_ALLOWED);
        }

        String originalName = StringUtils.cleanPath(
                file.getOriginalFilename() != null ? file.getOriginalFilename() : "file");

        String ext = "";
        int dotIdx = originalName.lastIndexOf('.');
        if (dotIdx > 0) {
            ext = originalName.substring(dotIdx);
        }
        String storedName = UUID.randomUUID() + ext;

        try {
            Path targetDir = rootDir.resolve(subfolder);
            Files.createDirectories(targetDir);

            Path targetPath = targetDir.resolve(storedName);
            Files.copy(file.getInputStream(), targetPath, StandardCopyOption.REPLACE_EXISTING);

            String relativePath = subfolder + "/" + storedName;
            String url = "/uploads/" + relativePath;

            return new FileUploadResponse(storedName, url, contentType, file.getSize());
        } catch (IOException e) {
            log.error("Upload file thất bại: {}", e.getMessage());
            throw new AppException(ErrorCode.FILE_UPLOAD_FAILED);
        }
    }

    @Override
    public void delete(String relativePath) {
        try {
            Path filePath = rootDir.resolve(relativePath).normalize();
            if (!filePath.startsWith(rootDir)) {
                return;
            }
            Files.deleteIfExists(filePath);
        } catch (IOException e) {
            log.warn("Xoá file thất bại: {}", e.getMessage());
        }
    }
}
