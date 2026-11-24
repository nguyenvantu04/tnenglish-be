-- ====================================================================================================
-- DATABASE CHANGELOG: 045_speaking_outbox_processing.sql
-- Mục đích: Cho phép outbox chuyển PUBLISHED -> PROCESSING khi consumer đã claim độc quyền.
--           Không sửa 040-044. Không đổi hàng hiện có.
-- Database: tnenglish_speaking.
-- Ngày: 2026-11-24
-- ====================================================================================================
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
USE tnenglish_speaking;
GO
BEGIN TRAN;
IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_speaking_outbox_status' AND definition NOT LIKE N'%PROCESSING%')
BEGIN
    ALTER TABLE dbo.speaking_outbox DROP CONSTRAINT CK_speaking_outbox_status;
    ALTER TABLE dbo.speaking_outbox WITH CHECK ADD CONSTRAINT CK_speaking_outbox_status
        CHECK (status IN (N'PENDING', N'CLAIMED', N'PUBLISHED', N'PROCESSING', N'DEAD'));
END
COMMIT TRAN;
GO
SELECT definition FROM sys.check_constraints WHERE name = N'CK_speaking_outbox_status';
GO
-- ROLLBACK
-- USE tnenglish_speaking;
-- BEGIN TRAN;
-- IF EXISTS (SELECT 1 FROM dbo.speaking_outbox WHERE status = N'PROCESSING')
--     THROW 51047, N'Còn job PROCESSING, không rollback.', 1;
-- ALTER TABLE dbo.speaking_outbox DROP CONSTRAINT CK_speaking_outbox_status;
-- ALTER TABLE dbo.speaking_outbox WITH CHECK ADD CONSTRAINT CK_speaking_outbox_status
--     CHECK (status IN (N'PENDING', N'CLAIMED', N'PUBLISHED', N'DEAD'));
-- COMMIT TRAN;
