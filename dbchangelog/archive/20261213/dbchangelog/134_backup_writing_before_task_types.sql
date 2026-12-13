-- 134: Sao lưu COPY_ONLY DB Writing local trước migration 132 đã được chủ dự án cho phép.
-- Không sửa dữ liệu nghiệp vụ, không ảnh hưởng chuỗi backup thường lệ và không ghi đè file cũ.
USE [master];
GO
SET NOCOUNT ON;
-- Chỉ cho chạy cùng máy, đúng DB ONLINE; không dùng cho production hoặc instance từ xa.
IF CONVERT(nvarchar(128),SERVERPROPERTY('MachineName'))<>HOST_NAME()
 THROW 50134,N'Chỉ cho phép sao lưu SQL Server cùng máy.',1;
IF NOT EXISTS(SELECT 1 FROM sys.databases WHERE name=N'tnenglish_writing' AND state_desc='ONLINE')
 THROW 50135,N'DB Writing chưa ONLINE.',1;
-- SQL Server tự cung cấp thư mục có quyền ghi; không tạo thư mục hoặc đưa credential vào tên file.
DECLARE @folder nvarchar(4000)=CONVERT(nvarchar(4000),SERVERPROPERTY('InstanceDefaultBackupPath'));
IF @folder IS NULL OR LEN(@folder)=0 THROW 50136,N'Không xác định được thư mục backup.',1;
IF RIGHT(@folder,1) NOT IN ('\','/') SET @folder=@folder+N'\';
DECLARE @file nvarchar(4000)=@folder+N'tnenglish_writing_before_types132_'+CONVERT(nvarchar(8),GETDATE(),112)+N'_'+REPLACE(CONVERT(nvarchar(36),NEWID()),N'-',N'')+N'.bak';
-- Không dùng transaction: BACKUP DATABASE không được thực thi trong transaction người dùng.
BACKUP DATABASE [tnenglish_writing] TO DISK=@file WITH COPY_ONLY,CHECKSUM,NOFORMAT,NOINIT,NAME=N'TNEnglish Writing trước catalog dạng bài 132';
-- Xác minh backup đọc được và có checksum hợp lệ; không tự RESTORE đè DB đang chạy.
RESTORE VERIFYONLY FROM DISK=@file WITH CHECKSUM;
SELECT @file AS verified_backup_path,N'COPY_ONLY_CHECKSUM_VERIFYONLY' AS verification;
-- Rollback: backup không đổi schema/dữ liệu nên không cần hoàn tác; giữ file an toàn, không xóa tự động.
-- Nếu cần phục hồi: dừng ghi/worker Writing theo quy trình owner duyệt, đánh giá dữ liệu mới sau backup,
-- DBA chỉ RESTORE khi được cho phép; không ghi đè tiến độ người học để rollback catalog một cách máy móc.
