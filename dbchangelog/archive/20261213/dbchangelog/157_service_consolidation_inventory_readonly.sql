-- 157 — Kiểm kê CHỈ ĐỌC trước/sau hợp nhất deployment; không phải migration hay bootstrap.
-- Mục đích: xác nhận ĐÚNG SQL Server, tám database và quyền sở hữu module trước khi đổi kết nối.
-- Chạy bằng sqlcmd -b trên đúng môi trường. Không xuất row tài khoản/token/bài làm/provider secret.
-- Không tạo/sửa/xóa bảng hoặc dữ liệu. Không đưa kết quả riêng tư vào repository.
-- Rollback: không cần hoàn tác vì script chỉ SELECT; không tự DROP/restore/reset DB nào.
SET NOCOUNT ON;
SET XACT_ABORT ON;

-- Xác minh định danh máy SQL thực tế; dùng server_name làm DB_EXPECTED_SERVER của deployment mới.
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) AS server_name,
       CONVERT(nvarchar(128),SERVERPROPERTY('ProductVersion')) AS sql_version;

-- Bản đồ cố định deployment → module → database; ID nội dung/lịch sử không bị đổi theo tên service.
DECLARE @targets TABLE(deployment sysname,module_name sysname,database_name sysname,sentinel sysname);
INSERT @targets VALUES
(N'identity-service',N'identity',N'tnenglish_auth',N'users'),
(N'platform-service',N'platform',N'tnenglish',N'premium_payments'),
(N'listening-service',N'dictation',N'tnenglish_dictation',N'dictation_lessons'),
(N'listening-service',N'shadowing',N'tnenglish_shadowing',N'shadowing_lessons'),
(N'vocabulary-service',N'vocabulary',N'tnenglish_vocabulary',N'vocabulary_sets'),
(N'literacy-service',N'reading',N'tnenglish_reading',N'reading_lessons'),
(N'literacy-service',N'writing',N'tnenglish_writing',N'writing_lessons'),
(N'speaking-service',N'speaking',N'tnenglish_speaking',N'speaking_scenarios');

-- Preflight toàn bộ đích TRƯỚC kiểm kê từng DB; không suy ra DB tồn tại từ tên container Docker.
IF EXISTS(SELECT 1 FROM @targets t LEFT JOIN sys.databases d ON d.name=t.database_name
          WHERE d.database_id IS NULL OR d.state<>0 OR HAS_DBACCESS(t.database_name)<>1)
BEGIN
 SELECT t.*,d.state_desc,HAS_DBACCESS(t.database_name) AS has_access
 FROM @targets t LEFT JOIN sys.databases d ON d.name=t.database_name;
 THROW 51157,N'Thiếu DB, DB không ONLINE hoặc không có quyền truy cập; dừng đổi deployment.',1;
END;

-- Row count từ metadata; không phải hash nội dung hoặc bằng chứng backup đã khôi phục được.
-- Muốn so sánh trước/sau chính xác phải drain writer/job; thay đổi count khi đang học là bình thường.
DECLARE @deployment sysname,@module sysname,@db sysname,@sentinel sysname,@sql nvarchar(max);
DECLARE inventory CURSOR LOCAL FAST_FORWARD FOR SELECT deployment,module_name,database_name,sentinel FROM @targets ORDER BY deployment,module_name;
OPEN inventory;
FETCH NEXT FROM inventory INTO @deployment,@module,@db,@sentinel;
WHILE @@FETCH_STATUS=0
BEGIN
 SET @sql=N'USE '+QUOTENAME(@db)+N';
 IF OBJECT_ID(N''dbo.''+@sentinel,N''U'') IS NULL THROW 51157,N''Sai schema của module; dừng để kiểm tra DB nguồn.'',1;
 SELECT @deployment AS deployment,@module AS module_name,DB_NAME() AS database_name,
        s.name AS schema_name,t.name AS table_name,
        COALESCE((SELECT SUM(p.rows) FROM sys.partitions p WHERE p.object_id=t.object_id AND p.index_id IN(0,1)),0) AS approximate_rows,
        (SELECT COUNT(*) FROM sys.columns c WHERE c.object_id=t.object_id) AS column_count,
        (SELECT COUNT(*) FROM sys.foreign_keys fk WHERE fk.parent_object_id=t.object_id AND (fk.is_disabled=1 OR fk.is_not_trusted=1)) AS disabled_or_untrusted_fk
 FROM sys.tables t JOIN sys.schemas s ON s.schema_id=t.schema_id WHERE t.is_ms_shipped=0 ORDER BY s.name,t.name;
 -- Fingerprint cấu trúc cột để phát hiện nối nhầm schema; không thay thế kiểm tra FK/index/default/CHECK.
 SELECT @module AS module_name,DB_NAME() AS database_name,
 HASHBYTES(''SHA2_256'',CONVERT(varbinary(max),(
   SELECT s.name AS schema_name,t.name AS table_name,c.column_id,c.name AS column_name,
          ty.name AS type_name,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity
   FROM sys.tables t JOIN sys.schemas s ON s.schema_id=t.schema_id JOIN sys.columns c ON c.object_id=t.object_id
   JOIN sys.types ty ON ty.user_type_id=c.user_type_id
   WHERE t.is_ms_shipped=0 ORDER BY s.name,t.name,c.column_id FOR JSON PATH,INCLUDE_NULL_VALUES))) AS column_schema_sha256;';
 EXEC sys.sp_executesql @sql,N'@deployment sysname,@module sysname,@sentinel sysname',@deployment,@module,@sentinel;
 FETCH NEXT FROM inventory INTO @deployment,@module,@db,@sentinel;
END;
CLOSE inventory;
DEALLOCATE inventory;

-- Verification cuối: bản đồ đầy đủ để operator đối chiếu với cấu hình từng module.
SELECT deployment,module_name,database_name,sentinel FROM @targets ORDER BY deployment,module_name;
-- Không có thay đổi schema/catalog nên không refresh snapshot bootstrap chỉ để đổi tên container.
-- Nếu thực hiện migration dữ liệu/schema về sau phải có SQL số mới + snapshot/bootstrap version mới.
