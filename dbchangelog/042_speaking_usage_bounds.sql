-- ====================================================================================================
-- DATABASE CHANGELOG: 042_speaking_usage_bounds.sql
-- Mục đích: Thêm cột đếm giới hạn chi phí cho phiên Speaking và trạng thái claim của outbox.
--           Additive. Không sửa 040/041, không đổi dữ liệu cũ.
-- Database: tnenglish_speaking.
-- Ngày: 2026-11-24
-- ====================================================================================================
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
GO
USE tnenglish_speaking;
GO
BEGIN TRAN;
IF OBJECT_ID(N'dbo.speaking_sessions', N'U') IS NULL
    THROW 51045, N'[BLOCKER] Chưa có speaking_sessions.', 1;
IF COL_LENGTH(N'dbo.speaking_sessions', N'provider_calls') IS NULL
    ALTER TABLE dbo.speaking_sessions ADD provider_calls int NOT NULL
        CONSTRAINT DF_speaking_sessions_provider_calls DEFAULT 0;
IF COL_LENGTH(N'dbo.speaking_outbox', N'claim_token') IS NULL
    ALTER TABLE dbo.speaking_outbox ADD claim_token uniqueidentifier NULL;
IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_speaking_outbox_status' AND definition NOT LIKE N'%CLAIMED%')
BEGIN
    ALTER TABLE dbo.speaking_outbox DROP CONSTRAINT CK_speaking_outbox_status;
    ALTER TABLE dbo.speaking_outbox WITH CHECK ADD CONSTRAINT CK_speaking_outbox_status
        CHECK (status IN (N'PENDING', N'CLAIMED', N'PUBLISHED', N'DEAD'));
END
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UQ_speaking_outbox_revision' AND object_id = OBJECT_ID(N'dbo.speaking_outbox'))
    CREATE UNIQUE INDEX UQ_speaking_outbox_revision ON dbo.speaking_outbox (session_id, transcript_revision);
COMMIT TRAN;
GO
SELECT c.name, t.name AS type_name
FROM sys.columns c JOIN sys.types t ON c.user_type_id = t.user_type_id
WHERE c.object_id = OBJECT_ID(N'dbo.speaking_sessions') AND c.name = N'provider_calls';
SELECT name FROM sys.indexes WHERE name = N'UQ_speaking_outbox_revision';
GO
-- ROLLBACK
-- USE tnenglish_speaking;
-- BEGIN TRAN;
-- DROP INDEX IF EXISTS UQ_speaking_outbox_revision ON dbo.speaking_outbox;
-- IF COL_LENGTH(N'dbo.speaking_outbox', N'claim_token') IS NOT NULL
--     ALTER TABLE dbo.speaking_outbox DROP COLUMN claim_token;
-- IF COL_LENGTH(N'dbo.speaking_sessions', N'provider_calls') IS NOT NULL
-- BEGIN
--     ALTER TABLE dbo.speaking_sessions DROP CONSTRAINT DF_speaking_sessions_provider_calls;
--     ALTER TABLE dbo.speaking_sessions DROP COLUMN provider_calls;
-- END
-- COMMIT TRAN;
