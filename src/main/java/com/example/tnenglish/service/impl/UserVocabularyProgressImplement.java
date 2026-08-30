package com.example.tnenglish.service.impl;

import com.example.tnenglish.dto.request.ReviewRequest;
import com.example.tnenglish.dto.response.DueWordResponse;
import com.example.tnenglish.dto.response.PageResponse;
import com.example.tnenglish.dto.response.ProgressStatsResponse;
import com.example.tnenglish.dto.response.UserVocabularyProgressResponse;
import com.example.tnenglish.dto.response.WordSetProgressStatsResponse;
import com.example.tnenglish.entity.User;
import com.example.tnenglish.entity.UserVocabularyProgress;
import com.example.tnenglish.entity.Vocabulary;
import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.enums.VocabularyStatus;
import com.example.tnenglish.exception.AppException;
import com.example.tnenglish.mapper.UserVocabularyProgressMapper;
import com.example.tnenglish.repository.UserVocabularyProgressRepository;
import com.example.tnenglish.repository.VocabularyRepository;
import com.example.tnenglish.service.interfaces.UserDailyActivityService;
import com.example.tnenglish.service.interfaces.UserVocabularyProgressService;
import com.example.tnenglish.util.CurrentUserProvider;
import com.example.tnenglish.util.Sm2Calculator;
import com.example.tnenglish.util.Sm2Calculator.Sm2Result;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.util.List;

@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
public class UserVocabularyProgressImplement implements UserVocabularyProgressService {

    static final int MASTERED_INTERVAL_DAYS = 21;
    static final ZoneId REVIEW_DAY_ZONE = ZoneId.of("Asia/Ho_Chi_Minh");

    UserVocabularyProgressRepository progressRepository;
    VocabularyRepository vocabularyRepository;
    UserVocabularyProgressMapper progressMapper;
    UserDailyActivityService userDailyActivityService;
    CurrentUserProvider currentUserProvider;
    Sm2Calculator sm2Calculator;
    VocabularyAccessService vocabularyAccessService;

    @Override
    @Transactional
    public UserVocabularyProgressResponse review(Long vocabularyId, ReviewRequest request) {
        User user = currentUserProvider.getCurrentUser();
        Vocabulary vocabulary = vocabularyRepository.findByIdAndRevokedAtIsNull(vocabularyId)
                .orElseThrow(() -> new AppException(ErrorCode.VOCABULARY_NOT_FOUND));
        vocabularyAccessService.assertCanAccessVocabulary(vocabulary);

        UserVocabularyProgress progress = progressRepository
                .findByUserIdAndVocabularyId(user.getId(), vocabularyId)
                .orElseGet(() -> UserVocabularyProgress.builder()
                        .user(user)
                        .vocabulary(vocabulary)
                        .build());

        boolean newlyLearned = progress.getStatus() == VocabularyStatus.NEW;

        int quality = request.quality().getValue();
        Sm2Result result = sm2Calculator.compute(
                progress.getEaseFactor(),
                progress.getIntervalDays(),
                progress.getRepetitions(),
                quality);

        Instant now = Instant.now();
        progress.setEaseFactor(result.easeFactor());
        progress.setIntervalDays(result.intervalDays());
        progress.setRepetitions(result.repetitions());
        progress.setStatus(resolveStatus(quality, result));
        progress.setLastReviewedAt(now);
        progress.setNextReviewAt(now.plus(result.intervalDays(), ChronoUnit.DAYS));
        if (quality >= 3) {
            progress.setTotalCorrect(progress.getTotalCorrect() + 1);
        } else {
            progress.setTotalIncorrect(progress.getTotalIncorrect() + 1);
        }

        progress = progressRepository.save(progress);

        userDailyActivityService.recordReview(user, newlyLearned);

        return progressMapper.toProgressResponse(progress);
    }

    @Override
    @Transactional(readOnly = true)
    public PageResponse<DueWordResponse> getDueWords(Pageable pageable) {
        String userId = currentUserProvider.getCurrentUserId();
        Page<UserVocabularyProgress> page = progressRepository.findDueVisible(
                userId,
                todayReviewCutoff(),
                vocabularyAccessService.currentUserHasPremiumAccess(),
                pageOnly(pageable));
        return PageResponse.of(page.map(progressMapper::toDueWordResponse));
    }

    @Override
    @Transactional(readOnly = true)
    public ProgressStatsResponse getStats() {
        String userId = currentUserProvider.getCurrentUserId();
        boolean hasPremiumAccess = vocabularyAccessService.currentUserHasPremiumAccess();

        long wordsLearned = progressRepository.countByUserIdAndStatusNotVisible(
                userId,
                VocabularyStatus.NEW.name(),
                hasPremiumAccess);
        long mastered = progressRepository.countByUserIdAndStatusVisible(
                userId,
                VocabularyStatus.MASTERED.name(),
                hasPremiumAccess);
        long dueToday = progressRepository.countDueVisible(userId, todayReviewCutoff(), hasPremiumAccess);
        return new ProgressStatsResponse(wordsLearned, dueToday, mastered);
    }

    @Override
    @Transactional(readOnly = true)
    public WordSetProgressStatsResponse getStatsByWordSet(Long wordSetId) {
        String userId = currentUserProvider.getCurrentUserId();
        vocabularyAccessService.assertCanAccessWordSetId(wordSetId);

        long totalWords = vocabularyRepository.countByWordSetIdAndRevokedAtIsNull(wordSetId);
        long mastered = progressRepository.countByUserIdAndWordSetIdAndStatus(
                userId, wordSetId, VocabularyStatus.MASTERED.name());
        long learning = progressRepository.countByUserIdAndWordSetIdAndStatusIn(
                userId, wordSetId, List.of(VocabularyStatus.LEARNING.name(), VocabularyStatus.REVIEWING.name()));
        long dueToday = progressRepository.countDueByWordSet(userId, wordSetId, todayReviewCutoff());
        long newCount = Math.max(0, totalWords - mastered - learning);

        return new WordSetProgressStatsResponse(totalWords, mastered, learning, newCount, dueToday);
    }

    @Override
    @Transactional(readOnly = true)
    public PageResponse<DueWordResponse> getDueWordsByWordSet(Long wordSetId, Pageable pageable) {
        String userId = currentUserProvider.getCurrentUserId();
        vocabularyAccessService.assertCanAccessWordSetId(wordSetId);
        Page<UserVocabularyProgress> page =
                progressRepository.findDueByWordSet(userId, wordSetId, todayReviewCutoff(), pageOnly(pageable));
        return PageResponse.of(page.map(progressMapper::toDueWordResponse));
    }

    @Override
    @Transactional(readOnly = true)
    public List<UserVocabularyProgressResponse> getProgressByWordSet(Long wordSetId) {
        String userId = currentUserProvider.getCurrentUserId();
        vocabularyAccessService.assertCanAccessWordSetId(wordSetId);
        return progressRepository.findAllByUserIdAndWordSetId(userId, wordSetId).stream()
                .map(progressMapper::toProgressResponse)
                .toList();
    }

    private Pageable pageOnly(Pageable pageable) {
        if (pageable.isUnpaged()) {
            return Pageable.unpaged();
        }
        return PageRequest.of(pageable.getPageNumber(), pageable.getPageSize());
    }

    private Instant todayReviewCutoff() {
        return LocalDate.now(REVIEW_DAY_ZONE)
                .plusDays(1)
                .atStartOfDay(REVIEW_DAY_ZONE)
                .toInstant();
    }

    private VocabularyStatus resolveStatus(int quality, Sm2Result result) {
        if (quality < 3) {
            return VocabularyStatus.LEARNING;
        }
        if (result.intervalDays() >= MASTERED_INTERVAL_DAYS) {
            return VocabularyStatus.MASTERED;
        }
        if (result.repetitions() >= 2) {
            return VocabularyStatus.REVIEWING;
        }
        return VocabularyStatus.LEARNING;
    }
}
