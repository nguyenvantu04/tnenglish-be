-- 245 - Điểm vào hiện hành: cài đủ schema/catalog v9 cho sáu DB service.
-- Mục đích: dùng trên SQL Server mới/rỗng, không chạy lịch sử migration lần lượt.
-- Không BREAKING: DB đang dùng/marker gói khác bị từ chối trước mọi thao tác ghi.
-- Rollback: transaction riêng từng DB; không có transaction chung sáu DB.
-- Nếu lỗi: giữ log/DB đã commit, không tự DROP/reset; operator sao lưu trước khi xử lý.
:on error exit
USE [master];
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
-- Chặn vô tình cài DB song song với bốn DB kỹ năng legacy đang chứa dữ liệu cũ.
IF EXISTS(SELECT 1 FROM sys.databases WHERE name IN(N'tnenglish_dictation',N'tnenglish_shadowing',N'tnenglish_reading',N'tnenglish_writing'))
 THROW 51245,N'Có DB kỹ năng cũ; cần kế hoạch migration được duyệt, không bootstrap.',1;
-- Kiểm tra toàn bộ target trước khi snapshot đầu tiên được phép tạo/ghi dữ liệu.
DECLARE @db sysname,@sql nvarchar(max),@state int;
DECLARE targets CURSOR LOCAL FAST_FORWARD FOR SELECT name FROM
 (VALUES(N'tnenglish'),(N'tnenglish_auth'),(N'tnenglish_listening'),(N'tnenglish_vocabulary'),(N'tnenglish_speaking'),(N'tnenglish_literacy')) d(name);
OPEN targets;
FETCH NEXT FROM targets INTO @db;
WHILE @@FETCH_STATUS=0
BEGIN
 IF DB_ID(@db) IS NOT NULL
 BEGIN
  IF NOT EXISTS(SELECT 1 FROM sys.databases WHERE name=@db AND state=0)
   THROW 51245,N'DB đích không ONLINE.',1;
  SET @state=0;
  SET @sql=N'USE '+QUOTENAME(@db)+N';
   IF OBJECT_ID(N''dbo.bootstrap_installation'',N''U'') IS NOT NULL
   BEGIN
    DECLARE @ready bit=0;
    EXEC sys.sp_executesql N''SELECT @r=1 FROM dbo.bootstrap_installation WHERE package_id=N''''tnenglish-clean-20261213_v9'''' AND status=N''''READY'''''',N''@r bit OUTPUT'',@r=@ready OUTPUT;
    IF @ready=1 SET @s=1 ELSE SET @s=-1;
   END
   ELSE IF EXISTS(SELECT 1 FROM sys.objects WHERE is_ms_shipped=0 AND type NOT IN (''S'',''IT'')) SET @s=-1;';
  EXEC sys.sp_executesql @sql,N'@s int OUTPUT',@s=@state OUTPUT;
  IF @state=-1 THROW 51245,N'DB đã có dữ liệu/schema hoặc marker khác; không ghi đè.',1;
 END;
 FETCH NEXT FROM targets INTO @db;
END;
CLOSE targets;
DEALLOCATE targets;
GO
-- Nạp từng snapshot bất biến; mọi INSERT/FK/CHECK và số dòng được xác minh trước READY.
:r /bootstrap/sql/239_bootstrap_tnenglish.sql
:r /bootstrap/sql/240_bootstrap_tnenglish_auth.sql
:r /bootstrap/sql/241_bootstrap_tnenglish_listening.sql
:r /bootstrap/sql/242_bootstrap_tnenglish_vocabulary.sql
:r /bootstrap/sql/243_bootstrap_tnenglish_speaking.sql
:r /bootstrap/sql/244_bootstrap_tnenglish_literacy.sql
-- SELECT xác minh dispatcher kết thúc. Không kiểm lại seed-count khi DB READY đã được dùng.
SELECT N'BOOTSTRAP_V9_DISPATCH_COMPLETE' AS bootstrap_status;
