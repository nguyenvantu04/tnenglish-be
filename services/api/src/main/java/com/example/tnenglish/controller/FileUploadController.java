package com.example.tnenglish.controller;

import com.example.tnenglish.dto.response.ApiResponse;
import com.example.tnenglish.dto.response.FileUploadResponse;
import com.example.tnenglish.service.interfaces.FileStorageService;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

@RestController
@RequestMapping("/files")
@RequiredArgsConstructor
@FieldDefaults(makeFinal = true, level = AccessLevel.PRIVATE)
public class FileUploadController {

    FileStorageService fileStorageService;

    @PostMapping(value = "/upload", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<ApiResponse<FileUploadResponse>> upload(
            @RequestParam("file") MultipartFile file,
            @RequestParam(value = "folder", defaultValue = "general") String folder) {
        FileUploadResponse data = fileStorageService.store(file, sanitizeFolder(folder));
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.success("Upload file thành công", data));
    }

    @DeleteMapping
    public ResponseEntity<ApiResponse<Void>> delete(@RequestParam("path") String path) {
        fileStorageService.delete(path);
        return ResponseEntity.ok(ApiResponse.success("Xoá file thành công"));
    }

    private String sanitizeFolder(String folder) {
        return folder.replaceAll("[^a-zA-Z0-9_-]", "");
    }
}
