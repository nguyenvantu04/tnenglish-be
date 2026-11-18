package com.example.tnenglish.vocabularyservice.exception;

import com.example.tnenglish.common.exception.ErrorCodeContract;

/** Mã lỗi ổn định cho UI dịch. HTTP status tách khỏi tên mã. */
public enum VocabularyErrorCode implements ErrorCodeContract {
    AUTH_REQUIRED(401, "Bạn cần đăng nhập để xem nội dung này"),
    PREMIUM_REQUIRED(403, "Nội dung này yêu cầu gói Premium"),
    RESOURCE_NOT_FOUND(404, "Không tìm thấy tài nguyên"),
    ENTITLEMENT_UNAVAILABLE(503, "Không kiểm tra được quyền truy cập, vui lòng thử lại"),
    ACCOUNT_DEACTIVATED(403, "Tài khoản đã bị vô hiệu hoá"),
    ACCOUNT_NOT_FOUND(403, "Không xác minh được tài khoản"),
    INVALID_PAGE(422, "Tham số phân trang không hợp lệ"),
    MEDIA_PATH_REJECTED(400, "Đường dẫn media không hợp lệ"),
    DEPENDENCY_UNAVAILABLE(503, "Dịch vụ thống kê tạm thời không sẵn sàng"),
    WRITES_DISABLED(503, "Ghi vocabulary chưa được bật. Dữ liệu học vẫn thuộc API hiện tại."),
    MODE_NOT_AVAILABLE(422, "Chế độ này chưa được mở trên engine mới"),
    INVALID_SESSION_STATE(409, "Thao tác không hợp lệ với trạng thái phiên hiện tại"),
    IDEMPOTENCY_KEY_REUSED(409, "Khóa idempotency đã dùng với nội dung khác"),
    REVISION_CONFLICT(409, "Phiên hoặc tiến độ đã thay đổi, hãy tải lại"),
    SESSION_EXPIRED(410, "Phiên học đã hết hạn"),
    NOT_FINISHED(409, "Phiên chưa học xong"),
    INSUFFICIENT_ELIGIBLE_WORDS(422, "Không đủ từ hợp lệ để tạo phiên"),
    REQUEST_INVALID(422, "Yêu cầu không hợp lệ"),
    WORDLIST_FULL(422, "Sổ từ đã đầy, hãy xoá bớt từ đã thuộc");

    private final int status;
    private final String message;

    VocabularyErrorCode(int status, String message) {
        this.status = status;
        this.message = message;
    }

    @Override
    public int httpStatus() {
        return status;
    }

    @Override
    public String message() {
        return message;
    }

    public String domainCode() {
        return name();
    }
}
