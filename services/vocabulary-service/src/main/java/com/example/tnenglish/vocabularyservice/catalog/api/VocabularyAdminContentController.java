package com.example.tnenglish.vocabularyservice.catalog.api;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.application.AdminContentDraft;
import com.example.tnenglish.vocabularyservice.catalog.application.AdminContentService;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import org.springframework.context.annotation.Profile;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@Profile("!test")
@RequestMapping("/vocabulary/admin/content")
@PreAuthorize("hasRole('ADMIN')")
public class VocabularyAdminContentController {
    private final AdminContentService content;

    public VocabularyAdminContentController(AdminContentService content) { this.content = content; }

    @GetMapping("/collections/{id}/words")
    public ResponseEntity<ApiResponse<CatalogResponses.PageResponse<AdminContentService.WordRow>>> words(
            @PathVariable long id, @RequestParam(required = false) String keyword,
            @RequestParam(required = false) Integer page, @RequestParam(required = false) Integer size) {
        return ResponseEntity.ok(ApiResponse.success("Danh sách từ quản trị", content.words(id, keyword, page, size)));
    }

    @GetMapping("/word-sets/{id}/words")
    public ResponseEntity<ApiResponse<CatalogResponses.PageResponse<AdminContentService.WordRow>>> wordSetWords(
            @PathVariable long id, @RequestParam(required = false) String keyword,
            @RequestParam(required = false) Integer page, @RequestParam(required = false) Integer size) {
        return ResponseEntity.ok(ApiResponse.success("Danh sách từ trong bài quản trị", content.wordSetWords(id, keyword, page, size)));
    }

    @GetMapping("/collections/{id}/word-sets")
    public ResponseEntity<ApiResponse<CatalogResponses.PageResponse<AdminContentService.WordSetRow>>> wordSets(
            @PathVariable long id, @RequestParam(required = false) String keyword,
            @RequestParam(required = false) Integer page, @RequestParam(required = false) Integer size) {
        return ResponseEntity.ok(ApiResponse.success("Danh sách bài từ vựng quản trị", content.wordSets(id, keyword, page, size)));
    }

    @PostMapping("/collections")
    public ResponseEntity<ApiResponse<AdminContentService.CreatedCollection>> createCollection(
            @RequestBody com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionCreateDraft draft,
            @AuthenticationPrincipal Jwt jwt) {
        return ResponseEntity.status(201).body(ApiResponse.success("Đã tạo bộ từ vựng",
                content.createCollection(draft, actor(jwt))));
    }

    @PostMapping("/collections/{id}/word-sets")
    public ResponseEntity<ApiResponse<AdminContentService.WordSetContent>> createWordSet(
            @PathVariable long id,
            @RequestBody com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetCreateDraft draft,
            @AuthenticationPrincipal Jwt jwt) {
        return ResponseEntity.status(201).body(ApiResponse.success("Đã thêm bài từ vựng",
                content.createWordSetWithDetails(id, draft, actor(jwt))));
    }

    @PostMapping("/word-sets/{id}/import/preview")
    public ResponseEntity<ApiResponse<AdminContentService.ImportPreview>> previewWordImport(
            @PathVariable long id,
            @RequestBody com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft draft,
            @AuthenticationPrincipal Jwt jwt) {
        String actor = actor(jwt);
        if (draft == null) throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        return ResponseEntity.ok(ApiResponse.success("Xem trước từ nhập",
                content.previewWordImport(id, draft.validated(), actor)));
    }

    @PostMapping("/word-sets/{id}/import")
    public ResponseEntity<ApiResponse<AdminContentService.ImportedWords>> importWords(
            @PathVariable long id,
            @RequestBody com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft draft,
            @AuthenticationPrincipal Jwt jwt) {
        String actor = actor(jwt);
        if (draft == null) throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        return ResponseEntity.status(201).body(ApiResponse.success("Đã thêm lô từ mới",
                content.importWords(id, draft.validated(), actor)));
    }

    @PostMapping("/word-sets/{id}/words")
    public ResponseEntity<ApiResponse<AdminContentService.WordContent>> createWord(
            @PathVariable long id,
            @RequestBody com.example.tnenglish.vocabularyservice.catalog.application.AdminWordCreateDraft draft,
            @AuthenticationPrincipal Jwt jwt) {
        return ResponseEntity.status(201).body(ApiResponse.success("Đã thêm từ",
                content.createWord(id, draft, actor(jwt))));
    }

    @GetMapping("/words/{id}")
    public ResponseEntity<ApiResponse<AdminContentService.WordContent>> word(@PathVariable long id) {
        return ResponseEntity.ok(ApiResponse.success("Nội dung từ dành cho quản trị", content.word(id)));
    }

    @PutMapping("/words/{id}")
    public ResponseEntity<ApiResponse<AdminContentService.WordContent>> updateWord(
            @PathVariable long id, @RequestBody AdminContentDraft draft, @AuthenticationPrincipal Jwt jwt) {
        return ResponseEntity.ok(ApiResponse.success("Đã lưu nội dung từ", content.updateWord(id, draft, actor(jwt))));
    }

    @GetMapping("/collections/{id}")
    public ResponseEntity<ApiResponse<AdminContentService.Publication>> collection(@PathVariable long id) {
        return ResponseEntity.ok(ApiResponse.success("Trạng thái xuất bản", content.collection(id)));
    }

    @GetMapping("/collections/{id}/metadata")
    public ResponseEntity<ApiResponse<AdminContentService.CollectionContent>> collectionContent(@PathVariable long id) {
        return ResponseEntity.ok(ApiResponse.success("Thông tin bộ từ", content.collectionContent(id)));
    }

    @PutMapping("/collections/{id}/metadata")
    public ResponseEntity<ApiResponse<AdminContentService.CollectionContent>> updateCollection(
            @PathVariable long id,
            @RequestBody com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionDraft draft,
            @AuthenticationPrincipal Jwt jwt) {
        return ResponseEntity.ok(ApiResponse.success("Đã lưu thông tin bộ từ", content.updateCollection(id, draft, actor(jwt))));
    }

    @DeleteMapping("/collections/{id}")
    public ResponseEntity<ApiResponse<AdminContentService.DeletedCollection>> deleteEmptyCollection(
            @PathVariable long id, @RequestParam(required = false) Integer expectedVersion,
            @AuthenticationPrincipal Jwt jwt) {
        String actor = actor(jwt);
        if (expectedVersion == null || expectedVersion < 1) throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        return ResponseEntity.ok(ApiResponse.success("Đã xóa bộ từ trống",
                content.deleteEmptyCollection(id, expectedVersion, actor)));
    }

    @DeleteMapping("/word-sets/{id}")
    public ResponseEntity<ApiResponse<AdminContentService.DeletedWordSet>> deleteEmptyWordSet(
            @PathVariable long id, @RequestParam(required = false) Integer expectedCollectionVersion,
            @AuthenticationPrincipal Jwt jwt) {
        String actor = actor(jwt);
        if (expectedCollectionVersion == null || expectedCollectionVersion < 1) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        return ResponseEntity.ok(ApiResponse.success("Đã xóa bài từ vựng trống",
                content.deleteEmptyWordSet(id, expectedCollectionVersion, actor)));
    }

    public record WordSetOrderRequest(Integer expectedCollectionVersion, String direction) {}

    @PutMapping("/word-sets/{id}/order")
    public ResponseEntity<ApiResponse<AdminContentService.MovedWordSet>> moveWordSet(
            @PathVariable long id, @RequestBody WordSetOrderRequest request, @AuthenticationPrincipal Jwt jwt) {
        String actor = actor(jwt);
        if (request == null || request.expectedCollectionVersion() == null || request.expectedCollectionVersion() < 1
                || request.expectedCollectionVersion() == Integer.MAX_VALUE
                || !("UP".equals(request.direction()) || "DOWN".equals(request.direction()))) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        return ResponseEntity.ok(ApiResponse.success("Đã đổi thứ tự bài từ vựng",
                content.moveWordSet(id, request.expectedCollectionVersion(), request.direction(), actor)));
    }

    @GetMapping("/word-sets/{id}/group")
    public ResponseEntity<ApiResponse<AdminContentService.WordSetGroup>> wordSetGroup(@PathVariable long id) {
        return ResponseEntity.ok(ApiResponse.success("Nhóm bài từ vựng", content.wordSetGroup(id)));
    }

    @PutMapping("/word-sets/{id}/group")
    public ResponseEntity<ApiResponse<AdminContentService.WordSetGroup>> updateWordSetGroup(
            @PathVariable long id,
            @RequestBody com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft draft,
            @AuthenticationPrincipal Jwt jwt) {
        String actor = actor(jwt);
        if (draft == null) throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        return ResponseEntity.ok(ApiResponse.success("Đã lưu nhóm bài từ vựng",
                content.updateWordSetGroup(id, draft.validated(), actor)));
    }

    @GetMapping("/word-sets/{id}/level")
    public ResponseEntity<ApiResponse<AdminContentService.WordSetLevel>> wordSetLevel(@PathVariable long id) {
        return ResponseEntity.ok(ApiResponse.success("Trình độ bài từ vựng", content.wordSetLevel(id)));
    }

    @PutMapping("/word-sets/{id}/level")
    public ResponseEntity<ApiResponse<AdminContentService.WordSetLevel>> updateWordSetLevel(
            @PathVariable long id,
            @RequestBody com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetLevelDraft draft,
            @AuthenticationPrincipal Jwt jwt) {
        String actor = actor(jwt);
        if (draft == null) throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        return ResponseEntity.ok(ApiResponse.success("Đã lưu trình độ bài từ vựng",
                content.updateWordSetLevel(id, draft.validated(), actor)));
    }

    @GetMapping("/word-sets/{id}/metadata")
    public ResponseEntity<ApiResponse<AdminContentService.WordSetContent>> wordSetContent(@PathVariable long id) {
        return ResponseEntity.ok(ApiResponse.success("Thông tin bài từ vựng", content.wordSetContent(id)));
    }

    @PutMapping("/word-sets/{id}/metadata")
    public ResponseEntity<ApiResponse<AdminContentService.WordSetContent>> updateWordSet(
            @PathVariable long id,
            @RequestBody com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft draft,
            @AuthenticationPrincipal Jwt jwt) {
        return ResponseEntity.ok(ApiResponse.success("Đã lưu thông tin bài từ vựng", content.updateWordSet(id, draft, actor(jwt))));
    }

    public record PublicationRequest(int expectedVersion, boolean published) {}

    @PutMapping("/collections/{id}/publication")
    public ResponseEntity<ApiResponse<AdminContentService.Publication>> publish(
            @PathVariable long id, @RequestBody PublicationRequest request, @AuthenticationPrincipal Jwt jwt) {
        return ResponseEntity.ok(ApiResponse.success("Đã cập nhật xuất bản",
                content.publish(id, request.expectedVersion(), request.published(), actor(jwt))));
    }

    private static String actor(Jwt jwt) {
        String id = jwt == null ? null : jwt.getClaimAsString("userId");
        if (id == null || id.isBlank()) throw new AppException(VocabularyErrorCode.AUTH_REQUIRED);
        return id;
    }
}
