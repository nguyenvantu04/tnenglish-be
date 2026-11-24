-- ====================================================================================================
-- DATABASE CHANGELOG: 043_speaking_outbox_rollback_note.sql
-- Mục đích: Bổ sung rollback còn thiếu của 042. 042 đã chạy và đã đổi CK_speaking_outbox_status
--           thành PENDING/CLAIMED/PUBLISHED/DEAD, nhưng phần rollback của 042 không tạo lại CHECK cũ.
--           File này không đổi schema nếu constraint hiện tại đã đúng. Không sửa file 042.
-- Database: tnenglish_speaking.
-- Ngày: 2026-11-24
-- ====================================================================================================
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
USE tnenglish_speaking;
GO
-- Xác minh trạng thái hiện tại. Không ALTER nếu đã có CLAIMED.
SELECT name, definition
FROM sys.check_constraints
WHERE name = N'CK_speaking_outbox_status';
GO
-- ROLLBACK ĐẦY ĐỦ, chỉ chạy khi không còn hàng CLAIMED:
-- USE tnenglish_speaking;
-- BEGIN TRAN;
-- IF EXISTS (SELECT 1 FROM dbo.speaking_outbox WHERE status = N'CLAIMED')
--     THROW 51046, N'Còn job CLAIMED, không rollback.', 1;
-- IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_speaking_outbox_status')
--     ALTER TABLE dbo.speaking_outbox DROP CONSTRAINT CK_speaking_outbox_status;
-- ALTER TABLE dbo.speaking_outbox WITH CHECK ADD CONSTRAINT CK_speaking_outbox_status
--     CHECK (status IN (N'PENDING', N'PUBLISHED', N'DEAD'));
-- DROP INDEX IF EXISTS UQ_speaking_outbox_revision ON dbo.speaking_outbox;
-- IF COL_LENGTH(N'dbo.speaking_outbox', N'claim_token') IS NOT NULL
--     ALTER TABLE dbo.speaking_outbox DROP COLUMN claim_token;
-- IF COL_LENGTH(N'dbo.speaking_sessions', N'provider_calls') IS NOT NULL
-- BEGIN
--     ALTER TABLE dbo.speaking_sessions DROP CONSTRAINT DF_speaking_sessions_provider_calls;
--     ALTER TABLE dbo.speaking_sessions DROP COLUMN provider_calls;
-- END
-- COMMIT TRAN;
