-- 036: API service sở hữu nhật ký thời gian học chủ động, không lưu transcript hoặc câu trả lời.
-- Chỉ áp dụng sau khi được chủ dự án duyệt; KHÔNG chạy tự động khi khởi động.
USE tnenglish;
SET XACT_ABORT ON;
-- Nếu bảng đã tồn tại, xác nhận đủ cột và kiểu dữ liệu trước khi chạm vào index.
IF OBJECT_ID(N'dbo.learning_active_sessions', N'U') IS NOT NULL
BEGIN
    IF (SELECT COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID(N'dbo.learning_active_sessions')) <> 8
       OR COL_LENGTH(N'dbo.learning_active_sessions', N'user_id') <> 72
       OR COL_LENGTH(N'dbo.learning_active_sessions', N'content_ref') <> 128
       OR NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID(N'dbo.learning_active_sessions') AND name=N'id' AND TYPE_NAME(user_type_id)=N'uniqueidentifier')
       OR NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID(N'dbo.learning_active_sessions') AND name=N'active_seconds' AND TYPE_NAME(user_type_id)=N'int')
        THROW 50036, N'Bảng learning_active_sessions đã tồn tại nhưng không khớp; dừng để rà soát thủ công.', 1;
END;
BEGIN TRAN;
-- Mỗi phiên đo có ID do server cấp; tổng giây tăng đơn điệu để retry không cộng trùng.
IF OBJECT_ID(N'dbo.learning_active_sessions', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.learning_active_sessions (
        id uniqueidentifier NOT NULL PRIMARY KEY,
        user_id nvarchar(36) NOT NULL,
        skill varchar(16) NOT NULL,
        content_ref nvarchar(64) NOT NULL,
        activity_date date NOT NULL,
        active_seconds int NOT NULL CONSTRAINT df_learning_active_seconds DEFAULT 0,
        created_at datetime2 NOT NULL,
        updated_at datetime2 NOT NULL,
        CONSTRAINT ck_learning_active_seconds CHECK (active_seconds BETWEEN 0 AND 14400),
        CONSTRAINT ck_learning_active_skill CHECK (skill IN ('DICTATION','SHADOWING','VOCABULARY'))
    );
END;
-- Không purge tự động: mỗi phiên chỉ có một hàng nhỏ, tối đa 4 giờ chủ động.
-- Ước tính dưới 1 KB/phiên gồm index; lưu lịch sử lâu dài để thống kê chính xác.
-- Index theo người học và ngày cho phép tính tuần mà không quét toàn bộ lịch sử.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_learning_active_user_day' AND object_id = OBJECT_ID(N'dbo.learning_active_sessions'))
    CREATE INDEX ix_learning_active_user_day ON dbo.learning_active_sessions(user_id, activity_date) INCLUDE(active_seconds);
COMMIT TRAN;
-- Xác minh bảng và index sau khi áp dụng.
SELECT name, TYPE_NAME(user_type_id) AS data_type, max_length FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.learning_active_sessions');
SELECT name FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.learning_active_sessions');
-- Rollback có mất nhật ký của tính năng mới: dừng API preview trước, sao lưu bảng nếu có dữ liệu cần giữ.
-- BEGIN TRAN;
-- IF OBJECT_ID(N'dbo.learning_active_sessions', N'U') IS NOT NULL DROP TABLE dbo.learning_active_sessions;
-- COMMIT TRAN;
