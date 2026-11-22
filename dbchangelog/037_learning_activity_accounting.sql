-- 037: Tách số giây client đã xử lý khỏi số giây thực sự được ghi công.
-- Bổ sung sau 036; không sửa bảng/cột cũ hoặc chuyển đổi dữ liệu lịch sử.
USE tnenglish;
SET XACT_ABORT ON;
BEGIN TRAN;
IF OBJECT_ID(N'dbo.learning_activity_cursors', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.learning_activity_cursors (
        receipt_id uniqueidentifier NOT NULL PRIMARY KEY,
        processed_seconds int NOT NULL,
        last_report_at datetime2 NOT NULL,
        CONSTRAINT ck_learning_cursor_seconds CHECK (processed_seconds BETWEEN 0 AND 14400),
        CONSTRAINT fk_learning_cursor_receipt FOREIGN KEY(receipt_id) REFERENCES dbo.learning_active_sessions(id)
    );
END;
IF OBJECT_ID(N'dbo.learning_activity_windows', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.learning_activity_windows (
        user_id nvarchar(36) NOT NULL,
        activity_date date NOT NULL,
        accounted_through datetime2 NOT NULL,
        CONSTRAINT pk_learning_activity_windows PRIMARY KEY(user_id, activity_date)
    );
END;
-- Kiểm tra cấu trúc, dừng transaction nếu tên bảng đã được dùng sai mục đích.
IF (SELECT COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID(N'dbo.learning_activity_cursors')) <> 3
 OR COL_LENGTH(N'dbo.learning_activity_cursors',N'processed_seconds') <> 4
 OR COL_LENGTH(N'dbo.learning_activity_cursors',N'last_report_at') IS NULL
 OR (SELECT COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID(N'dbo.learning_activity_windows')) <> 3
 OR COL_LENGTH(N'dbo.learning_activity_windows',N'user_id') <> 72
 OR COL_LENGTH(N'dbo.learning_activity_windows',N'accounted_through') IS NULL
    THROW 50037, N'Cấu trúc bộ đếm thời gian không khớp; dừng để rà soát.', 1;
COMMIT TRAN;
-- Xác minh metadata, không ghi/chỉnh thời gian học của người dùng.
SELECT OBJECT_NAME(object_id) AS table_name,name,TYPE_NAME(user_type_id) AS data_type
FROM sys.columns WHERE object_id IN (OBJECT_ID(N'dbo.learning_activity_cursors'),OBJECT_ID(N'dbo.learning_activity_windows'));
-- Rollback chỉ sau khi dừng mọi API mới, sao lưu dữ liệu và được chủ dự án cho phép:
-- BEGIN TRAN;
-- DROP TABLE IF EXISTS dbo.learning_activity_cursors;
-- DROP TABLE IF EXISTS dbo.learning_activity_windows;
-- COMMIT TRAN;
