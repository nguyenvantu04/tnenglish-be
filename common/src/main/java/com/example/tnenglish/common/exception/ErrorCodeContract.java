package com.example.tnenglish.common.exception;

/** Hợp đồng mã lỗi dùng chung: mọi service hiện thực enum riêng theo interface này. */
public interface ErrorCodeContract {

    /** HTTP status trả về client (200-599). */
    int httpStatus();

    /** Message hiển thị cho người dùng cuối. */
    String message();
}
