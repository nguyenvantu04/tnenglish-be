package com.example.tnenglish.authservice.dto.request;

import com.example.tnenglish.authservice.enums.Level;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.Size;

public record UserUpdateRequest(
        @Size(min = 3, max = 100, message = "Tên người dùng từ 3 đến 100 ký tự")
        String userName,

        @Size(max = 255, message = "Đường dẫn ảnh tối đa 255 ký tự")
        String avatarUrl,

        Level level,

        @Min(value = 1, message = "Mục tiêu mỗi ngày tối thiểu 1 phút")
        @Max(value = 1440, message = "Mục tiêu mỗi ngày tối đa 1440 phút")
        Integer dailyGoalMinutes,

        @Size(max = 60, message = "Tên hiển thị tối đa 30 ký tự Unicode")
        String displayName
) {
    /** Giữ constructor cho client Java cũ; userName là alias tên hiển thị ở API hồ sơ. */
    public UserUpdateRequest(String userName, String avatarUrl, Level level, Integer dailyGoalMinutes) {
        this(userName, avatarUrl, level, dailyGoalMinutes, null);
    }
}
