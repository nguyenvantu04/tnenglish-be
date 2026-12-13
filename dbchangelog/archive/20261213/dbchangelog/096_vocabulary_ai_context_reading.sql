/*
  096 — Bài đọc ngữ cảnh AI riêng cho Vocabulary, KHÔNG thay đổi SRS/progress.
  Chạy thủ công trên tnenglish_vocabulary sau khi sao lưu. Không có dữ liệu người dùng được seed.
  Không BREAKING: thêm bảng mới; API reading V1 giữ nguyên.
*/
USE [tnenglish_vocabulary];
GO
SET XACT_ABORT ON;
BEGIN TRAN;

-- Bảng mutex một hàng: tuần tự hoá việc đặt quota/idempotency giữa nhiều instance.
IF OBJECT_ID(N'dbo.vocabulary_context_reading_guard', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.vocabulary_context_reading_guard (
        id INT NOT NULL CONSTRAINT PK_vocabulary_context_reading_guard PRIMARY KEY,
        CONSTRAINT CK_vocabulary_context_reading_guard_id CHECK (id = 1)
    );
END;
-- Tạo hàng khoá nếu chưa có, cho phép chạy lại migration an toàn.
IF NOT EXISTS (SELECT 1 FROM dbo.vocabulary_context_reading_guard WHERE id = 1)
    INSERT INTO dbo.vocabulary_context_reading_guard(id) VALUES (1);

-- Job đồng thời là chủ sở hữu bài tập. JSON nội bộ chứa đáp án, tuyệt đối không trả trực tiếp cho FE.
-- Định danh owner lấy từ JWT đã xác minh, không nhận từ body. Mốc thời gian đều UTC.
IF OBJECT_ID(N'dbo.vocabulary_context_reading', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.vocabulary_context_reading (
        id VARCHAR(36) NOT NULL CONSTRAINT PK_vocabulary_context_reading PRIMARY KEY,
        owner_id NVARCHAR(128) NOT NULL,
        word_set_id BIGINT NOT NULL,
        request_key VARCHAR(64) NOT NULL,
        request_json NVARCHAR(MAX) NOT NULL,
        status VARCHAR(16) NOT NULL,
        failure_code VARCHAR(64) NULL,
        exercise_json NVARCHAR(MAX) NULL,
        state_json NVARCHAR(MAX) NOT NULL,
        revision BIGINT NOT NULL CONSTRAINT DF_context_reading_revision DEFAULT 0,
        created_at DATETIME2(3) NOT NULL,
        updated_at DATETIME2(3) NOT NULL,
        expires_at DATETIME2(3) NOT NULL,
        CONSTRAINT UQ_context_reading_owner_request UNIQUE (owner_id, request_key),
        CONSTRAINT CK_context_reading_status CHECK (status IN ('QUEUED','RUNNING','READY','FAILED','CANCELLED')),
        CONSTRAINT CK_context_reading_request_json CHECK (ISJSON(request_json) = 1),
        CONSTRAINT CK_context_reading_state_json CHECK (ISJSON(state_json) = 1),
        CONSTRAINT CK_context_reading_exercise_json CHECK (exercise_json IS NULL OR ISJSON(exercise_json) = 1)
    );
END;
-- Chỉ mục phục vụ tiếp tục bài theo owner/bộ từ và quota theo thời điểm tạo.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.vocabulary_context_reading') AND name = N'IX_context_reading_owner_created')
    CREATE INDEX IX_context_reading_owner_created ON dbo.vocabulary_context_reading(owner_id, created_at DESC) INCLUDE(word_set_id, status, expires_at);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.vocabulary_context_reading') AND name = N'IX_context_reading_created')
    CREATE INDEX IX_context_reading_created ON dbo.vocabulary_context_reading(created_at);
COMMIT TRAN;
GO

-- Xác minh cấu trúc và index sau khi áp dụng, không xuất nội dung/đáp án cá nhân.
SELECT TABLE_NAME, COLUMN_NAME, DATA_TYPE, IS_NULLABLE FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = N'dbo' AND TABLE_NAME IN (N'vocabulary_context_reading', N'vocabulary_context_reading_guard');
SELECT name FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.vocabulary_context_reading');
GO

/*
  Lưu trữ: ứng dụng chỉ cho truy cập trong expires_at; quản trị viên cần lên lịch xoá
  các hàng expires_at < SYSUTCDATETIME() sau chính sách backup được phê duyệt.
  Rollback: tắt VOCABULARY_CONTEXT_READING_ENABLED, dừng vocabulary-service, sao lưu riêng
  hai bảng mới (có dữ liệu bài làm). Sau khi được chủ dự án xác nhận mất dữ liệu là chấp nhận được,
  thực thi khối dưới. Không tác động bảng từ vựng/SRS hiện hữu.

  SET XACT_ABORT ON;
  BEGIN TRAN;
  IF OBJECT_ID(N'dbo.vocabulary_context_reading', N'U') IS NOT NULL
      DROP TABLE dbo.vocabulary_context_reading;
  IF OBJECT_ID(N'dbo.vocabulary_context_reading_guard', N'U') IS NOT NULL
      DROP TABLE dbo.vocabulary_context_reading_guard;
  COMMIT TRAN;
*/
