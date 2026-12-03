/* 194 - Sao lưu 8 DB TNEnglish trên SQL Server Windows trước chuẩn hóa service.
Owner yêu cầu ngày 03/12/2026: chạy Java native với DB local MyPC_Tu, giữ dữ liệu.
Chỉ BACKUP COPY_ONLY CHECKSUM và VERIFYONLY, không đổi schema/dữ liệu nghiệp vụ.
Backup chứa tài khoản/lịch sử/secret: giữ trong thư mục SQL Server riêng tư, không Git.
Không WITH INIT/FORMAT, không ghi đè file đã có. Thiếu dung lượng/quyền thì dừng.
VERIFYONLY không phải diễn tập restore hoặc bảo đảm recovery đầy đủ.
Rollback: không cần cho dữ liệu nghiệp vụ. Không tự xóa backup hoặc restore đè DB.
Nếu bước sau lỗi, giữ nguồn và backup, operator duyệt đường phục hồi riêng.
*/
:on error exit
USE [master];
SET NOCOUNT ON;
SET XACT_ABORT ON;
-- Khóa đúng instance và quyền operator trước mọi thao tác ghi tệp backup.
IF CONVERT(nvarchar(128),SERVERPROPERTY('ServerName'))<>N'MyPC_Tu'
 OR IS_SRVROLEMEMBER(N'sysadmin')<>1
 THROW 51194,N'Chỉ chạy trên SQL local MyPC_Tu bằng operator sysadmin.',1;
-- Yêu cầu đủ 8 DB nguồn ONLINE, không tạo DB hoặc dùng snapshot sạch thay dữ liệu.
IF EXISTS(SELECT 1 FROM (VALUES(N'tnenglish'),(N'tnenglish_auth'),(N'tnenglish_dictation'),
 (N'tnenglish_shadowing'),(N'tnenglish_reading'),(N'tnenglish_writing'),
 (N'tnenglish_vocabulary'),(N'tnenglish_speaking')) n(name)
 LEFT JOIN sys.databases d ON d.name=n.name WHERE d.database_id IS NULL OR d.state<>0)
 THROW 51194,N'Thiếu DB TNEnglish ONLINE, dừng sao lưu.',1;
-- Không backup trong lúc ứng dụng TNEnglish đang hoạt động để giữ mốc cutover rõ ràng.
IF EXISTS(SELECT 1 FROM sys.dm_exec_sessions WHERE is_user_process=1 AND session_id<>@@SPID
 AND DB_NAME(database_id) IN(N'tnenglish',N'tnenglish_auth',N'tnenglish_dictation',
 N'tnenglish_shadowing',N'tnenglish_reading',N'tnenglish_writing',N'tnenglish_vocabulary',N'tnenglish_speaking'))
 THROW 51194,N'Còn phiên ứng dụng TNEnglish, cần quiesce trước backup.',1;
-- Dùng backup directory cấu hình của instance, tên file mới cố định của lượt này.
DECLARE @root nvarchar(4000)=CONVERT(nvarchar(4000),SERVERPROPERTY('InstanceDefaultBackupPath'));
IF @root IS NULL OR @root=N'' THROW 51194,N'Chưa có backup directory SQL Server.',1;
IF RIGHT(@root,1)<>N'\' SET @root+=N'\';
DECLARE @db sysname,@file nvarchar(4000),@name nvarchar(128);
DECLARE targets CURSOR LOCAL FAST_FORWARD FOR SELECT name FROM
 (VALUES(N'tnenglish'),(N'tnenglish_auth'),(N'tnenglish_dictation'),(N'tnenglish_shadowing'),
 (N'tnenglish_reading'),(N'tnenglish_writing'),(N'tnenglish_vocabulary'),(N'tnenglish_speaking')) d(name);
OPEN targets;FETCH NEXT FROM targets INTO @db;
WHILE @@FETCH_STATUS=0
BEGIN
 SET @file=@root+N'tnenglish-local-pre-service-20261203-1905-'+@db+N'.bak';
 -- xp_fileexist chỉ kiểm tồn tại, từ chối ghi thêm/ghi đè file hoặc lịch sử backup cũ.
 DECLARE @exists int=0;
 EXEC master.dbo.xp_fileexist @file,@exists OUTPUT;
 IF @exists=1 OR EXISTS(SELECT 1 FROM msdb.dbo.backupmediafamily WHERE physical_device_name=@file)
  THROW 51194,N'File backup lượt này đã tồn tại; không chạy lại mù hoặc ghi đè.',1;
 SET @name=N'TNEnglish local pre-service 20261203 '+@db;
 -- COPY_ONLY giữ chuỗi backup, CHECKSUM/STOP_ON_ERROR không bỏ qua lỗi đọc/ghi.
 BACKUP DATABASE @db TO DISK=@file WITH COPY_ONLY,CHECKSUM,NAME=@name,STOP_ON_ERROR;
 -- Xác minh khả năng đọc/checksum ngay sau từng backup, không restore DB.
 RESTORE VERIFYONLY FROM DISK=@file WITH CHECKSUM;
 SELECT @db AS database_name,@file AS backup_file,N'CHECKSUM_VERIFYONLY_COMPLETED' AS verification;
 FETCH NEXT FROM targets INTO @db;
END;
CLOSE targets;DEALLOCATE targets;
-- Xác minh lịch sử backup và định danh instance, không xuất dữ liệu cá nhân.
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) AS server_name,
 b.database_name,b.backup_start_date,b.backup_finish_date,b.is_copy_only,b.has_backup_checksums,
 b.backup_size,m.physical_device_name
FROM msdb.dbo.backupset b JOIN msdb.dbo.backupmediafamily m ON m.media_set_id=b.media_set_id
WHERE m.physical_device_name LIKE @root+N'tnenglish-local-pre-service-20261203-1905-%.bak'
ORDER BY b.database_name;
