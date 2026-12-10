/* 228 - Sao lưu trước khi nhập video 2–10 của playlist Daily Dictation A1.
Chỉ sao lưu tnenglish_listening, nơi chứa catalog Dictation/Shadowing và lịch sử.
SQLCMD: ExpectedServer phải đúng instance đã tiền kiểm. Không sửa bài số 1.
Rollback: không tự RESTORE đè dữ liệu phát sinh; giữ bản sao để đối soát/phục hồi
có phê duyệt. Bài mới được nhập qua API Admin, không ghi đè catalog hiện có. */
:on error exit
SET NOCOUNT ON;
SET XACT_ABORT ON;
USE [master];
GO
-- Chặn chạy nhầm instance hoặc DB chưa sẵn sàng trước khi sao lưu.
IF N'$(ExpectedServer)'<>CONVERT(nvarchar(128),SERVERPROPERTY('ServerName'))
 THROW 51228,N'Instance không khớp ExpectedServer.',1;
IF NOT EXISTS(SELECT 1 FROM sys.databases WHERE name=N'tnenglish_listening' AND state=0)
 THROW 51228,N'DB Listening chưa ONLINE.',1;
-- Dùng thư mục backup SQL Server, tên mới và COPY_ONLY để giữ chuỗi backup cũ.
DECLARE @directory nvarchar(4000)=CONVERT(nvarchar(4000),SERVERPROPERTY('InstanceDefaultBackupPath'));
IF @directory IS NULL THROW 51228,N'Không xác định được thư mục backup.',1;
DECLARE @file nvarchar(4000)=@directory+CASE WHEN RIGHT(@directory,1) IN(N'/',N'\') THEN N'' ELSE N'/' END
 +N'tnenglish_listening_pre_playlist_'+REPLACE(REPLACE(REPLACE(CONVERT(nvarchar(30),SYSUTCDATETIME(),126),N':',N''),N'-',N''),N'.',N'')+N'.bak';
BACKUP DATABASE [tnenglish_listening] TO DISK=@file WITH COPY_ONLY,CHECKSUM,STATS=10;
-- Xác minh bản sao đọc được/checksum; không tuyên bố đã diễn tập RESTORE.
RESTORE VERIFYONLY FROM DISK=@file WITH CHECKSUM;
SELECT @file AS verified_backup_file,backup_size,has_backup_checksums,is_copy_only,backup_finish_date
 FROM msdb.dbo.backupset WHERE database_name=N'tnenglish_listening'
 AND backup_set_id=(SELECT MAX(backup_set_id) FROM msdb.dbo.backupset WHERE database_name=N'tnenglish_listening');
GO
USE [tnenglish_listening];
GO
-- Tiền ảnh chỉ metadata catalog, không xuất người học, bài làm hoặc secret.
SELECT id,title,youtube_url,status,audio_url,thumbnail_url FROM dictation.dictation_lessons ORDER BY id;
SELECT id,title,youtube_url,status,audio_url,thumbnail_url FROM shadowing.shadowing_lessons ORDER BY id;
GO
