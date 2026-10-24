package com.example.tnenglish.service.interfaces;

import com.example.tnenglish.dto.request.DictationLessonAutoCreateRequest;
import com.example.tnenglish.dto.request.DictationLessonUpdateRequest;
import com.example.tnenglish.dto.request.DictationSubmitRequest;
import com.example.tnenglish.dto.response.DictationLessonResponse;
import com.example.tnenglish.dto.response.DictationSubmitResponse;
import com.example.tnenglish.dto.response.PageResponse;
import com.example.tnenglish.dto.response.RelatedDictationLessonResponse;
import com.example.tnenglish.enums.DictationStatus;
import org.springframework.data.domain.Pageable;

import java.util.List;

public interface DictationService {


    DictationLessonResponse update(Long id, DictationLessonUpdateRequest request);

    void delete(Long id);

    DictationLessonResponse updateStatus(Long id, DictationStatus status);

    DictationLessonResponse createFromSubtitles(DictationLessonAutoCreateRequest request);

    PageResponse<DictationLessonResponse> listForAdmin(Pageable pageable);

    DictationLessonResponse getByIdForAdmin(Long id);


    PageResponse<DictationLessonResponse> list(Pageable pageable);

    DictationLessonResponse getById(Long id);

    DictationSubmitResponse submitSentence(Long sentenceId, DictationSubmitRequest request);

    /**
     * Các bài khác CÙNG CHỦ ĐỀ đã publish (tối đa 12) — cho tab "Gợi ý bài học".
     * Trả rỗng nếu bài chưa gán chủ đề.
     */
    List<RelatedDictationLessonResponse> getRelatedLessons(Long lessonId);
}
