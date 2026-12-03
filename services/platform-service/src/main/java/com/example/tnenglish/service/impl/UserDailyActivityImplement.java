package com.example.tnenglish.service.impl;

import com.example.tnenglish.client.AuthApiClient;
import com.example.tnenglish.dto.response.DailyActivityResponse;
import com.example.tnenglish.dto.response.InternalUserSummaryView;
import com.example.tnenglish.entity.UserDailyActivity;
import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.exception.AppException;
import com.example.tnenglish.mapper.UserDailyActivityMapper;
import com.example.tnenglish.repository.UserDailyActivityRepository;
import com.example.tnenglish.service.interfaces.UserDailyActivityService;
import com.example.tnenglish.util.CurrentUserProvider;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.ZoneId;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.stream.Collectors;

/**
 * Hoạt động hàng ngày — sau tách auth: chỉ còn userId thuần; dailyGoalMinutes
 * (thuộc profile user bên auth-service) lấy qua AuthApiClient (cache 30s).
 */
@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
public class UserDailyActivityImplement implements UserDailyActivityService {

    static final ZoneId ZONE = ZoneId.of("Asia/Saigon");
    static final int DEFAULT_DAILY_GOAL_MINUTES = 15;
    static final int STREAK_LOOKBACK_DAYS = 365;

    UserDailyActivityRepository activityRepository;
    UserDailyActivityMapper activityMapper;
    CurrentUserProvider currentUserProvider;
    AuthApiClient authApiClient;

    @Override
    @Transactional
    public DailyActivityResponse recordReview(String userId, boolean newlyLearned) {
        LocalDate today = LocalDate.now(ZONE);
        int goalMinutes = dailyGoalOf(userId);
        UserDailyActivity activity = findOrNew(userId, today);

        activity.setWordsReviewed(activity.getWordsReviewed() + 1);
        if (newlyLearned) {
            activity.setNewWordsLearned(activity.getNewWordsLearned() + 1);
        }
        activity.setGoalReached(activity.getStudyMinutes() >= goalMinutes);

        activity = activityRepository.save(activity);
        return activityMapper.toResponse(activity, goalMinutes);
    }

    @Override
    @Transactional
    public DailyActivityResponse addStudyMinutes(int minutes) {
        String userId = currentUserProvider.getCurrentUserId();
        int goalMinutes = dailyGoalOf(userId);
        LocalDate today = LocalDate.now(ZONE);
        UserDailyActivity activity = findOrNew(userId, today);

        activity.setStudyMinutes(activity.getStudyMinutes() + minutes);
        activity.setGoalReached(activity.getStudyMinutes() >= goalMinutes);

        activity = activityRepository.save(activity);
        return activityMapper.toResponse(activity, goalMinutes);
    }

    @Override
    @Transactional(readOnly = true)
    public DailyActivityResponse getToday() {
        String userId = currentUserProvider.getCurrentUserId();
        int goalMinutes = dailyGoalOf(userId);
        LocalDate today = LocalDate.now(ZONE);
        return activityRepository.findByUserIdAndActivityDate(userId, today)
                .map(activity -> activityMapper.toResponse(activity, goalMinutes))
                .orElseGet(() -> emptyResponse(today, goalMinutes));
    }

    @Override
    @Transactional
    public DailyActivityResponse checkInToday() {
        String userId = currentUserProvider.getCurrentUserId();
        int goalMinutes = dailyGoalOf(userId);
        LocalDate today = LocalDate.now(ZONE);
        UserDailyActivity activity = activityRepository.findByUserIdAndActivityDate(userId, today)
                .orElseThrow(() -> new AppException(ErrorCode.DAILY_CHECK_IN_NOT_AVAILABLE));

        if (!Boolean.TRUE.equals(activity.getGoalReached())) {
            throw new AppException(ErrorCode.DAILY_CHECK_IN_NOT_AVAILABLE);
        }
        if (Boolean.TRUE.equals(activity.getCheckedIn())) {
            throw new AppException(ErrorCode.DAILY_CHECK_IN_ALREADY_COMPLETED);
        }

        activity.setCheckedIn(true);
        activity = activityRepository.save(activity);
        return activityMapper.toResponse(activity, goalMinutes);
    }

    @Override
    @Transactional(readOnly = true)
    public List<DailyActivityResponse> getHistory(LocalDate from, LocalDate to) {
        String userId = currentUserProvider.getCurrentUserId();
        int goalMinutes = dailyGoalOf(userId);
        return activityRepository
                .findByUserIdAndActivityDateBetweenOrderByActivityDateAsc(userId, from, to)
                .stream()
                .map(activity -> activityMapper.toResponse(activity, goalMinutes))
                .toList();
    }

    @Override
    @Transactional(readOnly = true)
    public int getCurrentStreak() {
        String userId = currentUserProvider.getCurrentUserId();
        LocalDate today = LocalDate.now(ZONE);
        LocalDate from = today.minusDays(STREAK_LOOKBACK_DAYS);

        Set<LocalDate> checkedInDates = activityRepository
                .findByUserIdAndActivityDateBetweenOrderByActivityDateAsc(userId, from, today)
                .stream()
                .filter(UserDailyActivity::getCheckedIn)
                .map(UserDailyActivity::getActivityDate)
                .collect(Collectors.toCollection(HashSet::new));

        LocalDate cursor = checkedInDates.contains(today) ? today : today.minusDays(1);
        int streak = 0;
        while (checkedInDates.contains(cursor)) {
            streak++;
            cursor = cursor.minusDays(1);
        }
        return streak;
    }

    private int dailyGoalOf(String userId) {
        InternalUserSummaryView summary = authApiClient.getSummary(userId);
        if (summary == null || summary.dailyGoalMinutes() == null) {
            return DEFAULT_DAILY_GOAL_MINUTES;
        }
        return summary.dailyGoalMinutes();
    }

    private UserDailyActivity findOrNew(String userId, LocalDate date) {
        return activityRepository.findByUserIdAndActivityDate(userId, date)
                .orElseGet(() -> UserDailyActivity.builder()
                        .userId(userId)
                        .activityDate(date)
                        .build());
    }

    private DailyActivityResponse emptyResponse(LocalDate date, Integer dailyGoalMinutes) {
        return new DailyActivityResponse(date, 0, 0, 0, false, dailyGoalMinutes, false);
    }
}
