package com.example.tnenglish.listening.exception;

import com.example.tnenglish.common.exception.ErrorCodeContract;

/** Mã lỗi nội bộ của shadowing-service — hiện thực hợp đồng dùng chung ErrorCodeContract. */
public enum ShadowingErrorCode implements ErrorCodeContract {
    UNAUTHENTICATED(401, "Chưa đăng nhập"),
    FORBIDDEN(403, "Không có quyền truy cập"),
    RECORDING_FILE_INVALID(400, "File ghi âm trống hoặc định dạng không được hỗ trợ"),
    RECORDING_TOO_LONG(400, "Bản ghi quá dài"),
    DAILY_LIMIT_REACHED(429, "Bạn đã đạt giới hạn số lần ghi âm trong ngày"),
    SENTENCE_NOT_FOUND(404, "Không tìm thấy câu để luyện"),
    LESSON_NOT_PUBLISHED(404, "Bài học chưa được publish"),
    ATTEMPT_NOT_FOUND(404, "Không tìm thấy bản ghi"),
    API_DICTATION_UNAVAILABLE(502, "Không lấy được dữ liệu bài học từ api"),
    INVALID_SCORER(400, "Công nghệ chấm không hợp lệ"),
    PREMIUM_REQUIRED(403, "Azure chỉ dành cho tài khoản Premium"),
    AUTH_UNAVAILABLE(503, "Không kiểm tra được quyền Premium, vui lòng thử lại"),
    USAGE_UNAVAILABLE(503, "Chưa xác nhận được lượt sử dụng, vui lòng thử lại"),
    INTERNAL_ERROR(500, "Lỗi hệ thống, vui lòng thử lại sau");

    private final int httpStatus;
    private final String message;

    ShadowingErrorCode(int httpStatus, String message) {
        this.httpStatus = httpStatus;
        this.message = message;
    }

    @Override
    public int httpStatus() {
        return httpStatus;
    }

    @Override
    public String message() {
        return message;
    }
}
