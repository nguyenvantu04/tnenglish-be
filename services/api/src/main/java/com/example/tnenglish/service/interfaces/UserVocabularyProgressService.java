package com.example.tnenglish.service.interfaces;

import com.example.tnenglish.dto.request.ReviewRequest;
import com.example.tnenglish.dto.response.DueWordResponse;
import com.example.tnenglish.dto.response.ProgressStatsResponse;
import com.example.tnenglish.dto.response.UserVocabularyProgressResponse;
import com.example.tnenglish.dto.response.WordSetProgressStatsResponse;
import com.example.tnenglish.dto.response.PageResponse;
import org.springframework.data.domain.Pageable;

import java.util.List;

public interface UserVocabularyProgressService {

    UserVocabularyProgressResponse review(Long vocabularyId, ReviewRequest request);

    PageResponse<DueWordResponse> getDueWords(Pageable pageable);

    ProgressStatsResponse getStats();

    WordSetProgressStatsResponse getStatsByWordSet(Long wordSetId);

    PageResponse<DueWordResponse> getDueWordsByWordSet(Long wordSetId, Pageable pageable);

    List<UserVocabularyProgressResponse> getProgressByWordSet(Long wordSetId);
}
