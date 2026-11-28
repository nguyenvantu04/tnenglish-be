-- ============================================================================
-- 079_shadowing_auto_import_status.sql
-- Mục đích:
--   Mở rộng bảng dbo.shadowing_lessons trong DB tnenglish_shadowing để hỗ trợ
--   luồng tự động import bài Shadowing từ URL YouTube hoặc tải file Audio qua
--   thư viện dùng chung tnenglish-media-core (Whisper + Wav2Vec2 + Silero VAD):
--     1. Mở rộng constraint CK_shadowing_lesson_status cho phép thêm 2 trạng thái
--        PROCESSING (đang xử lý nền) và FAILED (xử lý thất bại).
--     2. Thêm cột error_message NVARCHAR(500) NULL để lưu lý do lỗi rõ ràng
--        cho quản trị viên khi import thất bại.
-- Tương thích ngược: KHÔNG BREAKING (không sửa dữ liệu hiện có, không chạm
--   bảng shadowing_sentences hay shadowing_attempts).
-- Database áp dụng: tnenglish_shadowing
-- ============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
SET NUMERIC_ROUNDABORT OFF;

USE tnenglish_shadowing;

IF DB_NAME() <> N'tnenglish_shadowing'
    THROW 51079, N'Script phải chạy trong cơ sở dữ liệu tnenglish_shadowing.', 1;

IF OBJECT_ID(N'dbo.shadowing_lessons', N'U') IS NULL
    THROW 51079, N'Thiếu bảng dbo.shadowing_lessons (cần áp dụng 066 trước).', 1;

BEGIN TRY
    BEGIN TRAN;

    -- 1. Thêm cột error_message nếu chưa có
    IF COL_LENGTH(N'dbo.shadowing_lessons', N'error_message') IS NULL
    BEGIN
        ALTER TABLE dbo.shadowing_lessons
            ADD error_message NVARCHAR(500) NULL;
    END;

    -- 2. Mở rộng CHECK constraint trạng thái thêm PROCESSING và FAILED
    IF EXISTS (
        SELECT 1
        FROM sys.check_constraints
        WHERE parent_object_id = OBJECT_ID(N'dbo.shadowing_lessons')
          AND name = N'CK_shadowing_lesson_status'
    )
    BEGIN
        ALTER TABLE dbo.shadowing_lessons
            DROP CONSTRAINT CK_shadowing_lesson_status;
    END;

    ALTER TABLE dbo.shadowing_lessons
        ADD CONSTRAINT CK_shadowing_lesson_status
        CHECK (status IN (N'DRAFT', N'PUBLISHED', N'ARCHIVED', N'PROCESSING', N'FAILED'));

    COMMIT TRAN;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRAN;
    THROW;
END CATCH;

-- ============================================================================
-- VERIFICATION QUERIES
-- ============================================================================
SELECT name, definition
FROM sys.check_constraints
WHERE parent_object_id = OBJECT_ID(N'dbo.shadowing_lessons')
  AND name = N'CK_shadowing_lesson_status';

SELECT c.name, t.name AS data_type, c.max_length, c.is_nullable
FROM sys.columns c
JOIN sys.types t ON c.user_type_id = t.user_type_id
WHERE c.object_id = OBJECT_ID(N'dbo.shadowing_lessons')
  AND c.name = N'error_message';

SELECT status, COUNT_BIG(*) AS lessons
FROM dbo.shadowing_lessons
GROUP BY status;

-- ============================================================================
-- ROLLBACK SCRIPT (Chỉ chạy khi không còn bài ở trạng thái PROCESSING/FAILED)
-- ============================================================================
/*
USE tnenglish_shadowing;
SET XACT_ABORT ON;
IF EXISTS (SELECT 1 FROM dbo.shadowing_lessons WHERE status IN (N'PROCESSING', N'FAILED'))
    THROW 51079, N'Còn bài PROCESSING/FAILED; chuyển về DRAFT/ARCHIVED trước khi rollback.', 1;
BEGIN TRAN;
ALTER TABLE dbo.shadowing_lessons DROP CONSTRAINT CK_shadowing_lesson_status;
ALTER TABLE dbo.shadowing_lessons ADD CONSTRAINT CK_shadowing_lesson_status
    CHECK (status IN (N'DRAFT', N'PUBLISHED', N'ARCHIVED'));
IF COL_LENGTH(N'dbo.shadowing_lessons', N'error_message') IS NOT NULL
    ALTER TABLE dbo.shadowing_lessons DROP COLUMN error_message;
COMMIT TRAN;
*/
