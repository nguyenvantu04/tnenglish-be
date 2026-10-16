package com.example.tnenglish.service.interfaces;

import com.example.tnenglish.dto.request.VocabularyCreateRequest;
import com.example.tnenglish.dto.request.VocabularyUpdateRequest;
import com.example.tnenglish.dto.response.CsvImportResponse;
import com.example.tnenglish.dto.response.ExcelImportResponse;
import com.example.tnenglish.dto.response.PageResponse;
import com.example.tnenglish.dto.response.VocabularyResponse;
import org.springframework.data.domain.Pageable;
import org.springframework.web.multipart.MultipartFile;

public interface VocabularyService {

    VocabularyResponse create(VocabularyCreateRequest request);

    VocabularyResponse update(Long id, VocabularyUpdateRequest request);

    VocabularyResponse getById(Long id);


    PageResponse<VocabularyResponse> list(String keyword, Long wordSetId, Long vocabularySetId, Pageable pageable);

    void delete(Long id);


    PageResponse<VocabularyResponse> listForAdmin(String keyword, Long wordSetId, Long vocabularySetId, Pageable pageable);

    VocabularyResponse getByIdForAdmin(Long id);

    VocabularyResponse restore(Long id);

    /**
     * Admin: import từ vựng hàng loạt từ file CSV vào 1 WordSet.
     * Header CSV: word,meaning,pronunciation,example_sentence,audio_url,image_url,level,part_of_speech
     * Bỏ qua dòng lỗi, trả kết quả chi tiết (imported/skipped/errors).
     */
    CsvImportResponse importCsv(Long wordSetId, MultipartFile file);
    ExcelImportResponse importExcel(Long wordSetId, MultipartFile file);

}
