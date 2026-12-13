/*
104 — Lưu lịch sử duyệt thủ công căn âm cho Dictation và Shadowing.
Không tự duyệt, xuất bản hay cập nhật bài có sẵn. Chạy sau migration 102, trước JAR mới.
Mỗi DB giữ bảng riêng, không FK sang người dùng ở Auth; reviewer là claim userId JWT phía server.
Không FK sang bài để giữ dấu vết nếu bài bị xóa. Report token gắn chính xác báo cáo gốc,
bao gồm fingerprint nội dung/mốc, hash file, phiên bản thuật toán và thời điểm kiểm định.
report_json giữ toàn bộ báo cáo được duyệt để lịch sử vẫn đọc được sau khi kiểm định lại.
*/
SET NOCOUNT ON;
SET XACT_ABORT ON;
-- Kiểm tra schema nguồn trước khi thay đổi cả hai DB.
IF COL_LENGTH(N'tnenglish_dictation.dbo.dictation_lessons', N'audio_quality_report') IS NULL
    THROW 51000, N'Cần migration 102 cho Dictation trước migration 104.', 1;
IF COL_LENGTH(N'tnenglish_shadowing.dbo.shadowing_lessons', N'audio_quality_report') IS NULL
    THROW 51000, N'Cần migration 102 cho Shadowing trước migration 104.', 1;
BEGIN TRY
    BEGIN TRAN;
    -- Lịch sử Dictation: chỉ thêm bản ghi duyệt, vô hiệu hóa bằng revoked_at, không ghi đè ghi chú cũ.
    IF OBJECT_ID(N'tnenglish_dictation.dbo.audio_quality_reviews', N'U') IS NULL
        CREATE TABLE tnenglish_dictation.dbo.audio_quality_reviews (
            id BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
            lesson_id BIGINT NOT NULL,
            report_token VARCHAR(64) NOT NULL,
            report_json NVARCHAR(MAX) NOT NULL,
            reviewer NVARCHAR(255) NOT NULL,
            note NVARCHAR(1000) NOT NULL,
            reviewed_at DATETIME2(7) NOT NULL,
            revoked_at DATETIME2(7) NULL
        );
    -- Shadowing dùng cùng hợp đồng nhưng dữ liệu vẫn thuộc DB module của nó.
    IF OBJECT_ID(N'tnenglish_shadowing.dbo.audio_quality_reviews', N'U') IS NULL
        CREATE TABLE tnenglish_shadowing.dbo.audio_quality_reviews (
            id BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
            lesson_id BIGINT NOT NULL,
            report_token VARCHAR(64) NOT NULL,
            report_json NVARCHAR(MAX) NOT NULL,
            reviewer NVARCHAR(255) NOT NULL,
            note NVARCHAR(1000) NOT NULL,
            reviewed_at DATETIME2(7) NOT NULL,
            revoked_at DATETIME2(7) NULL
        );
    -- Một bài chỉ có tối đa một duyệt còn hiệu lực; hỗ trợ truy vấn ở cổng xuất bản.
    IF NOT EXISTS (SELECT 1 FROM tnenglish_dictation.sys.indexes WHERE name=N'UX_audio_review_active' AND object_id=OBJECT_ID(N'tnenglish_dictation.dbo.audio_quality_reviews'))
        CREATE UNIQUE INDEX UX_audio_review_active ON tnenglish_dictation.dbo.audio_quality_reviews(lesson_id) WHERE revoked_at IS NULL;
    IF NOT EXISTS (SELECT 1 FROM tnenglish_shadowing.sys.indexes WHERE name=N'UX_audio_review_active' AND object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.audio_quality_reviews'))
        CREATE UNIQUE INDEX UX_audio_review_active ON tnenglish_shadowing.dbo.audio_quality_reviews(lesson_id) WHERE revoked_at IS NULL;
    COMMIT TRAN;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    THROW;
END CATCH;
-- Xác minh bảng, cột và số bản ghi; lần đầu số lượng phải bằng 0, không có bài tự được duyệt.
SELECT N'Dictation' AS module_name, COUNT_BIG(*) AS review_count FROM tnenglish_dictation.dbo.audio_quality_reviews;
SELECT N'Shadowing' AS module_name, COUNT_BIG(*) AS review_count FROM tnenglish_shadowing.dbo.audio_quality_reviews;
SELECT N'Dictation' AS module_name, COLUMN_NAME, DATA_TYPE, IS_NULLABLE FROM tnenglish_dictation.INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=N'dbo' AND TABLE_NAME=N'audio_quality_reviews';
SELECT N'Shadowing' AS module_name, COLUMN_NAME, DATA_TYPE, IS_NULLABLE FROM tnenglish_shadowing.INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=N'dbo' AND TABLE_NAME=N'audio_quality_reviews';
/*
ROLLBACK — BREAKING với tính năng duyệt mới:
1. Dừng hai service, sao lưu/export đầy đủ hai bảng audio_quality_reviews (Unicode).
2. Khôi phục JAR cũ và FE cũ trước khi xóa bảng. Bài đã xuất bản giữ nguyên trạng thái;
   JAR cũ sẽ chặn tái xuất bản các bài chỉ đạt nhờ duyệt thủ công. Không sửa dữ liệu bài.
3. Chỉ khi đã xác nhận bản sao lưu, chạy khối sau. Không phục hồi toàn DB đè tiến độ.
SET XACT_ABORT ON;
BEGIN TRAN;
-- Xóa riêng lịch sử tính năng 104; không tác động báo cáo tự động hoặc transcript/mốc.
IF OBJECT_ID(N'tnenglish_dictation.dbo.audio_quality_reviews',N'U') IS NOT NULL
    DROP TABLE tnenglish_dictation.dbo.audio_quality_reviews;
IF OBJECT_ID(N'tnenglish_shadowing.dbo.audio_quality_reviews',N'U') IS NOT NULL
    DROP TABLE tnenglish_shadowing.dbo.audio_quality_reviews;
COMMIT TRAN;
-- Xác minh rollback: hai object phải NULL.
SELECT OBJECT_ID(N'tnenglish_dictation.dbo.audio_quality_reviews',N'U') AS dictation_reviews,
       OBJECT_ID(N'tnenglish_shadowing.dbo.audio_quality_reviews',N'U') AS shadowing_reviews;
*/
