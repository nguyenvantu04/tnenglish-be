-- ====================================================================================================
-- DATABASE CHANGELOG: 018_fix_shadowing_attempts_audio_url_nullable.sql
-- Dự án: TnEnglish (English Learning Platform)
-- Database: Microsoft SQL Server — tnenglish_shadowing
-- Mục đích: Đồng bộ schema bảng `shadowing_attempts` với entity ShadowingAttempt, sửa 2 lỗi runtime:
--   1. `audio_url` đang NOT NULL nhưng pipeline chấm điểm CHỦ ĐỘNG set NULL sau khi xóa file
--      (ShadowingScoringService.deleteStoredAudioQuietly) → gây lỗi
--      "Cannot insert the value NULL into column 'audio_url' ... UPDATE fails" và message bị retry/DLQ.
--   2. `user_id` đang NVARCHAR(255) trong khi entity khai báo length = 36 (UUID) → mỗi lần khởi động
--      Hibernate ddl-auto=update cố chạy "alter column user_id nvarchar(36)" và thất bại vì index
--      IX_shadowing_attempts_user_sentence phụ thuộc cột này.
--   Đồng thời thu gọn các cột còn lệch độ dài so với entity (mime_type, status, scorer,
--   transcribed_text, error_message) để Hibernate không sinh DDL lặp lại mỗi lần start.
-- Bối cảnh: Phát hiện khi chạy shadowing-service (log 2026-10-30 00:34).
-- ⚠ BREAKING: `audio_url` đổi NOT NULL → NULL (không phá code, nhưng thay đổi ràng buộc schema).
-- Ngày thực hiện: 2026-10-30
-- ====================================================================================================

USE tnenglish_shadowing;
GO

SET XACT_ABORT ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    -- ------------------------------------------------------------------------------------------------
    -- BƯỚC 1: Kiểm tra an toàn — không thu nhỏ user_id nếu đang có dữ liệu dài hơn 36 ký tự.
    --   user_id là UUID (36 ký tự) khớp users.id bên auth-service.
    -- ------------------------------------------------------------------------------------------------
    IF EXISTS (SELECT 1 FROM dbo.shadowing_attempts WHERE LEN(user_id) > 36)
    BEGIN
        THROW 50001, N'[HỦY] Có user_id dài hơn 36 ký tự — không thể thu nhỏ cột. Kiểm tra dữ liệu trước.', 1;
    END

    -- ------------------------------------------------------------------------------------------------
    -- BƯỚC 2: Bỏ index phụ thuộc user_id để có thể ALTER COLUMN (sẽ tạo lại ở bước 4).
    -- ------------------------------------------------------------------------------------------------
    IF EXISTS (SELECT 1 FROM sys.indexes
               WHERE name = 'IX_shadowing_attempts_user_sentence'
                 AND object_id = OBJECT_ID('dbo.shadowing_attempts'))
    BEGIN
        DROP INDEX IX_shadowing_attempts_user_sentence ON dbo.shadowing_attempts;
        PRINT N'[INDEX] Đã drop IX_shadowing_attempts_user_sentence tạm thời.';
    END

    -- ------------------------------------------------------------------------------------------------
    -- BƯỚC 3: Đồng bộ kiểu/cột với entity ShadowingAttempt.
    --   audio_url cho phép NULL vì file bị xóa ngay sau khi chấm xong (history chỉ giữ điểm).
    -- ------------------------------------------------------------------------------------------------
    ALTER TABLE dbo.shadowing_attempts ALTER COLUMN user_id          NVARCHAR(36)   NOT NULL;
    ALTER TABLE dbo.shadowing_attempts ALTER COLUMN audio_url        NVARCHAR(500)  NULL;
    ALTER TABLE dbo.shadowing_attempts ALTER COLUMN mime_type        NVARCHAR(100)  NULL;
    ALTER TABLE dbo.shadowing_attempts ALTER COLUMN status           NVARCHAR(20)   NOT NULL;
    ALTER TABLE dbo.shadowing_attempts ALTER COLUMN scorer           NVARCHAR(20)   NULL;
    ALTER TABLE dbo.shadowing_attempts ALTER COLUMN transcribed_text NVARCHAR(2000) NULL;
    ALTER TABLE dbo.shadowing_attempts ALTER COLUMN error_message    NVARCHAR(500)  NULL;
    PRINT N'[ALTER] Đã đồng bộ cột theo entity (audio_url → NULL, user_id → 36).';

    -- ------------------------------------------------------------------------------------------------
    -- BƯỚC 4: Tạo lại index lịch sử theo (user, câu) nếu chưa có.
    -- ------------------------------------------------------------------------------------------------
    IF NOT EXISTS (SELECT 1 FROM sys.indexes
                   WHERE name = 'IX_shadowing_attempts_user_sentence'
                     AND object_id = OBJECT_ID('dbo.shadowing_attempts'))
    BEGIN
        CREATE NONCLUSTERED INDEX IX_shadowing_attempts_user_sentence
            ON dbo.shadowing_attempts (user_id, sentence_id)
            INCLUDE (created_at, status, accuracy_score);
        PRINT N'[INDEX] Đã tạo lại IX_shadowing_attempts_user_sentence.';
    END

    -- ------------------------------------------------------------------------------------------------
    -- BƯỚC 5: Dọn các attempt PENDING kẹt (file đã bị xóa / job đã DLQ) — quá 30 phút coi như thất bại.
    --   Không đụng tới attempt COMPLETED. Idempotent: chạy lại không còn dòng nào thỏa điều kiện.
    -- ------------------------------------------------------------------------------------------------
    UPDATE dbo.shadowing_attempts
    SET status        = 'FAILED',
        audio_url     = NULL,
        error_message = N'PENDING kẹt — file ghi âm không còn tồn tại (job đã retry/DLQ)',
        updated_at    = SYSUTCDATETIME()
    WHERE status = 'PENDING'
      AND created_at < DATEADD(MINUTE, -30, SYSUTCDATETIME());
    PRINT N'[DATA] Đã đánh dấu FAILED cho các attempt PENDING kẹt > 30 phút.';

    COMMIT TRANSACTION;
    PRINT N'[OK] Hoàn tất 018_fix_shadowing_attempts_audio_url_nullable.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    PRINT N'[LOI] ' + ERROR_MESSAGE();
    THROW;
END CATCH
GO

-- ====================================================================================================
-- SCRIPT XÁC MINH (VERIFICATION QUERIES)
-- ====================================================================================================

-- 6.1. audio_url phải nullable, user_id phải nvarchar(36), các cột khác đúng độ dài.
SELECT
    c.name        AS column_name,
    t.name        AS data_type,
    c.max_length  AS max_length,
    c.is_nullable AS is_nullable
FROM sys.columns c
         JOIN sys.types t ON t.user_type_id = c.user_type_id
WHERE c.object_id = OBJECT_ID('dbo.shadowing_attempts')
ORDER BY c.column_id;

-- 6.2. Index phải còn đủ 2 index thiết kế.
SELECT i.name AS index_name, i.type_desc
FROM sys.indexes i
WHERE i.object_id = OBJECT_ID('dbo.shadowing_attempts')
  AND i.name IS NOT NULL;

-- 6.3. Không còn bản PENDING nào quá 30 phút.
SELECT COUNT(*) AS pending_stuck
FROM dbo.shadowing_attempts
WHERE status = 'PENDING'
  AND created_at < DATEADD(MINUTE, -30, SYSUTCDATETIME());
GO

-- ====================================================================================================
-- ROLLBACK (chạy tay khi cần hoàn tác)
--   Lưu ý: trả audio_url về NOT NULL sẽ FAIL nếu đã có bản ghi audio_url = NULL.
-- ====================================================================================================
-- USE tnenglish_shadowing;
-- BEGIN TRANSACTION;
-- IF EXISTS (SELECT 1 FROM sys.indexes
--            WHERE name = 'IX_shadowing_attempts_user_sentence'
--              AND object_id = OBJECT_ID('dbo.shadowing_attempts'))
--     DROP INDEX IX_shadowing_attempts_user_sentence ON dbo.shadowing_attempts;
--
-- ALTER TABLE dbo.shadowing_attempts ALTER COLUMN user_id          NVARCHAR(255)  NOT NULL;
-- ALTER TABLE dbo.shadowing_attempts ALTER COLUMN audio_url        NVARCHAR(1000) NOT NULL;
-- ALTER TABLE dbo.shadowing_attempts ALTER COLUMN mime_type        NVARCHAR(200)  NULL;
-- ALTER TABLE dbo.shadowing_attempts ALTER COLUMN status           NVARCHAR(40)   NOT NULL;
-- ALTER TABLE dbo.shadowing_attempts ALTER COLUMN scorer           NVARCHAR(40)   NULL;
-- ALTER TABLE dbo.shadowing_attempts ALTER COLUMN transcribed_text NVARCHAR(4000) NULL;
-- ALTER TABLE dbo.shadowing_attempts ALTER COLUMN error_message    NVARCHAR(1000) NULL;
--
-- CREATE NONCLUSTERED INDEX IX_shadowing_attempts_user_sentence
--     ON dbo.shadowing_attempts (user_id, sentence_id)
--     INCLUDE (created_at, status, accuracy_score);
-- COMMIT TRANSACTION;
-- GO
