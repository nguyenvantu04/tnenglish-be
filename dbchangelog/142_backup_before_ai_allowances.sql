-- Sao lưu local trước khi thêm chính sách AI; không thay dữ liệu người học.
-- Chỉ chạy trên máy local đã duyệt. Tên backup duy nhất, COPY_ONLY không thay chuỗi backup thường lệ.
USE master;
SET NOCOUNT ON;
DECLARE @folder nvarchar(4000)=CONVERT(nvarchar(4000),SERVERPROPERTY('InstanceDefaultBackupPath'));
IF @folder IS NULL THROW 51000,N'Không tìm được thư mục backup mặc định',1;
DECLARE @db sysname, @path nvarchar(4000), @sql nvarchar(max);
DECLARE backups CURSOR LOCAL FAST_FORWARD FOR SELECT name FROM sys.databases WHERE name IN
(N'tnenglish',N'tnenglish_auth',N'tnenglish_reading',N'tnenglish_writing',N'tnenglish_vocabulary',N'tnenglish_speaking') AND state_desc='ONLINE';
OPEN backups; FETCH NEXT FROM backups INTO @db;
WHILE @@FETCH_STATUS=0 BEGIN
 -- Sao lưu từng DB và xác minh checksum ngay; không in credentials.
 SET @path=@folder+CASE WHEN RIGHT(@folder,1) IN ('/','\') THEN '' ELSE '\' END+@db+'_before_ai_allowances_'+REPLACE(CONVERT(nvarchar(36),NEWID()),'-','')+'.bak';
 SET @sql=N'BACKUP DATABASE '+QUOTENAME(@db)+N' TO DISK=@p WITH COPY_ONLY,CHECKSUM; RESTORE VERIFYONLY FROM DISK=@p WITH CHECKSUM;';
 EXEC sp_executesql @sql,N'@p nvarchar(4000)',@p=@path;
 SELECT @db AS database_name,@path AS verified_backup;
 FETCH NEXT FROM backups INTO @db;
END;
CLOSE backups; DEALLOCATE backups;
-- Verification: sáu CSDL phải ONLINE trước bước tiếp theo.
SELECT name,state_desc FROM sys.databases WHERE name IN (N'tnenglish',N'tnenglish_auth',N'tnenglish_reading',N'tnenglish_writing',N'tnenglish_vocabulary',N'tnenglish_speaking');
-- Rollback: backup là COPY_ONLY, không có dữ liệu cần hoàn tác. Không restore DB khi service đang hoạt động.
