package com.example.tnenglish.mapper;

import com.example.tnenglish.dto.response.DailyActivityResponse;
import com.example.tnenglish.entity.UserDailyActivity;
import org.mapstruct.Mapper;
import org.mapstruct.Mapping;

/**
 * Map UserDailyActivity -> response. dailyGoalMinutes lấy từ User (truyền vào như tham số phụ).
 */
@Mapper(componentModel = "spring")
public interface UserDailyActivityMapper {

    @Mapping(source = "dailyGoalMinutes", target = "dailyGoalMinutes")
    DailyActivityResponse toResponse(UserDailyActivity activity, Integer dailyGoalMinutes);
}
