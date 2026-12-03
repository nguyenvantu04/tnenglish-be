-- 168 - Xác minh CHỈ ĐỌC sau các thao tác nghiệm thu trên SQL Server cô lập.
-- Không phải migration/bootstrap, không ghi schema hoặc dữ liệu, không kiểm tra lại seed bằng 8.888 dòng.
-- Chỉ dành cho instance tạm có tên xác định bên dưới; tuyệt đối không tự đổi guard để chạy production.
-- Rollback: không cần, vì chỉ dùng SELECT, biến bảng và con trỏ trong phiên; không DROP/reset/restore.
:on error exit
SET NOCOUNT ON;
SET XACT_ABORT ON;

-- Chặn chạy nhầm instance của chủ dự án; tên này thuộc container nghiệm thu riêng của tác vụ.
IF CONVERT(nvarchar(128),SERVERPROPERTY('ServerName'))<>N'tnenglish-consolidation-smoke-v3'
 THROW 51168,N'Sai instance: script chỉ dành cho SQL nghiệm thu service consolidation.',1;
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) AS server_name,
       CONVERT(nvarchar(128),SERVERPROPERTY('ProductVersion')) AS sql_version;

-- Schema không thay đổi trong giai đoạn API/browser; số dòng được phép tăng do tài khoản/bài làm tạm.
DECLARE @targets TABLE(database_name sysname,expected_tables int,expected_columns int);
INSERT @targets VALUES
(N'tnenglish',22,148),(N'tnenglish_auth',2,27),
(N'tnenglish_dictation',19,128),(N'tnenglish_shadowing',21,184),
(N'tnenglish_vocabulary',29,263),(N'tnenglish_speaking',23,240),
(N'tnenglish_reading',11,91),(N'tnenglish_writing',12,114);

-- Kiểm tra đủ tám DB ONLINE và quyền truy cập; không tự tạo hoặc sửa DB thiếu.
IF EXISTS(SELECT 1 FROM @targets t LEFT JOIN sys.databases d ON d.name=t.database_name
          WHERE d.database_id IS NULL OR d.state<>0 OR HAS_DBACCESS(t.database_name)<>1)
 THROW 51168,N'Thiếu DB, DB không ONLINE hoặc không truy cập được.',1;

-- Xác minh marker, số bảng/cột và trạng thái constraint/index từng DB; không đọc nội dung người dùng.
DECLARE @db sysname,@tables int,@columns int,@sql nvarchar(max);
DECLARE inventory CURSOR LOCAL FAST_FORWARD FOR SELECT database_name,expected_tables,expected_columns FROM @targets;
OPEN inventory;
FETCH NEXT FROM inventory INTO @db,@tables,@columns;
WHILE @@FETCH_STATUS=0
BEGIN
 SET @sql=N'USE '+QUOTENAME(@db)+N';
 IF OBJECT_ID(N''dbo.bootstrap_installation'',N''U'') IS NULL
  THROW 51168,N''Thiếu marker bootstrap.'',1;
 IF (SELECT COUNT(*) FROM dbo.bootstrap_installation WHERE package_id=N''tnenglish-clean-20261201_v3'' AND status=N''READY'')<>1
  THROW 51168,N''Marker không READY đúng v3.'',1;
 DECLARE @actual_tables int=(SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N''bootstrap_installation'');
 DECLARE @actual_columns int=(SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id WHERE t.is_ms_shipped=0 AND t.name<>N''bootstrap_installation'');
 SELECT DB_NAME() AS database_name,@actual_tables AS application_tables,@actual_columns AS application_columns,
  (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) AS invalid_fk,
  (SELECT COUNT(*) FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) AS invalid_check,
  (SELECT COUNT(*) FROM sys.indexes WHERE is_disabled=1 OR is_hypothetical=1) AS invalid_indexes;
 IF @actual_tables<>@t OR @actual_columns<>@c
  THROW 51168,N''Schema sau nghiệm thu không khớp số bảng/cột v3.'',1;
 IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1)
  OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1)
  OR EXISTS(SELECT 1 FROM sys.indexes WHERE is_disabled=1 OR is_hypothetical=1)
  THROW 51168,N''Constraint/index chưa ở trạng thái hợp lệ.'',1;';
 EXEC sys.sp_executesql @sql,N'@t int,@c int',@t=@tables,@c=@columns;
 FETCH NEXT FROM inventory INTO @db,@tables,@columns;
END;
CLOSE inventory;
DEALLOCATE inventory;

-- Kết quả chỉ chứng minh metadata còn đúng, không thay thế DBCC/backup/khôi phục hay đối soát từng bản ghi.
IF NOT EXISTS(SELECT 1 FROM tnenglish_dictation.sys.indexes
 WHERE name=N'UX_audio_review_active' AND has_filter=1 AND is_disabled=0)
 THROW 51168,N'Thiếu filtered index Dictation.',1;
SELECT N'VERIFIED_POSTWRITE_V3_METADATA' AS verification,
       N'139 tables / 1195 columns; row totals intentionally not asserted' AS coverage;
