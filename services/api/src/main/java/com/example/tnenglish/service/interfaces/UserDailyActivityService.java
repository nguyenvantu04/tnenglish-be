package com.example.tnenglish.service.interfaces;

import com.example.tnenglish.dto.response.DailyActivityResponse;
import com.example.tnenglish.entity.User;

import java.time.LocalDate;
import java.util.List;

public interface UserDailyActivityService {


    DailyActivityResponse recordReview(User user, boolean newlyLearned);

    DailyActivityResponse addStudyMinutes(int minutes);

    DailyActivityResponse getToday();

    DailyActivityResponse checkInToday();

    List<DailyActivityResponse> getHistory(LocalDate from, LocalDate to);

    int getCurrentStreak();
}
