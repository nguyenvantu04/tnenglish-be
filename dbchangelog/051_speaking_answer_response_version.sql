-- ====================================================================================================
-- DATABASE CHANGELOG: 051_speaking_answer_response_version.sql
-- Mục đích: Lưu conversation_version tại lúc answer thành công để replay không trả version hiện tại của session.
--           Không sửa 040-050. Không đổi claim cũ: cột nullable.
-- Database: tnenglish_speaking.
-- Ngày: 2026-11-24
-- Additive khi áp dụng; ROLLBACK DROP COLUMN là BREAKING với source mới, cần dừng service trước.
-- ====================================================================================================
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
USE tnenglish_speaking;
GO
BEGIN TRAN;
IF OBJECT_ID(N'dbo.speaking_answer_claims', N'U') IS NULL
    THROW 51051, N'[BLOCKER] Chưa có speaking_answer_claims.', 1;
IF COL_LENGTH(N'dbo.speaking_answer_claims', N'response_version') IS NULL
    EXEC(N'ALTER TABLE dbo.speaking_answer_claims ADD response_version int NULL');
IF COL_LENGTH(N'dbo.speaking_answer_claims', N'response_version') IS NOT NULL
   AND NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_speaking_answer_response_version')
    -- Dynamic SQL để cột mới được biên dịch sau ALTER trong cùng transaction.
    EXEC(N'ALTER TABLE dbo.speaking_answer_claims WITH CHECK ADD CONSTRAINT CK_speaking_answer_response_version
        CHECK (response_version IS NULL OR response_version > 0)');
COMMIT TRAN;
GO
-- Xác minh cấu trúc và constraint đã được bật, trusted sau khi áp dụng.
SELECT name, is_nullable FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.speaking_answer_claims') AND name = N'response_version';
SELECT name,is_disabled,is_not_trusted FROM sys.check_constraints WHERE name=N'CK_speaking_answer_response_version';
GO
-- ROLLBACK BREAKING: sao lưu response_version trước nếu đã có claim; dừng source mới trước DROP.
-- USE tnenglish_speaking;
-- SET XACT_ABORT ON;
-- BEGIN TRAN;
-- IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_speaking_answer_response_version')
--     ALTER TABLE dbo.speaking_answer_claims DROP CONSTRAINT CK_speaking_answer_response_version;
-- IF COL_LENGTH(N'dbo.speaking_answer_claims', N'response_version') IS NOT NULL
--     ALTER TABLE dbo.speaking_answer_claims DROP COLUMN response_version;
-- COMMIT TRAN;
-- SELECT name FROM sys.columns WHERE object_id=OBJECT_ID(N'dbo.speaking_answer_claims') AND name=N'response_version';
