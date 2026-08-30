package com.example.tnenglish.service.interfaces;

import com.example.tnenglish.dto.request.VocabularySetCreateRequest;
import com.example.tnenglish.dto.request.VocabularySetUpdateRequest;
import com.example.tnenglish.dto.response.VocabularySetResponse;
import com.example.tnenglish.dto.response.PageResponse;
import org.springframework.data.domain.Pageable;

public interface VocabularySetService {

    VocabularySetResponse create(VocabularySetCreateRequest request);

    VocabularySetResponse update(Long id, VocabularySetUpdateRequest request);

    VocabularySetResponse getById(Long id);

    VocabularySetResponse getBySlug(String slug);

    /**
     * Liệt kê bộ từ vựng đã publish (trang Practice Vocabulary), có filter:
     * - keyword: tìm theo tên.
     * - categoryId / categorySlug: lọc theo tag (tab IELTS / TOEIC / ...).
     */
    PageResponse<VocabularySetResponse> list(String keyword, Long categoryId, String categorySlug, Pageable pageable);

    void delete(Long id);

    /* ===================== Admin reads (gồm cả chưa publish + đã xoá mềm) ===================== */

    /** Admin: liệt kê bộ từ vựng gồm cả chưa publish & đã xoá mềm, filter keyword/categoryId. */
    PageResponse<VocabularySetResponse> listForAdmin(String keyword, Long categoryId, Pageable pageable);

    /** Admin: lấy bộ từ vựng theo id, gồm cả chưa publish & đã xoá mềm. */
    VocabularySetResponse getByIdForAdmin(Long id);

    /** Admin: khôi phục bộ từ vựng đã xoá mềm (clear revokedAt). */
    VocabularySetResponse restore(Long id);
}
