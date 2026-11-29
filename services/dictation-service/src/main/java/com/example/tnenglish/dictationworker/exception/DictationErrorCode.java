package com.example.tnenglish.dictationworker.exception;

import com.example.tnenglish.common.exception.ErrorCodeContract;
import org.springframework.http.HttpStatus;

/** Mã lỗi domain dictation — giữ nguyên code số + message của api cũ. */
public enum DictationErrorCode implements ErrorCodeContract {
    DICTATION_LESSON_NOT_FOUND(10001, "Không tìm thấy bài nghe", HttpStatus.NOT_FOUND),
    DICTATION_SENTENCE_NOT_FOUND(10002, "Không tìm thấy câu nghe", HttpStatus.NOT_FOUND),
    DICTATION_INVALID_YOUTUBE_URL(10003, "YouTube URL không hợp lệ", HttpStatus.BAD_REQUEST),
    DICTATION_DOWNLOAD_FAILED(10004, "Tải audio từ YouTube thất bại", HttpStatus.INTERNAL_SERVER_ERROR),
    DICTATION_SPLIT_FAILED(10005, "Cắt audio thất bại", HttpStatus.INTERNAL_SERVER_ERROR),
    DICTATION_AUDIO_NOT_FOUND(10006, "File audio không tồn tại", HttpStatus.NOT_FOUND),
    DICTATION_PROCESS_TIMEOUT(10007, "Xử lý audio quá thời gian cho phép", HttpStatus.INTERNAL_SERVER_ERROR),
    DICTATION_LESSON_HAS_SUBMISSIONS(10009, "Bài nghe đã có học sinh làm, không thể sửa hoặc xóa vĩnh viễn", HttpStatus.CONFLICT),
    DICTATION_LESSON_PROCESSING(10010, "Bài nghe đang được xử lý, không thể sửa lúc này", HttpStatus.CONFLICT),
    DICTATION_AUDIO_UPLOAD_INVALID(10011, "Audio phải là MP3/WAV/OGG/M4A/WebM, có nội dung và không quá 20 MB", HttpStatus.BAD_REQUEST),
    DICTATION_AUDIO_UPLOAD_FAILED(10012, "Không lưu được audio, vui lòng thử lại", HttpStatus.INTERNAL_SERVER_ERROR),
    DICTATION_AUDIO_TITLE_REQUIRED(10013, "Tiêu đề audio là bắt buộc, tối đa 255 ký tự", HttpStatus.BAD_REQUEST),
    DICTATION_SENTENCE_INVALID(10014, "Mốc thời gian hoặc nội dung câu không hợp lệ (bắt đầu >= 0 và kết thúc > bắt đầu)", HttpStatus.BAD_REQUEST),
    DICTATION_PUBLISH_INCOMPLETE(10015, "Cần ít nhất 1 câu và nguồn audio/YouTube trước khi xuất bản", HttpStatus.BAD_REQUEST),
    DICTATION_SETTINGS_INVALID(10016, "Cấu hình Chính tả không hợp lệ", HttpStatus.BAD_REQUEST),
    DICTATION_SETTINGS_CONFLICT(10017, "Cấu hình đã được người khác cập nhật. Vui lòng tải lại trước khi lưu", HttpStatus.CONFLICT),
    DICTATION_THUMBNAIL_UPLOAD_INVALID(10018, "Ảnh bìa phải là PNG, JPG hoặc WebP, có nội dung và không quá 5 MB", HttpStatus.BAD_REQUEST),
    DICTATION_THUMBNAIL_UPLOAD_FAILED(10019, "Không lưu được ảnh bìa, vui lòng thử lại", HttpStatus.INTERNAL_SERVER_ERROR),
    DICTATION_LESSON_PUBLISHED(10020, "Bài nghe đang xuất bản, vui lòng gỡ xuất bản trước khi xóa", HttpStatus.CONFLICT),
    UNAUTHENTICATED(9001, "Bạn cần đăng nhập để thực hiện thao tác này", HttpStatus.UNAUTHORIZED),
    FORBIDDEN(9002, "Bạn không có quyền truy cập tài nguyên này", HttpStatus.FORBIDDEN);

    private final int code;
    private final String message;
    private final HttpStatus httpStatus;

    DictationErrorCode(int code, String message, HttpStatus httpStatus) {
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
