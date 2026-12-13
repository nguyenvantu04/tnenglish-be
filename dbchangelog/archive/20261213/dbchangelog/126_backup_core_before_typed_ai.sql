-- 126: Sao lưu riêng database core local trước migration 122 theo quyền triển khai đã cấp.
-- Không sửa schema/dữ liệu nghiệp vụ; không xuất ciphertext hoặc credentials.
-- Tạo full backup COPY_ONLY có CHECKSUM trong thư mục backup mặc định của SQL Server.
-- Không chạy trong transaction vì BACKUP DATABASE không hỗ trợ transaction người dùng.
USE [master];
GO
SET NOCOUNT ON;
-- Chỉ cho chạy trên SQL Server cùng máy; không sao lưu nhầm instance từ xa.
IF CONVERT(nvarchar(128),SERVERPROPERTY('MachineName')) <> HOST_NAME()
    THROW 50126,N'Chỉ cho phép backup SQL Server cùng máy.',1;
-- Không đoán hoặc tạo thư mục tùy ý: cần thư mục backup mặc định do SQL Server cung cấp.
DECLARE @folder nvarchar(4000)=CONVERT(nvarchar(4000),SERVERPROPERTY('InstanceDefaultBackupPath'));
IF @folder IS NULL OR LEN(@folder)=0 THROW 50127,N'Không xác định được thư mục backup mặc định.',1;
IF RIGHT(@folder,1) NOT IN ('\','/') SET @folder=@folder+N'\';
-- Tên file duy nhất, không ghi đè backup cũ; COPY_ONLY không ảnh hưởng chuỗi backup thường lệ.
DECLARE @file nvarchar(4000)=@folder+N'tnenglish_before_ai122_'+CONVERT(nvarchar(8),GETDATE(),112)+N'_'+REPLACE(CONVERT(nvarchar(36),NEWID()),N'-',N'')+N'.bak';
BACKUP DATABASE [tnenglish] TO DISK=@file WITH COPY_ONLY,CHECKSUM,NOFORMAT,NOINIT,NAME=N'TNEnglish trước nâng cấp AI typed';
-- Xác minh backup có thể đọc và checksum hợp lệ; đây không thay thế diễn tập restore độc lập.
RESTORE VERIFYONLY FROM DISK=@file WITH CHECKSUM;
SELECT @file AS verified_backup_path,N'COPY_ONLY_CHECKSUM_VERIFYONLY' AS verification;
GO
-- Rollback: bản thân backup không sửa schema/dữ liệu nên không cần hoàn tác.
-- Nếu phải rollback migration: drain/dừng API và consumer liên quan, kiểm tra backup này,
-- DBA khôi phục tnenglish từ file đã xác minh khi được chủ dự án chấp thuận.
-- Không tự RESTORE đè DB đang chạy, không xóa backup và không thay khóa chủ.
