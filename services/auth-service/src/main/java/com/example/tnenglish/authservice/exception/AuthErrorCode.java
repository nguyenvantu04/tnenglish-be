package com.example.tnenglish.authservice.exception;

import com.example.tnenglish.common.exception.ErrorCodeContract;
import org.springframework.http.HttpStatus;

/**
 * Mã lỗi identity — giữ NGUYÊN code số + message của api cũ để FE không phải sửa
 * logic xử lý lỗi (FE đang check code 1001, 1004...).
 */
public enum AuthErrorCode implements ErrorCodeContract {
    USER_ALREADY_EXISTS(1001, "Người dùng đã tồn tại", HttpStatus.CONFLICT),
    TOO_MANY_ATTEMPTS(1017, "Bạn thử quá nhiều lần. Vui lòng đợi một lát rồi thử lại.", HttpStatus.TOO_MANY_REQUESTS),
    INVALID_DISPLAY_NAME(1018, "Tên hiển thị cần 2–30 ký tự, không chứa email hoặc ký tự điều khiển", HttpStatus.BAD_REQUEST),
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
    UNAUTHENTICATED(9001, "Bạn cần đăng nhập để thực hiện thao tác này", HttpStatus.UNAUTHORIZED),
    FORBIDDEN(9002, "Bạn không có quyền truy cập tài nguyên này", HttpStatus.FORBIDDEN);

    private final int code;
    private final String message;
    private final HttpStatus httpStatus;

    AuthErrorCode(int code, String message, HttpStatus httpStatus) {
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

    public int getCode() {
        return code;
    }
}
