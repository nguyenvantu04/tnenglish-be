/* 209 - Sao lưu COPY_ONLY CHECKSUM sáu DB canonical trước rollout usage/Premium 04/12.
Owner đã yêu cầu chạy trọn quy trình local. Chỉ ghi file backup riêng tư trong backup directory
SQL Server, không đổi schema hoặc dữ liệu nghiệp vụ. Không INIT/FORMAT/ghi đè file cũ.
Yêu cầu writers dừng, đúng instance MyPC_Tu và operator sysadmin. Backup chứa dữ liệu cá nhân
và secret, không chép vào Git hoặc output. VERIFYONLY không phải restore rehearsal.
Rollback: không cần cho dữ liệu nghiệp vụ; không tự restore hoặc xóa backup khi lỗi. */
:on error exit
USE [master];
SET NOCOUNT ON;
SET XACT_ABORT ON;
-- Chốt đúng máy owner đã duyệt và yêu cầu operator có quyền backup đầy đủ.
IF CONVERT(nvarchar(128),SERVERPROPERTY('ServerName'))<>N'MyPC_Tu'
 OR IS_SRVROLEMEMBER(N'sysadmin')<>1
 THROW 51209,N'Chỉ backup rollout trên SQL Server local MyPC_Tu bằng operator sysadmin.',1;
IF N'$(WritersStopped)'<>N'YES' THROW 51209,N'Chưa xác nhận dừng writers.',1;
-- Không tiếp tục nếu thiếu DB canonical hoặc có session ứng dụng khác trong sáu DB đích.
IF EXISTS(SELECT 1 FROM (VALUES(N'tnenglish'),(N'tnenglish_auth'),(N'tnenglish_listening'),
 (N'tnenglish_literacy'),(N'tnenglish_vocabulary'),(N'tnenglish_speaking')) n(name)
 LEFT JOIN sys.databases d ON d.name=n.name WHERE d.database_id IS NULL OR d.state<>0)
 THROW 51209,N'Thiếu DB canonical ONLINE, không tự tạo/reset DB.',1;
IF EXISTS(SELECT 1 FROM sys.dm_exec_sessions WHERE is_user_process=1 AND session_id<>@@SPID
 AND DB_NAME(database_id) IN(N'tnenglish',N'tnenglish_auth',N'tnenglish_listening',
 N'tnenglish_literacy',N'tnenglish_vocabulary',N'tnenglish_speaking'))
 THROW 51209,N'Còn session ứng dụng; dừng/drain trước backup.',1;
-- Dùng đường dẫn backup SQL Server hiện hành và tên riêng của rollout; không ghi vào source.
DECLARE @root nvarchar(4000)=CONVERT(nvarchar(4000),SERVERPROPERTY('InstanceDefaultBackupPath'));
IF @root IS NULL OR @root=N'' THROW 51209,N'Thiếu backup directory SQL Server.',1;
IF RIGHT(@root,1)<>N'\' SET @root+=N'\';
DECLARE @db sysname,@file nvarchar(4000),@name nvarchar(128);
DECLARE targets CURSOR LOCAL FAST_FORWARD FOR SELECT name FROM
 (VALUES(N'tnenglish'),(N'tnenglish_auth'),(N'tnenglish_listening'),
 (N'tnenglish_literacy'),(N'tnenglish_vocabulary'),(N'tnenglish_speaking')) d(name);
OPEN targets; FETCH NEXT FROM targets INTO @db;
WHILE @@FETCH_STATUS=0
BEGIN
 SET @file=@root+N'tnenglish-pre-usage-20261204-0045-'+@db+N'.bak';
 DECLARE @exists int=0;
 -- Từ chối dùng lại file hoặc tên lịch sử backup, không tự đè bằng WITH INIT.
 EXEC master.dbo.xp_fileexist @file,@exists OUTPUT;
 IF @exists=1 OR EXISTS(SELECT 1 FROM msdb.dbo.backupmediafamily WHERE physical_device_name=@file)
  THROW 51209,N'Backup lượt này đã tồn tại; không chạy lại mù hoặc ghi đè.',1;
 SET @name=N'TNEnglish pre-usage rollout 20261204 '+@db;
 -- COPY_ONLY giữ nguyên backup chain; CHECKSUM/STOP_ON_ERROR không bỏ qua lỗi đọc/ghi.
 BACKUP DATABASE @db TO DISK=@file WITH COPY_ONLY,CHECKSUM,NAME=@name,STOP_ON_ERROR;
 -- Xác minh khả năng đọc/checksum ngay sau từng backup, không restore DB.
 RESTORE VERIFYONLY FROM DISK=@file WITH CHECKSUM;
 SELECT @db AS database_name,N'COPY_ONLY_CHECKSUM_VERIFYONLY_COMPLETED' AS verification;
 FETCH NEXT FROM targets INTO @db;
END;
CLOSE targets; DEALLOCATE targets;
-- Chỉ trả metadata backup, không xuất đường dẫn nhạy cảm/nội dung nghiệp vụ.
SELECT b.database_name,b.backup_finish_date,b.is_copy_only,b.has_backup_checksums,b.backup_size
 FROM msdb.dbo.backupset b JOIN msdb.dbo.backupmediafamily m ON m.media_set_id=b.media_set_id
 WHERE m.physical_device_name LIKE @root+N'tnenglish-pre-usage-20261204-0045-%.bak'
 ORDER BY b.database_name;
