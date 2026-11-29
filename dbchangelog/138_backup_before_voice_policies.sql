-- 138: Sao lưu CSDL chủ AI trước khi thêm chính sách giọng; không thay dữ liệu nghiệp vụ.
USE [master];
GO
SET NOCOUNT ON;
-- Chỉ thao tác instance local để tránh sao lưu nhầm môi trường.
IF CONVERT(nvarchar(128),SERVERPROPERTY('MachineName'))<>HOST_NAME() THROW 50138,N'Chỉ chạy local.',1;
DECLARE @folder nvarchar(4000)=CONVERT(nvarchar(4000),SERVERPROPERTY('InstanceDefaultBackupPath'));
IF @folder IS NULL THROW 50138,N'Thiếu thư mục backup.',1;
IF RIGHT(@folder,1) NOT IN ('\','/') SET @folder=@folder+N'\';
DECLARE @file nvarchar(4000)=@folder+N'tnenglish_before_voice139_'+CONVERT(nvarchar(8),GETDATE(),112)+N'_'+REPLACE(CONVERT(nvarchar(36),NEWID()),N'-',N'')+N'.bak';
-- COPY_ONLY/CHECKSUM không phá chuỗi backup; xác minh ngay, không tự restore.
BACKUP DATABASE [tnenglish] TO DISK=@file WITH COPY_ONLY,CHECKSUM,NOFORMAT,NOINIT;
RESTORE VERIFYONLY FROM DISK=@file WITH CHECKSUM;
SELECT @file AS verified_backup_path;
-- Rollback: không cần hoàn tác backup; giữ file an toàn. Restore chỉ sau drain và đánh giá dữ liệu mới.
