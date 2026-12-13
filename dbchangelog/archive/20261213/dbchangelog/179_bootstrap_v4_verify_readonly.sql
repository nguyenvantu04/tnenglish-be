-- 179 - Xác minh CHỈ ĐỌC gói v4 trên SQL Server mới, trước khi ứng dụng ghi dữ liệu.
-- Không tạo/sửa/xóa schema hoặc dữ liệu, không dùng để nâng cấp DB đang dùng.
-- Chỉ xuất metadata và tổng số dòng, không xuất tài khoản, token hoặc secret.
-- Rollback: không cần vì chỉ SELECT, biến bảng và con trỏ trong phiên.
:on error exit
SET NOCOUNT ON;
SET XACT_ABORT ON;

-- Định danh instance thực tế để operator đối chiếu trước khi chấp nhận bằng chứng.
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) AS server_name,
       CONVERT(nvarchar(128),SERVERPROPERTY('ProductVersion')) AS sql_version;

-- Tổng kỳ vọng lấy từ manifest v4, không tính bảng marker vào schema nghiệp vụ.
DECLARE @targets TABLE(database_name sysname,expected_tables int,expected_columns int,expected_seed_rows bigint);
INSERT @targets VALUES
(N'tnenglish',22,148,21),(N'tnenglish_auth',2,28,0),
(N'tnenglish_dictation',19,128,17),(N'tnenglish_shadowing',21,184,13),
(N'tnenglish_vocabulary',29,263,8724),(N'tnenglish_speaking',23,240,51),
(N'tnenglish_reading',11,91,31),(N'tnenglish_writing',12,114,31);

-- Không tự tạo hoặc sửa DB thiếu, không chấp nhận trạng thái offline/không truy cập được.
IF EXISTS(SELECT 1 FROM @targets t LEFT JOIN sys.databases d ON d.name=t.database_name
          WHERE d.database_id IS NULL OR d.state<>0 OR HAS_DBACCESS(t.database_name)<>1)
 THROW 51179,N'Thiếu DB ONLINE hoặc không truy cập được.',1;

-- Kiểm tra marker đúng v4, đếm dòng thực, kiểm tra schema và constraint/index từng DB.
DECLARE @db sysname,@tables int,@columns int,@rows bigint,@sql nvarchar(max);
DECLARE inventory CURSOR LOCAL FAST_FORWARD FOR
 SELECT database_name,expected_tables,expected_columns,expected_seed_rows FROM @targets;
OPEN inventory;
FETCH NEXT FROM inventory INTO @db,@tables,@columns,@rows;
WHILE @@FETCH_STATUS=0
BEGIN
 SET @sql=N'USE '+QUOTENAME(@db)+N';
 IF OBJECT_ID(N''dbo.bootstrap_installation'',N''U'') IS NULL
  THROW 51179,N''Thiếu marker v4.'',1;
 IF (SELECT COUNT(*) FROM dbo.bootstrap_installation WHERE package_id=N''tnenglish-clean-20261202_v4'' AND status=N''READY'')<>1
  THROW 51179,N''Marker không READY đúng v4.'',1;
 DECLARE @actual_tables int=(SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N''bootstrap_installation'');
 DECLARE @actual_columns int=(SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id WHERE t.is_ms_shipped=0 AND t.name<>N''bootstrap_installation'');
 DECLARE @actual_rows bigint=0,@table sysname,@schema sysname,@count bigint,@count_sql nvarchar(max);
 DECLARE table_rows CURSOR LOCAL FAST_FORWARD FOR
  SELECT s.name,t.name FROM sys.tables t JOIN sys.schemas s ON s.schema_id=t.schema_id WHERE t.is_ms_shipped=0 AND t.name<>N''bootstrap_installation'';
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
  (SELECT COUNT(*) FROM sys.indexes WHERE is_disabled=1 OR is_hypothetical=1) AS invalid_indexes;
 IF @actual_tables<>@t OR @actual_columns<>@c OR @actual_rows<>@r
  THROW 51179,N''Schema/seed không khớp manifest v4. Chỉ dùng trước khi bật writer.'',1;
 IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1)
  OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1)
  OR EXISTS(SELECT 1 FROM sys.indexes WHERE is_disabled=1 OR is_hypothetical=1)
  THROW 51179,N''Constraint/index không hợp lệ.'',1;';
 EXEC sys.sp_executesql @sql,N'@t int,@c int,@r bigint',@t=@tables,@c=@columns,@r=@rows;
 FETCH NEXT FROM inventory INTO @db,@tables,@columns,@rows;
END;
CLOSE inventory;
DEALLOCATE inventory;

-- Xác minh cột phiên bản bảo mật và CHECK trusted mới, không đọc nội dung người dùng.
IF NOT EXISTS(SELECT 1 FROM tnenglish_auth.sys.columns c JOIN tnenglish_auth.sys.tables t ON t.object_id=c.object_id
 WHERE t.name=N'users' AND c.name=N'security_version' AND c.system_type_id=127 AND c.is_nullable=0)
 THROW 51179,N'Thiếu cột security_version bigint NOT NULL.',1;
IF NOT EXISTS(SELECT 1 FROM tnenglish_auth.sys.check_constraints
 WHERE name=N'CK_users_security_version' AND is_disabled=0 AND is_not_trusted=0)
 THROW 51179,N'Thiếu CHECK security_version trusted.',1;

-- Filtered index từng chặn v2 vẫn bắt buộc hiện diện trong gói mới.
IF NOT EXISTS(SELECT 1 FROM tnenglish_dictation.sys.indexes
 WHERE name=N'UX_audio_review_active' AND has_filter=1 AND is_disabled=0)
 THROW 51179,N'Thiếu filtered index Dictation.',1;
SELECT N'VERIFIED_FRESH_V4' AS verification,N'139 tables / 1196 columns / 8888 seed rows' AS manifest_totals;
