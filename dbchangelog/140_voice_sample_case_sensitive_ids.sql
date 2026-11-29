-- 140: Phân biệt hoa/thường cho Voice ID theo hợp đồng provider; không đổi ID hay mẫu audio.
USE [tnenglish];
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRAN;
-- Chỉ sửa bảng mẫu đã có. Khóa chính phải bỏ/tạo lại để thay collation cột thành BIN2.
IF OBJECT_ID(N'dbo.ai_voice_samples',N'U') IS NULL THROW 50140,N'Thiếu migration 139.',1;
IF EXISTS(SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID(N'dbo.ai_voice_samples') AND name=N'voice_id' AND collation_name<>N'Latin1_General_100_BIN2')
BEGIN
 ALTER TABLE dbo.ai_voice_samples DROP CONSTRAINT PK_ai_voice_samples;
 ALTER TABLE dbo.ai_voice_samples ALTER COLUMN voice_id nvarchar(160) COLLATE Latin1_General_100_BIN2 NOT NULL;
 ALTER TABLE dbo.ai_voice_samples ADD CONSTRAINT PK_ai_voice_samples PRIMARY KEY(connection_id,voice_id);
END;
COMMIT TRAN;
-- Xác minh collation đúng và số mẫu không đổi sau thay đổi cấu trúc.
SELECT name,collation_name FROM sys.columns WHERE object_id=OBJECT_ID(N'dbo.ai_voice_samples') AND name=N'voice_id';
SELECT COUNT(*) AS sample_count FROM dbo.ai_voice_samples;
-- Rollback: thường giữ BIN2 là an toàn với binary cũ; không cần hoàn tác.
-- Nếu bắt buộc, drain rồi backup; kiểm tra không có hai ID chỉ khác hoa/thường trước khi
-- DBA bỏ PK, đổi cột về collation DATABASE_DEFAULT và tạo lại PK trong transaction.
-- Không thực hiện rollback nếu có xung đột; không xóa mẫu để cưỡng ép rollback.
