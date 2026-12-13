-- ============================================================================
-- 078_align_dictation_settings_datetimeoffset.sql
-- Mục đích:
--   Đồng bộ kiểu cột thời gian updated_at (bảng dictation_runtime_settings) và
--   created_at (bảng dictation_settings_audit) từ DATETIME2(6) sang
--   DATETIMEOFFSET(6) để khớp hoàn toàn với Hibernate 6 SQLServerDialect cho
--   java.time.Instant, chấm dứt cảnh báo CommandAcceptanceException khi
--   Hibernate ddl-auto: update chạy lúc khởi động dictation-service.
-- Tương thích ngược: KHÔNG BREAKING (giữ nguyên dữ liệu hiện có, chỉ bổ sung
--   offset UTC +00:00 và khôi phục lại DEFAULT constraint).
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
    THROW 51078, N'Script phải chạy trong cơ sở dữ liệu tnenglish_dictation.', 1;

BEGIN TRY
    BEGIN TRAN;

    -- ------------------------------------------------------------------------
    -- 1. Chuyển dictation_runtime_settings.updated_at sang DATETIMEOFFSET(6)
    -- ------------------------------------------------------------------------
    IF OBJECT_ID(N'dbo.dictation_runtime_settings', N'U') IS NOT NULL
       AND EXISTS (
            SELECT 1
            FROM sys.columns c
            JOIN sys.types t ON c.user_type_id = t.user_type_id
            WHERE c.object_id = OBJECT_ID(N'dbo.dictation_runtime_settings')
              AND c.name = N'updated_at'
              AND t.name <> N'datetimeoffset'
       )
    BEGIN
        DECLARE @dfRuntime NVARCHAR(256);
        SELECT @dfRuntime = dc.name
        FROM sys.default_constraints dc
        JOIN sys.columns c ON dc.parent_object_id = c.object_id AND dc.parent_column_id = c.column_id
        WHERE dc.parent_object_id = OBJECT_ID(N'dbo.dictation_runtime_settings')
          AND c.name = N'updated_at';

        IF @dfRuntime IS NOT NULL
            EXEC(N'ALTER TABLE dbo.dictation_runtime_settings DROP CONSTRAINT [' + @dfRuntime + N'];');

        ALTER TABLE dbo.dictation_runtime_settings
            ALTER COLUMN updated_at DATETIMEOFFSET(6) NOT NULL;

        ALTER TABLE dbo.dictation_runtime_settings
            ADD CONSTRAINT DF_dictation_runtime_settings_updated_at DEFAULT SYSUTCDATETIME() FOR updated_at;
    END;

    -- ------------------------------------------------------------------------
    -- 2. Chuyển dictation_settings_audit.created_at sang DATETIMEOFFSET(6)
    -- ------------------------------------------------------------------------
    IF OBJECT_ID(N'dbo.dictation_settings_audit', N'U') IS NOT NULL
       AND EXISTS (
            SELECT 1
            FROM sys.columns c
            JOIN sys.types t ON c.user_type_id = t.user_type_id
            WHERE c.object_id = OBJECT_ID(N'dbo.dictation_settings_audit')
              AND c.name = N'created_at'
              AND t.name <> N'datetimeoffset'
       )
    BEGIN
        DECLARE @dfAudit NVARCHAR(256);
        SELECT @dfAudit = dc.name
        FROM sys.default_constraints dc
        JOIN sys.columns c ON dc.parent_object_id = c.object_id AND dc.parent_column_id = c.column_id
        WHERE dc.parent_object_id = OBJECT_ID(N'dbo.dictation_settings_audit')
          AND c.name = N'created_at';

        IF @dfAudit IS NOT NULL
            EXEC(N'ALTER TABLE dbo.dictation_settings_audit DROP CONSTRAINT [' + @dfAudit + N'];');

        -- Bỏ index phụ thuộc cột created_at trước khi ALTER COLUMN, rồi tạo lại ngay sau đó
        IF EXISTS (
            SELECT 1 FROM sys.indexes
            WHERE object_id = OBJECT_ID(N'dbo.dictation_settings_audit')
              AND name = N'IX_dictation_settings_audit_created_at'
        )
            DROP INDEX IX_dictation_settings_audit_created_at ON dbo.dictation_settings_audit;

        ALTER TABLE dbo.dictation_settings_audit
            ALTER COLUMN created_at DATETIMEOFFSET(6) NOT NULL;

        ALTER TABLE dbo.dictation_settings_audit
            ADD CONSTRAINT DF_dictation_settings_audit_created_at DEFAULT SYSUTCDATETIME() FOR created_at;

        CREATE INDEX IX_dictation_settings_audit_created_at
            ON dbo.dictation_settings_audit (created_at DESC);
    END;

    COMMIT TRAN;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRAN;
    THROW;
END CATCH;

-- ============================================================================
-- VERIFICATION QUERIES (Xác minh kiểu cột và DEFAULT constraint sau khi chạy)
-- ============================================================================
SELECT
    OBJECT_NAME(c.object_id) AS table_name,
    c.name                   AS column_name,
    t.name                   AS data_type,
    c.scale,
    c.is_nullable
FROM sys.columns c
JOIN sys.types t ON c.user_type_id = t.user_type_id
WHERE c.object_id IN (
    OBJECT_ID(N'dbo.dictation_runtime_settings'),
    OBJECT_ID(N'dbo.dictation_settings_audit')
)
  AND c.name IN (N'updated_at', N'created_at');

-- ============================================================================
-- ROLLBACK SCRIPT (Hoàn tác về DATETIME2(6) nếu cần)
-- ============================================================================
/*
USE tnenglish_dictation;
SET XACT_ABORT ON;
BEGIN TRAN;
ALTER TABLE dbo.dictation_runtime_settings DROP CONSTRAINT DF_dictation_runtime_settings_updated_at;
ALTER TABLE dbo.dictation_runtime_settings ALTER COLUMN updated_at DATETIME2(6) NOT NULL;
ALTER TABLE dbo.dictation_runtime_settings ADD CONSTRAINT DF_dictation_runtime_settings_updated_at DEFAULT SYSUTCDATETIME() FOR updated_at;

DROP INDEX IX_dictation_settings_audit_created_at ON dbo.dictation_settings_audit;
ALTER TABLE dbo.dictation_settings_audit DROP CONSTRAINT DF_dictation_settings_audit_created_at;
ALTER TABLE dbo.dictation_settings_audit ALTER COLUMN created_at DATETIME2(6) NOT NULL;
ALTER TABLE dbo.dictation_settings_audit ADD CONSTRAINT DF_dictation_settings_audit_created_at DEFAULT SYSUTCDATETIME() FOR created_at;
CREATE INDEX IX_dictation_settings_audit_created_at ON dbo.dictation_settings_audit (created_at DESC);
COMMIT TRAN;
*/
