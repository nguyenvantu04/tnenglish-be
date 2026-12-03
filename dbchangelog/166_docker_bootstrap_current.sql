-- Version mới sửa ANSI_PADDING cho SQL Server 2022; không sửa snapshot/DB v2 đã phát hành.
-- 166 — Điểm vào bootstrap Docker hiện hành, schema + catalog sạch cho 8 DB.
-- Chỉ DB mới/rỗng hoặc DB có marker READY đúng snapshot. KHÔNG phải migration/restore.
-- Tất cả preflight chạy TRƯỚC bất kỳ CREATE DATABASE/schema/seed để tránh cài nửa bộ do DB đang dùng.
-- Không tự động nâng cấp DB cũ; operator phải áp dụng migration mới tương ứng.
-- Rollback: mỗi file DB dùng transaction; lỗi đóng sqlcmd sẽ rollback DB đang xử lý.
-- Các DB đã COMMIT trước lỗi không tự xóa. Kiểm tra marker/tên DB, backup nếu đã dùng; không DROP tự động.
:on error exit
USE [master];
GO
SET NOCOUNT ON;
DECLARE @name sysname,@sql nvarchar(max),@state int;
DECLARE targets CURSOR LOCAL FAST_FORWARD FOR
SELECT name FROM (VALUES(N'tnenglish'),(N'tnenglish_auth'),(N'tnenglish_dictation'),(N'tnenglish_shadowing'),
(N'tnenglish_vocabulary'),(N'tnenglish_speaking'),(N'tnenglish_reading'),(N'tnenglish_writing')) AS d(name);
OPEN targets;
FETCH NEXT FROM targets INTO @name;
WHILE @@FETCH_STATUS=0
BEGIN
 -- Không đọc dữ liệu ứng dụng, chỉ inventory bảng và marker cài đặt.
 IF DB_ID(@name) IS NOT NULL
 BEGIN
  IF NOT EXISTS(SELECT 1 FROM sys.databases WHERE name=@name AND state=0)
   THROW 51166,N'DB đích không ONLINE; dừng bootstrap.',1;
  SET @state=0;
  SET @sql=N'USE '+QUOTENAME(@name)+N';
   IF OBJECT_ID(N''dbo.bootstrap_installation'',N''U'') IS NOT NULL
   BEGIN
    DECLARE @ready bit=0;
    EXEC sys.sp_executesql N''SELECT @r=1 FROM dbo.bootstrap_installation WHERE package_id=N''''tnenglish-clean-20261201_v3'''' AND status=N''''READY'''''',N''@r bit OUTPUT'',@r=@ready OUTPUT;
    IF @ready=1 SET @s=1 ELSE SET @s=-1;
   END
   ELSE IF EXISTS(SELECT 1 FROM sys.tables WHERE is_ms_shipped=0) SET @s=-1;';
  EXEC sys.sp_executesql @sql,N'@s int OUTPUT',@s=@state OUTPUT;
  IF @state=-1
  BEGIN
   PRINT N'Không ghi đè DB đã tồn tại: '+@name;
   THROW 51166,N'DB có dữ liệu/schema hoặc snapshot khác. Dùng migration cho DB hiện hữu; bootstrap chỉ cho DB mới.',1;
  END;
 END;
 FETCH NEXT FROM targets INTO @name;
END;
CLOSE targets;
DEALLOCATE targets;
GO
-- Các SQL dưới là snapshot mới; không chạy lại chuỗi migration lịch sử có thao tác phá hủy.
:r /bootstrap/bootstrap_20261201_v3/158_bootstrap_tnenglish.sql
:r /bootstrap/bootstrap_20261201_v3/159_bootstrap_tnenglish_auth.sql
:r /bootstrap/bootstrap_20261201_v3/160_bootstrap_tnenglish_dictation.sql
:r /bootstrap/bootstrap_20261201_v3/161_bootstrap_tnenglish_shadowing.sql
:r /bootstrap/bootstrap_20261201_v3/162_bootstrap_tnenglish_vocabulary.sql
:r /bootstrap/bootstrap_20261201_v3/163_bootstrap_tnenglish_speaking.sql
:r /bootstrap/bootstrap_20261201_v3/164_bootstrap_tnenglish_reading.sql
:r /bootstrap/bootstrap_20261201_v3/165_bootstrap_tnenglish_writing.sql
-- Xác minh cuối: tám DB hoàn tất đúng marker; từng file đã kiểm tra count và constraint trước COMMIT.
USE [master];
GO
-- Đọc marker của từng DB đã xử lý, không dựa vào thông báo PRINT để kết luận hoàn tất.
DECLARE @db sysname,@verify nvarchar(max),@ready int;
DECLARE completed CURSOR LOCAL FAST_FORWARD FOR
SELECT name FROM (VALUES(N'tnenglish'),(N'tnenglish_auth'),(N'tnenglish_dictation'),(N'tnenglish_shadowing'),
(N'tnenglish_vocabulary'),(N'tnenglish_speaking'),(N'tnenglish_reading'),(N'tnenglish_writing')) AS d(name);
OPEN completed;
FETCH NEXT FROM completed INTO @db;
WHILE @@FETCH_STATUS=0
BEGIN
 SET @ready=0;
 SET @verify=N'SELECT @r=COUNT(*) FROM '+QUOTENAME(@db)+N'.dbo.bootstrap_installation WHERE package_id=N''tnenglish-clean-20261201_v3'' AND status=N''READY'';';
 EXEC sys.sp_executesql @verify,N'@r int OUTPUT',@r=@ready OUTPUT;
 IF @ready<>1 THROW 51166,N'Có DB chưa READY đúng snapshot; không xác nhận hoàn tất.',1;
 SELECT @db AS database_name,N'tnenglish-clean-20261201_v3' AS package_id,N'READY' AS status;
 FETCH NEXT FROM completed INTO @db;
END;
CLOSE completed;
DEALLOCATE completed;
PRINT N'BOOTSTRAP COMPLETE: 8 databases, tnenglish-clean-20261201_v3. Configure fresh credentials/providers separately.';
GO
