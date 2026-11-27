package com.example.tnenglish.speakingservice;

import com.example.tnenglish.common.exception.ErrorCodeContract;

public enum SpeakingErrorCode implements ErrorCodeContract {
    UNAUTHENTICATED(401, "Chưa đăng nhập"),
    FORBIDDEN(403, "Không có quyền truy cập"),
    SPEAKING_SESSION_NOT_FOUND(404, "Không tìm thấy phiên luyện nói"),
    SCENARIO_NOT_FOUND(404, "Không tìm thấy tình huống"),
    SESSION_NOT_STARTABLE(409, "Phiên không thể bắt đầu"),
    SESSION_EXPIRED(409, "Phiên đã hết hạn"),
    SESSION_ACTIVE_ELSEWHERE(409, "Bạn đang có một phiên luyện nói khác"),
    MODE_MISMATCH(409, "Chế độ phiên không khớp"),
    QUOTA_EXCEEDED(429, "Đã hết hạn mức luyện nói"),
    AUTH_UNAVAILABLE(503, "Không kiểm tra được quyền tài khoản"),
    PROVIDER_UNAVAILABLE(503, "Nhà cung cấp chưa sẵn sàng"),
    FEATURE_DISABLED(403, "Tính năng đang tắt"),
    CONSENT_REQUIRED(422, "Cần xác nhận 18+ và đồng ý xử lý dữ liệu"),
    CONFLICT(409, "Yêu cầu xung đột với trạng thái hiện tại"),
    REVISION_CONFLICT(409, "Bản nháp đã thay đổi; tải lại trước khi lưu hoặc xuất bản"),
    EVENT_CONFLICT(409, "Sự kiện bị trùng mã nhưng khác nội dung"),
    RESUME_UNAVAILABLE(409, "Không thể tiếp tục kết nối realtime"),
    ANSWER_OUT_OF_SEQUENCE(409, "Câu trả lời không khớp phiên bản hội thoại"),
    TURN_PROCESSING(409, "Lượt này đang được xử lý"),
    INSUFFICIENT_EVIDENCE(422, "Chưa đủ dữ liệu để tổng kết chi tiết"),
    REPORT_FAILED(502, "Không tạo được báo cáo"),
    REQUEST_INVALID(400, "Dữ liệu không hợp lệ"),
    PAYLOAD_TOO_LARGE(413, "Dữ liệu quá lớn");

    private final int httpStatus;
    private final String message;

    SpeakingErrorCode(int httpStatus, String message) {
        this.httpStatus = httpStatus;
        this.message = message;
    }

    @Override public int httpStatus() { return httpStatus; }
    @Override public String message() { return message; }
}
