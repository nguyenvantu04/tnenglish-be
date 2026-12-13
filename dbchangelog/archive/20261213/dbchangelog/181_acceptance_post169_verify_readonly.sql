-- 181 - Xác minh CHỈ ĐỌC SQL nghiệm thu v3 sau migration security_version 169.
-- Không đổi marker bootstrap v3 thành v4, không chạy lại seed, không reset dữ liệu.
-- Số dòng được phép khác bootstrap vì đã có tài khoản/bài làm nghiệm thu.
-- Rollback: không cần, chỉ SELECT, biến bảng và con trỏ trong phiên.
:on error exit
SET NOCOUNT ON;
SET XACT_ABORT ON;

-- Guard đúng instance nghiệm thu tác vụ, không tự sửa guard để dùng production.
IF CONVERT(nvarchar(128),SERVERPROPERTY('ServerName'))<>N'tnenglish-consolidation-smoke-v3'
 THROW 51181,N'Chỉ cho phép SQL instance nghiệm thu task-owned.',1;
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) AS server_name,
       CONVERT(nvarchar(128),SERVERPROPERTY('ProductVersion')) AS sql_version;

-- Schema kỳ vọng giữ nguyên v3, chỉ Auth tăng 27 thành 28 cột sau migration 169.
DECLARE @targets TABLE(database_name sysname,expected_tables int,expected_columns int);
INSERT @targets VALUES
(N'tnenglish',22,148),(N'tnenglish_auth',2,28),
(N'tnenglish_dictation',19,128),(N'tnenglish_shadowing',21,184),
(N'tnenglish_vocabulary',29,263),(N'tnenglish_speaking',23,240),
(N'tnenglish_reading',11,91),(N'tnenglish_writing',12,114);

-- Không tự tạo hoặc sửa DB không ONLINE/không truy cập được.
IF EXISTS(SELECT 1 FROM @targets t LEFT JOIN sys.databases d ON d.name=t.database_name
 WHERE d.database_id IS NULL OR d.state<>0 OR HAS_DBACCESS(t.database_name)<>1)
 THROW 51181,N'Thiếu DB ONLINE hoặc không truy cập được.',1;

-- Marker v3 phải còn nguyên, metadata và constraint/index tám DB đều được đối chiếu.
DECLARE @db sysname,@tables int,@columns int,@sql nvarchar(max);
DECLARE inventory CURSOR LOCAL FAST_FORWARD FOR SELECT database_name,expected_tables,expected_columns FROM @targets;
OPEN inventory;
FETCH NEXT FROM inventory INTO @db,@tables,@columns;
WHILE @@FETCH_STATUS=0
BEGIN
 SET @sql=N'USE '+QUOTENAME(@db)+N';
 IF OBJECT_ID(N''dbo.bootstrap_installation'',N''U'') IS NULL
  THROW 51181,N''Thiếu marker v3.'',1;
 IF (SELECT COUNT(*) FROM dbo.bootstrap_installation WHERE package_id=N''tnenglish-clean-20261201_v3'' AND status=N''READY'')<>1
  THROW 51181,N''Marker không READY đúng v3.'',1;
 DECLARE @actual_tables int=(SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N''bootstrap_installation'');
 DECLARE @actual_columns int=(SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id WHERE t.is_ms_shipped=0 AND t.name<>N''bootstrap_installation'');
 SELECT DB_NAME() AS database_name,@actual_tables AS application_tables,@actual_columns AS application_columns,
  (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) AS invalid_fk,
  (SELECT COUNT(*) FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) AS invalid_check,
  (SELECT COUNT(*) FROM sys.indexes WHERE is_disabled=1 OR is_hypothetical=1) AS invalid_indexes;
 IF @actual_tables<>@t OR @actual_columns<>@c
  THROW 51181,N''Schema sau migration 169 không khớp.'',1;
 IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1)
  OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1)
  OR EXISTS(SELECT 1 FROM sys.indexes WHERE is_disabled=1 OR is_hypothetical=1)
  THROW 51181,N''Constraint/index không hợp lệ.'',1;';
 EXEC sys.sp_executesql @sql,N'@t int,@c int',@t=@tables,@c=@columns;
 FETCH NEXT FROM inventory INTO @db,@tables,@columns;
END;
CLOSE inventory;
DEALLOCATE inventory;

-- Xác minh cột, default và CHECK trusted, không xuất ID hay dữ liệu tài khoản.
IF NOT EXISTS(SELECT 1 FROM tnenglish_auth.sys.columns c JOIN tnenglish_auth.sys.tables t ON t.object_id=c.object_id
 JOIN tnenglish_auth.sys.default_constraints d ON d.object_id=c.default_object_id
 WHERE t.name=N'users' AND c.name=N'security_version' AND c.system_type_id=127 AND c.is_nullable=0
 AND REPLACE(REPLACE(REPLACE(d.definition,N'(',N''),N')',N''),N' ',N'')=N'0')
 THROW 51181,N'Thiếu security_version bigint NOT NULL/default 0.',1;
IF NOT EXISTS(SELECT 1 FROM tnenglish_auth.sys.check_constraints
 WHERE name=N'CK_users_security_version' AND is_disabled=0 AND is_not_trusted=0)
 THROW 51181,N'Thiếu CHECK security_version trusted.',1;
IF EXISTS(SELECT 1 FROM tnenglish_auth.dbo.users WHERE security_version<0)
 THROW 51181,N'Có phiên bản bảo mật âm.',1;

-- Filtered index Dictation từng chặn bootstrap v2 vẫn phải hiện diện.
IF NOT EXISTS(SELECT 1 FROM tnenglish_dictation.sys.indexes
 WHERE name=N'UX_audio_review_active' AND has_filter=1 AND is_disabled=0)
 THROW 51181,N'Thiếu filtered index Dictation.',1;
SELECT N'VERIFIED_POST169_V3_METADATA' AS verification,
 N'139 tables / 1196 columns; original v3 markers retained; no row-total assertion' AS coverage;
