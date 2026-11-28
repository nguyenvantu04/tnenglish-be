-- ============================================================================
-- 080_align_dictation_results_user_id_nvarchar36.sql
-- Mục đích:
--   Chuẩn hoá cột dbo.dictation_results.user_id từ NVARCHAR(255) về
--   NVARCHAR(36) NOT NULL để khớp với entity DictationResult (@Column length=36)
--   và đồng bộ với dbo.dictation_lessons.created_by (NVARCHAR(36)), chấm dứt
--   cảnh báo CommandAcceptanceException ("The index 'IX_dictation_results_user_id'
--   is dependent on column 'user_id'") khi Hibernate ddl-auto: update khởi động.
--   Đồng thời gộp 2 index trùng trên cột user_id thành 1 index chuẩn
--   idx_dictation_results_user_id (khớp annotation @Table của entity).
-- Tương thích ngược: KHÔNG BREAKING (có chốt chặn kiểm tra mọi giá trị hiện có
--   đều <= 36 ký tự UUID trước khi ALTER COLUMN).
-- Database áp dụng: tnenglish_dictation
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

USE tnenglish_dictation;

IF DB_NAME() <> N'tnenglish_dictation'
    THROW 51080, N'Script phải chạy trong cơ sở dữ liệu tnenglish_dictation.', 1;

IF OBJECT_ID(N'dbo.dictation_results', N'U') IS NULL
    THROW 51080, N'Thiếu bảng dbo.dictation_results.', 1;

-- Chốt chặn an toàn: tuyệt đối không cắt dữ liệu nếu có dòng nào dài hơn 36 ký tự
IF EXISTS (SELECT 1 FROM dbo.dictation_results WHERE LEN(user_id) > 36)
    THROW 51080, N'Tồn tại user_id dài hơn 36 ký tự trong dbo.dictation_results; hủy migration.', 1;

BEGIN TRY
    BEGIN TRAN;

    IF EXISTS (
        SELECT 1
        FROM sys.columns c
        JOIN sys.types t ON c.user_type_id = t.user_type_id
        WHERE c.object_id = OBJECT_ID(N'dbo.dictation_results')
          AND c.name = N'user_id'
          AND (t.name <> N'nvarchar' OR c.max_length <> 72)
    )
    BEGIN
        -- Gỡ các index phụ thuộc cột user_id trước khi ALTER COLUMN
        IF EXISTS (
            SELECT 1 FROM sys.indexes
            WHERE object_id = OBJECT_ID(N'dbo.dictation_results')
              AND name = N'IX_dictation_results_user_id'
        )
            DROP INDEX IX_dictation_results_user_id ON dbo.dictation_results;

        IF EXISTS (
            SELECT 1 FROM sys.indexes
            WHERE object_id = OBJECT_ID(N'dbo.dictation_results')
              AND name = N'idx_dictation_results_user_id'
        )
            DROP INDEX idx_dictation_results_user_id ON dbo.dictation_results;

        -- Chuẩn hoá về NVARCHAR(36) NOT NULL khớp entity JPA
        ALTER TABLE dbo.dictation_results
            ALTER COLUMN user_id NVARCHAR(36) NOT NULL;

        -- Tạo lại đúng 1 index khớp @Index(name = "idx_dictation_results_user_id")
        CREATE INDEX idx_dictation_results_user_id
            ON dbo.dictation_results (user_id);
    END;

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
SELECT
    c.name       AS column_name,
    t.name       AS data_type,
    c.max_length AS max_bytes,
    c.is_nullable
FROM sys.columns c
JOIN sys.types t ON c.user_type_id = t.user_type_id
WHERE c.object_id = OBJECT_ID(N'dbo.dictation_results')
  AND c.name = N'user_id';

SELECT i.name AS index_name, col.name AS column_name
FROM sys.indexes i
JOIN sys.index_columns ic ON i.object_id = ic.object_id AND i.index_id = ic.index_id
JOIN sys.columns col ON col.object_id = ic.object_id AND col.column_id = ic.column_id
WHERE i.object_id = OBJECT_ID(N'dbo.dictation_results')
  AND col.name = N'user_id';

-- ============================================================================
-- ROLLBACK SCRIPT (Hoàn tác về NVARCHAR(255) nếu cần)
-- ============================================================================
/*
USE tnenglish_dictation;
SET XACT_ABORT ON;
BEGIN TRAN;
IF EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.dictation_results') AND name = N'idx_dictation_results_user_id')
    DROP INDEX idx_dictation_results_user_id ON dbo.dictation_results;
ALTER TABLE dbo.dictation_results ALTER COLUMN user_id NVARCHAR(255) NOT NULL;
CREATE INDEX idx_dictation_results_user_id ON dbo.dictation_results (user_id);
CREATE INDEX IX_dictation_results_user_id ON dbo.dictation_results (user_id);
COMMIT TRAN;
*/
