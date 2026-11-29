package com.example.tnenglish.dictationworker.service.interfaces;

import com.example.tnenglish.dictationworker.dto.request.DictationLessonAutoCreateRequest;
import com.example.tnenglish.dictationworker.dto.request.DictationLessonManualCreateRequest;
import com.example.tnenglish.dictationworker.dto.request.DictationLessonUpdateRequest;
import com.example.tnenglish.dictationworker.dto.request.DictationSubmitRequest;
import com.example.tnenglish.dictationworker.dto.response.DictationLessonResponse;
import com.example.tnenglish.dictationworker.dto.response.DictationSubmitResponse;
import com.example.tnenglish.dictationworker.dto.response.PageResponse;
import com.example.tnenglish.dictationworker.dto.response.RelatedDictationLessonResponse;
import com.example.tnenglish.dictationworker.dto.response.ShadowingSentenceDetailResponse;
import com.example.tnenglish.dictationworker.enums.DictationStatus;
import org.springframework.data.domain.Pageable;

import java.util.List;

public interface DictationService {


    DictationLessonResponse update(Long id, DictationLessonUpdateRequest request);

    void delete(Long id);

    DictationLessonResponse updateStatus(Long id, DictationStatus status);

    DictationLessonResponse createFromSubtitles(DictationLessonAutoCreateRequest request);

    DictationLessonResponse createFromAudio(org.springframework.web.multipart.MultipartFile file, String title,
            com.example.tnenglish.dictationworker.enums.Level level, Long categoryId);

    DictationLessonResponse createManual(DictationLessonManualCreateRequest request);

    DictationLessonResponse uploadManualLessonAudio(Long id, org.springframework.web.multipart.MultipartFile file);

    DictationLessonResponse uploadLessonThumbnail(Long id, org.springframework.web.multipart.MultipartFile file);

    DictationLessonResponse clearLessonThumbnail(Long id);

    java.util.Map<String, Object> uploadManualSentenceAudio(Long id, org.springframework.web.multipart.MultipartFile file);

    PageResponse<DictationLessonResponse> listForAdmin(Pageable pageable);

    DictationLessonResponse getByIdForAdmin(Long id);


    PageResponse<DictationLessonResponse> list(Pageable pageable);

    DictationLessonResponse getById(Long id);

    DictationSubmitResponse submitSentence(Long sentenceId, DictationSubmitRequest request);

    /**
     * Đặt lại tiến độ: xóa sạch kết quả dictation_results của user hiện tại cho bài học này.
     */
    void resetProgress(Long lessonId);

    /**
     * Các bài khác CÙNG CHỦ ĐỀ đã publish (tối đa 12) — cho tab "Gợi ý bài học".
     * Trả rỗng nếu bài chưa gán chủ đề.
     */
    List<RelatedDictationLessonResponse> getRelatedLessons(Long lessonId);

    /**
     * Chi tiết một câu kèm transcript + trạng thái bài học — cho microservice
     * shadowing-service lấy đề bài khi người dùng submit bản ghi.
     */
    ShadowingSentenceDetailResponse getSentenceForShadowing(Long sentenceId);

    /**
     * Bài học PUBLISHED kèm ĐẦY ĐỦ transcript + mốc thời gian từng từ của mọi câu
     * (không ẩn như dictation) — trang practice shadowing cần thấy chữ để đọc theo.
     */
    DictationLessonResponse getShadowingContent(Long lessonId);
}
