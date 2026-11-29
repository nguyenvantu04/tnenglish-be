-- 136: Backup Writing trước migration 135 lưu ID kết nối AI theo lượt chấm; chủ dự án cho phép triển khai local.
-- Không sửa schema/dữ liệu nghiệp vụ; không ghi đè backup cũ hoặc làm thay đổi chuỗi backup thường lệ.
USE [master];
GO
SET NOCOUNT ON;
-- Chặn instance từ xa và DB chưa sẵn sàng để tránh chạy nhầm môi trường.
IF CONVERT(nvarchar(128),SERVERPROPERTY('MachineName'))<>HOST_NAME()
 THROW 50136,N'Chỉ cho phép SQL Server cùng máy.',1;
IF NOT EXISTS(SELECT 1 FROM sys.databases WHERE name=N'tnenglish_writing' AND state_desc='ONLINE')
 THROW 50137,N'DB Writing chưa ONLINE.',1;
-- Dùng thư mục backup mặc định SQL Server, tên ngẫu nhiên để không ghi đè.
DECLARE @folder nvarchar(4000)=CONVERT(nvarchar(4000),SERVERPROPERTY('InstanceDefaultBackupPath'));
IF @folder IS NULL OR LEN(@folder)=0 THROW 50138,N'Chưa có thư mục backup.',1;
IF RIGHT(@folder,1) NOT IN ('\','/') SET @folder=@folder+N'\';
DECLARE @file nvarchar(4000)=@folder+N'tnenglish_writing_before_live_ai135_'+CONVERT(nvarchar(8),GETDATE(),112)+N'_'+REPLACE(CONVERT(nvarchar(36),NEWID()),N'-',N'')+N'.bak';
-- BACKUP không nằm trong transaction; COPY_ONLY bảo toàn chuỗi backup, CHECKSUM phát hiện lỗi.
BACKUP DATABASE [tnenglish_writing] TO DISK=@file WITH COPY_ONLY,CHECKSUM,NOFORMAT,NOINIT,NAME=N'TNEnglish Writing trước live AI 135';
-- Xác minh bản sao lưu, không tự phục hồi đè dữ liệu đang sử dụng.
RESTORE VERIFYONLY FROM DISK=@file WITH CHECKSUM;
SELECT @file AS verified_backup_path,N'COPY_ONLY_CHECKSUM_VERIFYONLY' AS verification;
-- Rollback: backup không đổi DB; giữ file an toàn. Nếu cần restore, dừng ghi/worker Writing,
-- đánh giá dữ liệu phát sinh sau backup và chỉ DBA thực hiện sau khi chủ dự án duyệt.
