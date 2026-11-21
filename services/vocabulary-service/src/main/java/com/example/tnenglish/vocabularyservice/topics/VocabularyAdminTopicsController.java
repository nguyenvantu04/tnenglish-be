package com.example.tnenglish.vocabularyservice.topics;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.common.topics.TopicSnapshot;
import org.springframework.context.annotation.Profile;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;
import java.util.List;

@RestController
@Profile("!test")
@RequestMapping("/vocabulary/admin/topics")
@PreAuthorize("hasRole('ADMIN')")
public class VocabularyAdminTopicsController {
    private final VocabularyTopicIntegration integration;
    private final VocabularyCollectionTopics topics;
    public VocabularyAdminTopicsController(VocabularyTopicIntegration integration, VocabularyCollectionTopics topics) {
        this.integration = integration; this.topics = topics;
    }
    @GetMapping("/sync")
    public ApiResponse<VocabularyTopicIntegration.Status> status() { return ApiResponse.success("Đồng bộ chủ đề", integration.status()); }
    @PostMapping("/sync")
    public ApiResponse<VocabularyTopicIntegration.Status> sync() { integration.sync(); return status(); }
    @GetMapping("/collections/{id}")
    public ApiResponse<VocabularyCollectionTopics.Assignment> get(@PathVariable long id) {
        return ApiResponse.success("Chủ đề của bộ từ", topics.get(id));
    }
    @PutMapping("/collections/{id}")
    public ApiResponse<VocabularyCollectionTopics.Assignment> save(@PathVariable long id,
            @RequestBody VocabularyCollectionTopics.Draft draft, Authentication auth) {
        return ApiResponse.success("Đã lưu chủ đề của bộ từ", topics.save(id, draft, auth.getName()));
    }
}
