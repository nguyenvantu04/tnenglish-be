-- 167 — Xác minh CHỈ ĐỌC gói bootstrap v3 trên SQL Server mới, trước khi bật ứng dụng.
-- Không phải migration, không tạo/sửa/xóa schema hay dữ liệu ứng dụng.
-- Chỉ xuất metadata/tổng số dòng; không đọc nội dung tài khoản, bài làm hoặc secret.
-- Số dòng kỳ vọng chỉ có ý nghĩa với DB mới chưa có writer; không dùng để reset DB đang dùng.
-- Rollback: không cần vì chỉ SELECT và biến bảng trong phiên; không DROP/restore/reset DB.
:on error exit
SET NOCOUNT ON;
SET XACT_ABORT ON;

-- Định danh instance và phiên bản thực tế, không suy đoán từ tên container/port.
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) AS server_name,
       CONVERT(nvarchar(128),SERVERPROPERTY('ProductVersion')) AS sql_version;

-- Tổng kỳ vọng từ manifest v3; bảng bootstrap_installation không thuộc 139 bảng nghiệp vụ.
DECLARE @targets TABLE(database_name sysname,expected_tables int,expected_columns int,expected_seed_rows bigint);
INSERT @targets VALUES
(N'tnenglish',22,148,21),
(N'tnenglish_auth',2,27,0),
(N'tnenglish_dictation',19,128,17),
(N'tnenglish_shadowing',21,184,13),
(N'tnenglish_vocabulary',29,263,8724),
(N'tnenglish_speaking',23,240,51),
(N'tnenglish_reading',11,91,31),
(N'tnenglish_writing',12,114,31);

-- Kiểm tra đủ tám DB ONLINE trước khi đọc metadata từng DB; không bootstrap tự động.
IF EXISTS(SELECT 1 FROM @targets t LEFT JOIN sys.databases d ON d.name=t.database_name
          WHERE d.database_id IS NULL OR d.state<>0 OR HAS_DBACCESS(t.database_name)<>1)
 THROW 51167,N'Thiếu DB, DB không ONLINE hoặc không truy cập được; dừng xác minh.',1;

-- Đếm chính xác COUNT_BIG từng bảng (không dùng row estimate), kiểm tra marker và constraint/index.
DECLARE @db sysname,@tables int,@columns int,@rows bigint,@sql nvarchar(max);
DECLARE inventory CURSOR LOCAL FAST_FORWARD FOR SELECT database_name,expected_tables,expected_columns,expected_seed_rows FROM @targets;
OPEN inventory;
FETCH NEXT FROM inventory INTO @db,@tables,@columns,@rows;
WHILE @@FETCH_STATUS=0
BEGIN
 SET @sql=N'USE '+QUOTENAME(@db)+N';
 IF OBJECT_ID(N''dbo.bootstrap_installation'',N''U'') IS NULL
  THROW 51167,N''Thiếu marker v3; không xác nhận bootstrap.'',1;
 IF (SELECT COUNT(*) FROM dbo.bootstrap_installation WHERE package_id=N''tnenglish-clean-20261201_v3'' AND status=N''READY'')<>1
  THROW 51167,N''Marker không READY đúng v3.'',1;
 DECLARE @actual_tables int=(SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N''bootstrap_installation'');
 DECLARE @actual_columns int=(SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id WHERE t.is_ms_shipped=0 AND t.name<>N''bootstrap_installation'');
 DECLARE @actual_rows bigint=0,@table sysname,@schema sysname,@count bigint,@count_sql nvarchar(max);
 DECLARE table_rows CURSOR LOCAL FAST_FORWARD FOR SELECT s.name,t.name FROM sys.tables t JOIN sys.schemas s ON s.schema_id=t.schema_id WHERE t.is_ms_shipped=0 AND t.name<>N''bootstrap_installation'';
 OPEN table_rows;
 FETCH NEXT FROM table_rows INTO @schema,@table;
 WHILE @@FETCH_STATUS=0
 BEGIN
  SET @count=0;
  SET @count_sql=N''SELECT @r=COUNT_BIG(*) FROM ''+QUOTENAME(@schema)+N''.''+QUOTENAME(@table);
  EXEC sys.sp_executesql @count_sql,N''@r bigint OUTPUT'',@r=@count OUTPUT;
  SET @actual_rows+=@count;
  FETCH NEXT FROM table_rows INTO @schema,@table;
 END;
 CLOSE table_rows;
 DEALLOCATE table_rows;
 SELECT DB_NAME() AS database_name,@actual_tables AS application_tables,@actual_columns AS application_columns,@actual_rows AS seed_rows,
  (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) AS invalid_fk,
  (SELECT COUNT(*) FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) AS invalid_check,
  (SELECT COUNT(*) FROM sys.indexes WHERE is_disabled=1 OR is_hypothetical=1) AS invalid_indexes,
  (SELECT COUNT(*) FROM sys.indexes WHERE has_filter=1) AS filtered_indexes;
 IF @actual_tables<>@t OR @actual_columns<>@c OR @actual_rows<>@r
  THROW 51167,N''Tổng schema/seed không khớp manifest v3; chỉ hợp lệ trước khi bật writer.'',1;
 IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1)
  OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1)
  OR EXISTS(SELECT 1 FROM sys.indexes WHERE is_disabled=1 OR is_hypothetical=1)
  THROW 51167,N''Constraint/index chưa ở trạng thái hợp lệ.'',1;';
 EXEC sys.sp_executesql @sql,N'@t int,@c int,@r bigint',@t=@tables,@c=@columns,@r=@rows;
 FETCH NEXT FROM inventory INTO @db,@tables,@columns,@rows;
END;
CLOSE inventory;
DEALLOCATE inventory;

-- Xác minh riêng filtered index từng chặn v2 vì ANSI_PADDING OFF; không tạo lại index trong script này.
IF NOT EXISTS(SELECT 1 FROM tnenglish_dictation.sys.indexes
 WHERE name=N'UX_audio_review_active' AND has_filter=1 AND is_disabled=0)
 THROW 51167,N'Thiếu filtered index Dictation từng lỗi ở v2.',1;
SELECT N'VERIFIED_FRESH_V3' AS verification,N'139 tables / 1195 columns / 8888 seed rows' AS manifest_totals;
-- Xác minh rerun: chạy lại dispatcher 166 riêng, rồi chạy lại file này trước khi bật ứng dụng.
-- Script này không tự gọi dispatcher và không xác minh backup hay DB production.
