package com.example.tnenglish.service.interfaces;

import com.example.tnenglish.dto.request.WordSetCreateRequest;
import com.example.tnenglish.dto.request.WordSetUpdateRequest;
import com.example.tnenglish.dto.response.WordSetResponse;
import com.example.tnenglish.dto.response.PageResponse;
import org.springframework.data.domain.Pageable;

public interface WordSetService {

    WordSetResponse create(WordSetCreateRequest request);

    WordSetResponse update(Long id, WordSetUpdateRequest request);

    WordSetResponse getById(Long id);

    /** Liệt kê WordSet (unit), bắt buộc lọc theo vocabularySetId của 1 bộ từ vựng. */
    PageResponse<WordSetResponse> list(Long vocabularySetId, Pageable pageable);

    void delete(Long id);

    /* ===================== Admin reads (gồm cả bản ghi đã xoá mềm) ===================== */

    /** Admin: liệt kê unit theo bộ, gồm cả đã xoá mềm. */
    PageResponse<WordSetResponse> listForAdmin(Long vocabularySetId, Pageable pageable);

    /** Admin: lấy unit theo id, gồm cả đã xoá mềm. */
    WordSetResponse getByIdForAdmin(Long id);

    /** Admin: khôi phục unit đã xoá mềm (clear revokedAt). */
    WordSetResponse restore(Long id);
}
