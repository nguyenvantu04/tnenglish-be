package com.example.tnenglish.service.impl;

import com.example.tnenglish.dto.response.DailyActivityResponse;
import com.example.tnenglish.entity.User;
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

@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
public class UserDailyActivityImplement implements UserDailyActivityService {

    static final ZoneId ZONE = ZoneId.of("Asia/Saigon");

    static final int STREAK_LOOKBACK_DAYS = 365;

    UserDailyActivityRepository activityRepository;
    UserDailyActivityMapper activityMapper;
    CurrentUserProvider currentUserProvider;

    @Override
    @Transactional
    public DailyActivityResponse recordReview(User user, boolean newlyLearned) {
        LocalDate today = LocalDate.now(ZONE);
        UserDailyActivity activity = findOrNew(user, today);

        activity.setWordsReviewed(activity.getWordsReviewed() + 1);
        if (newlyLearned) {
            activity.setNewWordsLearned(activity.getNewWordsLearned() + 1);
        }
        activity.setGoalReached(activity.getStudyMinutes() >= user.getDailyGoalMinutes());

        activity = activityRepository.save(activity);
        return activityMapper.toResponse(activity, user.getDailyGoalMinutes());
    }

    @Override
    @Transactional
    public DailyActivityResponse addStudyMinutes(int minutes) {
        User user = currentUserProvider.getCurrentUser();
        LocalDate today = LocalDate.now(ZONE);
        UserDailyActivity activity = findOrNew(user, today);

        activity.setStudyMinutes(activity.getStudyMinutes() + minutes);
        activity.setGoalReached(activity.getStudyMinutes() >= user.getDailyGoalMinutes());

        activity = activityRepository.save(activity);
        return activityMapper.toResponse(activity, user.getDailyGoalMinutes());
    }

    @Override
    @Transactional(readOnly = true)
    public DailyActivityResponse getToday() {
        User user = currentUserProvider.getCurrentUser();
        LocalDate today = LocalDate.now(ZONE);
        return activityRepository.findByUserIdAndActivityDate(user.getId(), today)
                .map(activity -> activityMapper.toResponse(activity, user.getDailyGoalMinutes()))
                .orElseGet(() -> emptyResponse(today, user.getDailyGoalMinutes()));
    }

    @Override
    @Transactional
    public DailyActivityResponse checkInToday() {
        User user = currentUserProvider.getCurrentUser();
        LocalDate today = LocalDate.now(ZONE);
        UserDailyActivity activity = activityRepository.findByUserIdAndActivityDate(user.getId(), today)
                .orElseThrow(() -> new AppException(ErrorCode.DAILY_CHECK_IN_NOT_AVAILABLE));

        if (!Boolean.TRUE.equals(activity.getGoalReached())) {
            throw new AppException(ErrorCode.DAILY_CHECK_IN_NOT_AVAILABLE);
        }
        if (Boolean.TRUE.equals(activity.getCheckedIn())) {
            throw new AppException(ErrorCode.DAILY_CHECK_IN_ALREADY_COMPLETED);
        }

        activity.setCheckedIn(true);
        activity = activityRepository.save(activity);
        return activityMapper.toResponse(activity, user.getDailyGoalMinutes());
    }

    @Override
    @Transactional(readOnly = true)
    public List<DailyActivityResponse> getHistory(LocalDate from, LocalDate to) {
        User user = currentUserProvider.getCurrentUser();
        return activityRepository
                .findByUserIdAndActivityDateBetweenOrderByActivityDateAsc(user.getId(), from, to)
                .stream()
                .map(activity -> activityMapper.toResponse(activity, user.getDailyGoalMinutes()))
                .toList();
    }

    @Override
    @Transactional(readOnly = true)
    public int getCurrentStreak() {
        User user = currentUserProvider.getCurrentUser();
        LocalDate today = LocalDate.now(ZONE);
        LocalDate from = today.minusDays(STREAK_LOOKBACK_DAYS);

        Set<LocalDate> checkedInDates = activityRepository
                .findByUserIdAndActivityDateBetweenOrderByActivityDateAsc(user.getId(), from, today)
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


    private UserDailyActivity findOrNew(User user, LocalDate date) {
        return activityRepository.findByUserIdAndActivityDate(user.getId(), date)
                .orElseGet(() -> UserDailyActivity.builder()
                        .user(user)
                        .activityDate(date)
                        .build());
    }

    private DailyActivityResponse emptyResponse(LocalDate date, Integer dailyGoalMinutes) {
        return new DailyActivityResponse(date, 0, 0, 0, false, dailyGoalMinutes, false);
    }
}
