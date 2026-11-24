-- ====================================================================================================
-- DATABASE CHANGELOG: 047_speaking_answer_claims.sql
-- Mục đích: Lưu claim của một lượt trả lời với hash, token và hạn lease.
--           Process chết sau hạn lease không khóa hội thoại vĩnh viễn.
--           Không sửa 040-046. Không đổi lượt đã lưu.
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
IF OBJECT_ID(N'dbo.speaking_answer_claims', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.speaking_answer_claims (
        id uniqueidentifier NOT NULL CONSTRAINT PK_speaking_answer_claims PRIMARY KEY,
        session_id uniqueidentifier NOT NULL,
        request_key nvarchar(80) NOT NULL,
        body_hash nvarchar(64) NOT NULL,
        status nvarchar(20) NOT NULL,
        claim_token uniqueidentifier NOT NULL,
        lease_until datetime2 NOT NULL,
        user_turn_id uniqueidentifier NULL,
        assistant_turn_id uniqueidentifier NULL,
        created_at datetime2 NOT NULL,
        CONSTRAINT FK_speaking_answer_claims_session FOREIGN KEY (session_id) REFERENCES dbo.speaking_sessions(id),
        CONSTRAINT CK_speaking_answer_claims_status CHECK (status IN (N'PROCESSING', N'SUCCEEDED', N'FAILED'))
    );
    CREATE UNIQUE INDEX UQ_speaking_answer_claims_key ON dbo.speaking_answer_claims (session_id, request_key);
END
COMMIT TRAN;
GO
SELECT name FROM sys.tables WHERE name = N'speaking_answer_claims';
GO
-- ROLLBACK
-- USE tnenglish_speaking;
-- DROP TABLE IF EXISTS dbo.speaking_answer_claims;
