-- 221 - Bootstrap hiện hành sáu DB, chỉ mới/rỗng hoặc READY đúng v7.
-- DB cũ phải consolidation 182/195 rồi migration 199, không tự cài DB song song rồi bỏ dữ liệu cũ.
-- Rollback: transaction từng DB; DB đã commit không tự DROP. Giữ log để xử lý có chủ đích.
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
IF EXISTS(SELECT 1 FROM sys.databases WHERE name IN(N'tnenglish_dictation',N'tnenglish_shadowing',N'tnenglish_reading',N'tnenglish_writing'))
 THROW 51221,N'Có DB kỹ năng cũ; consolidation 182/195 rồi migration 199 sau backup/quiesce, không dùng clean bootstrap.',1;
DECLARE @db sysname,@sql nvarchar(max),@state int;
DECLARE targets CURSOR LOCAL FAST_FORWARD FOR SELECT name FROM (VALUES(N'tnenglish'),(N'tnenglish_auth'),(N'tnenglish_listening'),(N'tnenglish_vocabulary'),(N'tnenglish_speaking'),(N'tnenglish_literacy')) d(name);
OPEN targets;
FETCH NEXT FROM targets INTO @db;
WHILE @@FETCH_STATUS=0
BEGIN
 IF DB_ID(@db) IS NOT NULL
 BEGIN
  IF NOT EXISTS(SELECT 1 FROM sys.databases WHERE name=@db AND state=0)
   THROW 51221,N'DB đích không ONLINE.',1;
  SET @state=0;
  SET @sql=N'USE '+QUOTENAME(@db)+N';
   IF OBJECT_ID(N''dbo.bootstrap_installation'',N''U'') IS NOT NULL
   BEGIN
    DECLARE @ready bit=0;
    EXEC sys.sp_executesql N''SELECT @r=1 FROM dbo.bootstrap_installation WHERE package_id=N''''tnenglish-clean-20261205_v7'''' AND status=N''''READY'''''',N''@r bit OUTPUT'',@r=@ready OUTPUT;
    IF @ready=1 SET @s=1 ELSE SET @s=-1;
   END
   ELSE IF EXISTS(SELECT 1 FROM sys.tables WHERE is_ms_shipped=0) SET @s=-1;';
  EXEC sys.sp_executesql @sql,N'@s int OUTPUT',@s=@state OUTPUT;
  IF @state=-1 THROW 51221,N'DB đã có schema/dữ liệu hoặc marker khác; không ghi đè.',1;
 END;
 FETCH NEXT FROM targets INTO @db;
END;
CLOSE targets;
DEALLOCATE targets;
GO
-- Nạp schema/catalog sạch của DB đích, file snapshot bất biến.
:r /bootstrap/bootstrap_20261205_v7/215_bootstrap_tnenglish.sql
-- Nạp schema/catalog sạch của DB đích, file snapshot bất biến.
:r /bootstrap/bootstrap_20261205_v7/216_bootstrap_tnenglish_auth.sql
-- Nạp schema/catalog sạch của DB đích, file snapshot bất biến.
:r /bootstrap/bootstrap_20261205_v7/217_bootstrap_tnenglish_listening.sql
-- Nạp schema/catalog sạch của DB đích, file snapshot bất biến.
:r /bootstrap/bootstrap_20261205_v7/218_bootstrap_tnenglish_vocabulary.sql
-- Nạp schema/catalog sạch của DB đích, file snapshot bất biến.
:r /bootstrap/bootstrap_20261205_v7/219_bootstrap_tnenglish_speaking.sql
-- Nạp schema/catalog sạch của DB đích, file snapshot bất biến.
:r /bootstrap/bootstrap_20261205_v7/220_bootstrap_tnenglish_literacy.sql
-- Verifier 222 chạy RIÊNG cho fresh install trước writers.
-- Không gọi seed-count verifier khi chạy lại READY vì DB có thể đã được sử dụng.
-- Xác minh dispatcher hoàn tất, không tự đọc/reset seed của DB đang dùng.
SELECT N'BOOTSTRAP_V7_DISPATCH_COMPLETE' AS bootstrap_status;
