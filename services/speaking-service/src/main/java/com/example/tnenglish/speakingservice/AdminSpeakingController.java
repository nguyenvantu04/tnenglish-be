package com.example.tnenglish.speakingservice;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.speakingservice.catalog.CatalogService;
import com.example.tnenglish.speakingservice.security.SpeakingUser;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/admin/speaking")
public class AdminSpeakingController {
    private final SpeakingUser users;
    private final CatalogService catalog;
    private final SpeakingProperties properties;

    public AdminSpeakingController(SpeakingUser users, CatalogService catalog, SpeakingProperties properties) {
        this.users = users;
        this.catalog = catalog;
        this.properties = properties;
    }

    @GetMapping("/scenarios")
    public ApiResponse<List<Map<String, Object>>> list() {
        users.requireAdmin();
        return ApiResponse.success("Danh sách tình huống", catalog.adminList());
    }

    @PostMapping("/scenarios")
    public ApiResponse<Map<String, Object>> create(@Valid @RequestBody CatalogService.Draft body) {
        users.requireAdmin();
        return ApiResponse.success("Đã lưu bản nháp", catalog.saveDraft(users.id(), null, body));
    }

    @PostMapping("/scenarios/{id}")
    public ApiResponse<Map<String, Object>> update(@PathVariable UUID id, @Valid @RequestBody CatalogService.Draft body) {
        users.requireAdmin();
        return ApiResponse.success("Đã cập nhật bản nháp", catalog.saveDraft(users.id(), id, body));
    }

    @PostMapping("/scenarios/{id}/publish")
    public ApiResponse<Map<String, Object>> publish(@PathVariable UUID id) {
        users.requireAdmin();
        return ApiResponse.success("Đã xuất bản phiên bản mới", catalog.publish(users.id(), id));
    }

    @PostMapping("/scenarios/{id}/clone")
    public ApiResponse<Map<String, Object>> clonePublished(@PathVariable UUID id) {
        users.requireAdmin();
        return ApiResponse.success("Đã tạo bản nháp từ phiên bản đã xuất bản", catalog.clonePublished(users.id(), id));
    }

    @PostMapping("/scenarios/{id}/archive")
    public ApiResponse<Map<String, Object>> archive(@PathVariable UUID id) {
        users.requireAdmin();
        return ApiResponse.success("Đã lưu trữ tình huống", catalog.archive(users.id(), id));
    }

    @GetMapping("/operations")
    public ApiResponse<Map<String, Object>> operations() {
        users.requireAdmin();
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("catalogEnabled", properties.catalogEnabled());
        body.put("realtimeConfigured", properties.geminiConfigured());
        body.put("turnBasedConfigured", properties.textConfigured());
        body.put("sttConfigured", properties.groqConfigured());
        body.put("ttsConfigured", properties.ttsConfigured());
        body.put("reportsEnabled", properties.reportsEnabled());
        body.put("newSessionsEnabled", properties.newSessionsEnabled());
        body.put("policyVersion", properties.policyVersion());
        body.put("secretsVisible", false);
        return ApiResponse.success("Trạng thái vận hành", body);
    }
}
