/*
  104 — Trợ giảng AI sau khi nộp bài Reading (không thay đổi chấm điểm).
  Chạy trên DB riêng của reading-service sau 091. Sao lưu DB trước triển khai.
  Không chứa khóa provider: cấu hình qua READING_AI_* ở môi trường dịch vụ.
  Không BREAKING: chỉ thêm bảng mới, không sửa bài đọc/đáp án/lượt làm.
*/
SET NOCOUNT ON;
SET XACT_ABORT ON;

-- Kiểm tra tiền điều kiện để tránh tạo schema trên nhầm DB hoặc thiếu Reading.
IF OBJECT_ID(N'dbo.reading_attempt_results',N'U') IS NULL
    THROW 51000, N'Cần áp dụng schema Reading 091 trước migration 104.', 1;

BEGIN TRAN;
-- Lưu giải thích theo câu của đúng lượt đã nộp, ngôn ngữ và phiên bản prompt.
-- Lease ngăn gọi trùng; payload chỉ được dùng khi READY và chưa hết hạn.
IF OBJECT_ID(N'dbo.reading_ai_explanations',N'U') IS NULL
BEGIN
    CREATE TABLE dbo.reading_ai_explanations (
        attempt_id uniqueidentifier NOT NULL,
        slot_id varchar(100) NOT NULL,
        language varchar(2) NOT NULL,
        prompt_version int NOT NULL,
        state varchar(10) NOT NULL,
        lease_id uniqueidentifier NOT NULL,
        lease_until datetime2 NOT NULL,
        payload_json nvarchar(max) NULL,
        expires_at datetime2 NULL,
        feedback varchar(10) NULL,
        updated_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT pk_reading_ai_explanations PRIMARY KEY(attempt_id,slot_id,language,prompt_version),
        CONSTRAINT fk_reading_ai_result FOREIGN KEY(attempt_id,slot_id)
            REFERENCES dbo.reading_attempt_results(attempt_id,slot_id),
        CONSTRAINT ck_reading_ai_language CHECK(language IN('vi','en')),
        CONSTRAINT ck_reading_ai_state CHECK(state IN('PENDING','READY','FAILED')),
        CONSTRAINT ck_reading_ai_payload CHECK(payload_json IS NULL OR ISJSON(payload_json)=1),
        CONSTRAINT ck_reading_ai_ready CHECK(state<>'READY' OR (payload_json IS NOT NULL AND expires_at IS NOT NULL)),
        CONSTRAINT ck_reading_ai_feedback CHECK(feedback IS NULL OR feedback IN('HELPFUL','UNCLEAR'))
    );
END;

-- Nhật ký lượt gọi provider dùng chung giữa các instance để giới hạn chi phí.
-- Không lưu bài đọc, câu trả lời, thông tin tài khoản hay nội dung provider ở bảng này.
IF OBJECT_ID(N'dbo.reading_ai_usage',N'U') IS NULL
BEGIN
    CREATE TABLE dbo.reading_ai_usage (
        id uniqueidentifier NOT NULL CONSTRAINT pk_reading_ai_usage PRIMARY KEY,
        user_id nvarchar(36) NOT NULL,
        created_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME()
    );
END;

-- Tăng tốc đếm lượt theo người dùng/ngày và toàn hệ thống/giờ; cleanup giữ tối thiểu 7 ngày.
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.reading_ai_usage') AND name=N'ix_reading_ai_usage_user')
    CREATE INDEX ix_reading_ai_usage_user ON dbo.reading_ai_usage(user_id,created_at);
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.reading_ai_usage') AND name=N'ix_reading_ai_usage_time')
    CREATE INDEX ix_reading_ai_usage_time ON dbo.reading_ai_usage(created_at);
COMMIT TRAN;

-- Xác minh bảng, khóa và chỉ mục ngay sau khi áp dụng; không in nội dung học viên.
SELECT name FROM sys.tables WHERE name IN(N'reading_ai_explanations',N'reading_ai_usage');
SELECT name,is_disabled FROM sys.foreign_keys WHERE name=N'fk_reading_ai_result';
SELECT name,is_unique FROM sys.indexes WHERE object_id IN(OBJECT_ID(N'dbo.reading_ai_explanations'),OBJECT_ID(N'dbo.reading_ai_usage')) AND name IS NOT NULL;

/* ROLLBACK — dừng/tắt READING_AI_ENABLED và dừng request đang chạy trước khi thao tác.
   Sao lưu hai bảng mới nếu cần giữ giải thích/feedback/nhật ký quota.
   Chỉ xóa dữ liệu AI phụ trợ; điểm số và kết quả Reading không bị ảnh hưởng.
SET XACT_ABORT ON;
BEGIN TRAN;
-- Xóa cache trước để giải phóng khóa ngoại tới kết quả lượt làm.
IF OBJECT_ID(N'dbo.reading_ai_explanations',N'U') IS NOT NULL DROP TABLE dbo.reading_ai_explanations;
-- Xóa nhật ký quota sau khi không còn instance AI hoạt động.
IF OBJECT_ID(N'dbo.reading_ai_usage',N'U') IS NOT NULL DROP TABLE dbo.reading_ai_usage;
COMMIT TRAN;
-- Xác minh rollback đã gỡ hai bảng AI, giữ nguyên bảng kết quả gốc.
SELECT OBJECT_ID(N'dbo.reading_ai_explanations') AS ai_cache, OBJECT_ID(N'dbo.reading_ai_usage') AS ai_usage,
       OBJECT_ID(N'dbo.reading_attempt_results') AS preserved_results;
*/
