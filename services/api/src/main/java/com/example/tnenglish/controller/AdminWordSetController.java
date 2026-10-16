package com.example.tnenglish.controller;

import com.example.tnenglish.dto.response.*;
import com.example.tnenglish.dto.request.WordSetCreateRequest;
import com.example.tnenglish.dto.request.WordSetUpdateRequest;
import com.example.tnenglish.service.impl.ErrorReportService;
import com.example.tnenglish.service.interfaces.VocabularyService;
import com.example.tnenglish.service.interfaces.WordSetService;
import jakarta.validation.Valid;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springdoc.core.annotations.ParameterObject;
import org.springframework.core.io.ByteArrayResource;
import org.springframework.core.io.Resource;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.web.PageableDefault;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

/**
 * Quản trị WordSet (admin). list/getById gồm cả unit đã xoá mềm.
 */
@RestController
@RequestMapping("/admin/word-sets")
@RequiredArgsConstructor
@FieldDefaults(makeFinal = true, level = AccessLevel.PRIVATE)
@PreAuthorize("hasRole('ADMIN')")
public class AdminWordSetController {

    WordSetService wordSetService;
    VocabularyService vocabularyService;
    ErrorReportService errorReportService;

    @GetMapping
    public ResponseEntity<ApiResponse<PageResponse<WordSetResponse>>> list(
            @RequestParam Long vocabularySetId,
            @ParameterObject
            @PageableDefault(size = 50, sort = "displayOrder", direction = Sort.Direction.ASC) Pageable pageable) {
        PageResponse<WordSetResponse> data = wordSetService.listForAdmin(vocabularySetId, pageable);
        return ResponseEntity.ok(ApiResponse.success("Lấy danh sách unit (admin) thành công", data));
    }

    @GetMapping("/{id}")
    public ResponseEntity<ApiResponse<WordSetResponse>> getById(@PathVariable Long id) {
        WordSetResponse data = wordSetService.getByIdForAdmin(id);
        return ResponseEntity.ok(ApiResponse.success("Lấy unit (admin) thành công", data));
    }

    @PostMapping
    public ResponseEntity<ApiResponse<WordSetResponse>> create(
            @RequestBody @Valid WordSetCreateRequest request) {
        WordSetResponse data = wordSetService.create(request);
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.success("Tạo unit thành công", data));
    }

    @PutMapping("/{id}")
    public ResponseEntity<ApiResponse<WordSetResponse>> update(
            @PathVariable Long id,
            @RequestBody @Valid WordSetUpdateRequest request) {
        WordSetResponse data = wordSetService.update(id, request);
        return ResponseEntity.ok(ApiResponse.success("Cập nhật unit thành công", data));
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<ApiResponse<Void>> delete(@PathVariable Long id) {
        wordSetService.delete(id);
        return ResponseEntity.ok(ApiResponse.success("Xoá unit thành công"));
    }

    @PutMapping("/{id}/restore")
    public ResponseEntity<ApiResponse<WordSetResponse>> restore(@PathVariable Long id) {
        WordSetResponse data = wordSetService.restore(id);
        return ResponseEntity.ok(ApiResponse.success("Khôi phục unit thành công", data));
    }

    @PostMapping(value = "/{wordSetId}/vocabularies/import-csv", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<ApiResponse<CsvImportResponse>> importCsv(
            @PathVariable Long wordSetId,
            @RequestParam("file") MultipartFile file) {
        CsvImportResponse data = vocabularyService.importCsv(wordSetId, file);
        return ResponseEntity.ok(ApiResponse.success("Import CSV thành công", data));
    }
    @PostMapping(value = "/{wordSetId}/vocabularies/import-excel",consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<ApiResponse<ExcelImportResponse>> importExcel
            (@PathVariable Long wordSetId,
             @RequestParam("file") MultipartFile file){
       ExcelImportResponse data = vocabularyService.importExcel(wordSetId, file);
        return ResponseEntity.ok(ApiResponse.success("Import Excel thành công", data));
    }
    @GetMapping("/{wordSetId}/import/errors/{reportId}")
    public ResponseEntity<Resource> downloadErrorReport(@PathVariable Long wordSetId,
                                                        @PathVariable String reportId) {
        byte[] fileContent = errorReportService.consumeErrorReport(wordSetId, reportId);

        if (fileContent == null || fileContent.length == 0) {
            return ResponseEntity.notFound().build();
        }

        ByteArrayResource resource = new ByteArrayResource(fileContent);

        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=import_errors.xlsx")
                .contentType(MediaType.parseMediaType(
                        "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"))
                .body(resource);
    }
}
