package com.example.tnenglish.service.interfaces;

import com.example.tnenglish.dto.response.DailyActivityResponse;

import java.time.LocalDate;
import java.util.List;

public interface UserDailyActivityService {


    DailyActivityResponse recordReview(String userId, boolean newlyLearned);

    DailyActivityResponse addStudyMinutes(int minutes);

    DailyActivityResponse getToday();

    DailyActivityResponse checkInToday();

    List<DailyActivityResponse> getHistory(LocalDate from, LocalDate to);

    int getCurrentStreak();
}
