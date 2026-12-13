-- ====================================================================================================
-- DATABASE CHANGELOG: 046_speaking_outbox_done.sql
-- Mục đích: Thêm trạng thái DONE để job báo cáo kết thúc và không bị scheduler nhặt lại.
--           Không sửa 040-045. Không đổi hàng hiện có.
-- Database: tnenglish_speaking.
-- Ngày: 2026-11-24
-- ====================================================================================================
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
USE tnenglish_speaking;
GO
BEGIN TRAN;
IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_speaking_outbox_status' AND definition NOT LIKE N'%DONE%')
BEGIN
    ALTER TABLE dbo.speaking_outbox DROP CONSTRAINT CK_speaking_outbox_status;
    ALTER TABLE dbo.speaking_outbox WITH CHECK ADD CONSTRAINT CK_speaking_outbox_status
        CHECK (status IN (N'PENDING', N'CLAIMED', N'PUBLISHED', N'PROCESSING', N'DONE', N'DEAD'));
END
COMMIT TRAN;
GO
SELECT definition FROM sys.check_constraints WHERE name = N'CK_speaking_outbox_status';
GO
-- ROLLBACK
-- USE tnenglish_speaking;
-- BEGIN TRAN;
-- UPDATE dbo.speaking_outbox SET status = N'PUBLISHED' WHERE status = N'DONE';
-- ALTER TABLE dbo.speaking_outbox DROP CONSTRAINT CK_speaking_outbox_status;
-- ALTER TABLE dbo.speaking_outbox WITH CHECK ADD CONSTRAINT CK_speaking_outbox_status
--     CHECK (status IN (N'PENDING', N'CLAIMED', N'PUBLISHED', N'PROCESSING', N'DEAD'));
-- COMMIT TRAN;
