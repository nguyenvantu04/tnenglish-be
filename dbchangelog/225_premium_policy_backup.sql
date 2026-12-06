/* 225 - Backup an toàn trước migration214 trên đúng instance đã kiểm tra.
SQLCMD: ExpectedServer; chỉ tnenglish bị migration214 tác động.
COPY_ONLY không làm đứt chuỗi differential, CHECKSUM + VERIFYONLY kiểm tra backup.
Không restore/reset DB, không restart SQL/Docker/tunnel. File riêng tư ở backup directory.
Rollback: không tự RESTORE backup vì sẽ đè dữ liệu phát sinh; dùng223 cho policy-only rollback. */
:on error exit
SET NOCOUNT ON;
SET XACT_ABORT ON;
USE [master];
GO
-- Chặn chạy nhầm instance hoặc DB chưa ONLINE; đường dẫn backup do SQL Server cung cấp.
IF N'$(ExpectedServer)'<>CONVERT(nvarchar(128),SERVERPROPERTY('ServerName'))
 THROW 51225,N'Instance không khớp ExpectedServer.',1;
IF NOT EXISTS(SELECT 1 FROM sys.databases WHERE name=N'tnenglish' AND state=0)
 THROW 51225,N'DB tnenglish chưa ONLINE.',1;
DECLARE @directory nvarchar(4000)=CONVERT(nvarchar(4000),SERVERPROPERTY('InstanceDefaultBackupPath'));
IF @directory IS NULL THROW 51225,N'Không xác định được thư mục backup.',1;
DECLARE @file nvarchar(4000)=@directory+CASE WHEN RIGHT(@directory,1) IN(N'/',N'\') THEN N'' ELSE N'/' END
 +N'tnenglish_pre214_'+REPLACE(REPLACE(REPLACE(CONVERT(nvarchar(30),SYSUTCDATETIME(),126),N':',N''),N'-',N''),N'.',N'')+N'.bak';
-- Không dùng INIT/FORMAT, không ghi đè file backup cũ; tên timestamp riêng biệt.
BACKUP DATABASE [tnenglish] TO DISK=@file WITH COPY_ONLY,CHECKSUM,STATS=10;
RESTORE VERIFYONLY FROM DISK=@file WITH CHECKSUM;
-- Chỉ xuất vị trí/byte backup để operator giữ bằng chứng, không xuất dữ liệu tài khoản.
SELECT @file AS verified_backup_file,backup_size,has_backup_checksums,is_copy_only,backup_finish_date
 FROM msdb.dbo.backupset WHERE database_name=N'tnenglish' AND backup_set_id=(SELECT MAX(backup_set_id) FROM msdb.dbo.backupset WHERE database_name=N'tnenglish');
GO
