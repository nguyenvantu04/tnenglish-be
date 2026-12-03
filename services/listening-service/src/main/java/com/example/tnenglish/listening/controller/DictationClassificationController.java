package com.example.tnenglish.listening.controller;

import com.example.tnenglish.common.classification.ClassificationCatalog;
import com.example.tnenglish.common.dto.ApiResponse;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

@RestController
public class DictationClassificationController {
    private final ClassificationCatalog catalog;
    public DictationClassificationController(@org.springframework.beans.factory.annotation.Qualifier("dictationJdbc") JdbcTemplate jdbc, @org.springframework.beans.factory.annotation.Qualifier("dictationTransactions") PlatformTransactionManager manager) {
        catalog = new ClassificationCatalog(jdbc, manager, "DICTATION", "dictation_lessons", "status='PUBLISHED'", "dictation");
    }
    @GetMapping("/dictation-lessons/classification")
    @com.example.tnenglish.common.cache.CatalogCached(seconds = 30)
    public ApiResponse<ClassificationCatalog.Metadata> metadata() {
        return ApiResponse.success("Danh mục trình độ và mục tiêu học", catalog.metadata());
    }
    @GetMapping("/admin/dictation-lessons/classification/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public ApiResponse<ClassificationCatalog.Assignment> assignment(@PathVariable String id) {
        return ApiResponse.success("Phân loại nội dung", catalog.assignment(id));
    }
    @PutMapping("/admin/dictation-lessons/classification/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    @com.example.tnenglish.common.cache.CatalogChanged
    public ApiResponse<ClassificationCatalog.Assignment> update(@PathVariable String id,
            @RequestBody ClassificationCatalog.Draft draft, Authentication auth) {
        return ApiResponse.success("Đã lưu mục tiêu học", catalog.update(id, draft, auth.getName()));
    }
}
