-- Kiểm kê chỉ đọc trước khi tách danh mục theo tính năng; không thay đổi dữ liệu/schema.
SET NOCOUNT ON;
-- Xác định các DB local và bảng đang sở hữu danh mục, liên kết và nội dung học.
SELECT name, state_desc FROM sys.databases WHERE name LIKE N'tnenglish%' ORDER BY name;
DECLARE @db sysname, @sql nvarchar(max);
DECLARE databases CURSOR LOCAL FAST_FORWARD FOR
 SELECT name FROM sys.databases WHERE name LIKE N'tnenglish%' AND state_desc=N'ONLINE';
OPEN databases; FETCH NEXT FROM databases INTO @db;
WHILE @@FETCH_STATUS=0
BEGIN
 -- Đọc tên bảng/cột liên quan; không lấy tài khoản, thông tin cá nhân hay khóa bí mật.
 SET @sql=N'SELECT '+QUOTENAME(@db,'''')+N' AS database_name,t.name AS table_name,c.name AS column_name,ty.name AS type_name,c.max_length,c.is_nullable,c.is_identity
 FROM '+QUOTENAME(@db)+N'.sys.tables t JOIN '+QUOTENAME(@db)+N'.sys.columns c ON c.object_id=t.object_id
 JOIN '+QUOTENAME(@db)+N'.sys.types ty ON ty.user_type_id=c.user_type_id
 WHERE t.name IN (N''topics'',N''topic_sync_state'',N''categories'',N''vocabulary_collection_topics'',N''dictation_lesson_topics'',N''speaking_scenarios'',N''speaking_scenario_versions'') ORDER BY t.name,c.column_id;';
 EXEC sys.sp_executesql @sql;
 -- Số lượng hiện tại và tên chủ đề phục vụ đối chiếu; không suy diễn mapping từ tên giống nhau.
 SET @sql=N'USE '+QUOTENAME(@db)+N'; IF OBJECT_ID(N''dbo.topics'',N''U'') IS NOT NULL SELECT DB_NAME() AS database_name,* FROM dbo.topics ORDER BY id;
 IF OBJECT_ID(N''dbo.vocabulary_collection_topics'',N''U'') IS NOT NULL SELECT DB_NAME() AS database_name,COUNT_BIG(*) AS collection_topic_links FROM dbo.vocabulary_collection_topics;
 IF OBJECT_ID(N''dbo.dictation_lesson_topics'',N''U'') IS NOT NULL SELECT DB_NAME() AS database_name,lesson_id,topic_id,version FROM dbo.dictation_lesson_topics ORDER BY lesson_id;
 IF OBJECT_ID(N''dbo.speaking_scenarios'',N''U'') IS NOT NULL SELECT DB_NAME() AS database_name,id,title,topic_ids_json,status FROM dbo.speaking_scenarios ORDER BY id;';
 EXEC sys.sp_executesql @sql;
 FETCH NEXT FROM databases INTO @db;
END;
CLOSE databases; DEALLOCATE databases;
-- Verification: tập kết quả phía trên là pre-image chỉ đọc. Rollback: không cần vì không có ghi.
