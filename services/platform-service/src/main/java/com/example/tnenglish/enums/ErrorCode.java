package com.example.tnenglish.enums;

import lombok.Getter;
import org.springframework.http.HttpStatus;

@Getter
public enum ErrorCode implements com.example.tnenglish.common.exception.ErrorCodeContract {
    USER_ALREADY_EXISTS(1001, "Nguời dùng đã tồn tại", HttpStatus.CONFLICT),
    INVALID_CREDENTIALS(1003, "Thông tin tài khoản hoặc mật khẩu không chính xác", HttpStatus.UNAUTHORIZED),
    INVALID_TOKEN(1004, "Token không hợp lệ", HttpStatus.BAD_REQUEST),
    USER_NOT_FOUND(1005, "Không tìm thấy người dùng", HttpStatus.NOT_FOUND),
    UNSUPPORTED_OAUTH2_PROVIDER(1006, "Unsupported OAuth2 provider", HttpStatus.BAD_REQUEST),
    USER_NAME_ALREADY_EXISTS(1007, "Tên người dùng đã tồn tại", HttpStatus.CONFLICT),
    INVALID_CURRENT_PASSWORD(1008, "Mật khẩu hiện tại không chính xác", HttpStatus.BAD_REQUEST),
    NEW_PASSWORD_SAME_AS_OLD(1009, "Mật khẩu mới không được trùng mật khẩu hiện tại", HttpStatus.BAD_REQUEST),
    PASSWORD_NOT_SET(1010, "Tài khoản này chưa thiết lập mật khẩu", HttpStatus.BAD_REQUEST),
    CANNOT_DEACTIVATE_SELF(1011, "Bạn không thể tự vô hiệu hoá tài khoản của chính mình", HttpStatus.FORBIDDEN),
    USER_DEACTIVATED(1012, "Tài khoản này đã bị vô hiệu hoá", HttpStatus.FORBIDDEN),
    USER_NOT_DEACTIVATED(1013, "Tài khoản này chưa bị vô hiệu hoá", HttpStatus.BAD_REQUEST),
    CANNOT_CHANGE_OWN_ROLE(1014, "Bạn không thể thay đổi vai trò của chính mình", HttpStatus.FORBIDDEN),
    OAUTH2_EMAIL_NOT_VERIFIED(1015, "Tài khoản Google chưa xác thực email", HttpStatus.UNAUTHORIZED),
    OAUTH2_EMAIL_CONFLICT(1016, "Email đã được đăng ký bằng mật khẩu hoặc nhà cung cấp khác", HttpStatus.CONFLICT),
    CATEGORY_NOT_FOUND(2001, "Không tìm thấy chủ đề", HttpStatus.NOT_FOUND),
    CATEGORY_ALREADY_EXISTS(2002, "Chủ đề đã tồn tại", HttpStatus.CONFLICT),
    DAILY_CHECK_IN_NOT_AVAILABLE(6002, "Bạn cần đạt mục tiêu học hôm nay trước khi điểm danh", HttpStatus.BAD_REQUEST),
    DAILY_CHECK_IN_ALREADY_COMPLETED(6003, "Bạn đã điểm danh hôm nay rồi", HttpStatus.CONFLICT),
    FILE_EMPTY(8001, "File không được để trống", HttpStatus.BAD_REQUEST),
    FILE_TYPE_NOT_ALLOWED(8002, "Loại file không được hỗ trợ", HttpStatus.BAD_REQUEST),
    FILE_TOO_LARGE(8003, "File vượt quá kích thước cho phép", HttpStatus.BAD_REQUEST),
    FILE_UPLOAD_FAILED(8004, "Lưu file thất bại", HttpStatus.INTERNAL_SERVER_ERROR),
    UNAUTHENTICATED(9001, "Bạn cần đăng nhập để thực hiện thao tác này", HttpStatus.UNAUTHORIZED),
    FORBIDDEN(9002, "Bạn không có quyền truy cập tài nguyên này", HttpStatus.FORBIDDEN),
    PREMIUM_PAYMENT_CONFIG_MISSING(11001, "Cấu hình thanh toán Premium chưa đầy đủ", HttpStatus.INTERNAL_SERVER_ERROR),
    PREMIUM_PACKAGE_PRICE_INVALID(11002, "Giá gói Premium chưa hợp lệ", HttpStatus.INTERNAL_SERVER_ERROR),
    PREMIUM_PAYMENT_CREATE_FAILED(11003, "Không thể tạo thanh toán PayOS", HttpStatus.BAD_GATEWAY),
    REPORT_GENERATION_FAILED(12001, "Tạo báo cáo thất bại", HttpStatus.INTERNAL_SERVER_ERROR)
    ;
    private final int code;
    private final String message;
    private final HttpStatus httpStatus;

    ErrorCode(int code, String message, HttpStatus httpStatus) {
        this.code = code;
        this.message = message;
        this.httpStatus = httpStatus;
    }



    @Override
    public int httpStatus() {
        return httpStatus.value();
    }

    @Override
    public String message() {
        return message;
    }
}
