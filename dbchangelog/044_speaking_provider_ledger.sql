-- ====================================================================================================
-- DATABASE CHANGELOG: 044_speaking_provider_ledger.sql
-- Mục đích: Sổ đếm chi phí tách khỏi speaking_sessions để không đụng row_version khi gọi provider.
--           Không sửa 040-043. Không đổi dữ liệu phiên hiện có.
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
IF OBJECT_ID(N'dbo.speaking_provider_ledger', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.speaking_provider_ledger (
        session_id uniqueidentifier NOT NULL CONSTRAINT PK_speaking_provider_ledger PRIMARY KEY,
        calls int NOT NULL CONSTRAINT DF_speaking_provider_ledger_calls DEFAULT 0,
        CONSTRAINT FK_speaking_provider_ledger_session FOREIGN KEY (session_id) REFERENCES dbo.speaking_sessions(id),
        CONSTRAINT CK_speaking_provider_ledger_calls CHECK (calls BETWEEN 0 AND 12)
    );
END
COMMIT TRAN;
GO
SELECT name FROM sys.tables WHERE name = N'speaking_provider_ledger';
GO
-- ROLLBACK
-- USE tnenglish_speaking;
-- DROP TABLE IF EXISTS dbo.speaking_provider_ledger;
