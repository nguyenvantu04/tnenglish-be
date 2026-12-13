-- Mục đích: đối chiếu chỉ đọc dữ liệu học hiện có với phạm vi docker/sqlserver/init-databases.sql.
-- Không thay đổi schema/dữ liệu, không chạy init/seed, không đọc nội dung cá nhân hay bí mật.
-- Mỗi bảng được đếm chính xác bằng COUNT_BIG; bảng thiếu trả NULL thay vì giả định 0.
-- Rollback: không cần vì script chỉ SELECT; không có thay đổi cần hoàn tác.
SET NOCOUNT ON;
DECLARE @db sysname, @tbl sysname, @sql nvarchar(max);
DECLARE catalogs CURSOR LOCAL FAST_FORWARD FOR
SELECT db_name, table_name FROM (VALUES
 (N'tnenglish_vocabulary',N'vocabulary_sets'),
 (N'tnenglish_vocabulary',N'word_sets'),
 (N'tnenglish_vocabulary',N'vocabularies'),
 (N'tnenglish_vocabulary',N'vocabulary_set_categories'),
 (N'tnenglish_vocabulary',N'vocabulary_collection_topics'),
 (N'tnenglish_speaking',N'speaking_scenarios'),
 (N'tnenglish_speaking',N'speaking_scenario_versions'),
 (N'tnenglish_reading',N'reading_lessons'),
 (N'tnenglish_reading',N'reading_lesson_versions'),
 (N'tnenglish_writing',N'writing_lessons'),
 (N'tnenglish_writing',N'writing_lesson_versions')
) AS targets(db_name,table_name);
OPEN catalogs;
FETCH NEXT FROM catalogs INTO @db,@tbl;
WHILE @@FETCH_STATUS=0
BEGIN
 -- Xác minh DB/bảng tồn tại trước khi đọc; chỉ identifier từ danh sách cố định được ghép SQL.
 IF DB_ID(@db) IS NULL
  SELECT @db AS database_name,@tbl AS table_name,CAST(NULL AS bigint) AS row_count,N'DATABASE_MISSING' AS state;
 ELSE IF OBJECT_ID(QUOTENAME(@db)+N'.dbo.'+QUOTENAME(@tbl),N'U') IS NULL
  SELECT @db AS database_name,@tbl AS table_name,CAST(NULL AS bigint) AS row_count,N'TABLE_MISSING' AS state;
 ELSE
 BEGIN
  SET @sql=N'SELECT @database AS database_name,@table AS table_name,COUNT_BIG(*) AS row_count,N''AVAILABLE'' AS state FROM '+QUOTENAME(@db)+N'.dbo.'+QUOTENAME(@tbl)+N';';
  EXEC sys.sp_executesql @sql,N'@database sysname,@table sysname',@database=@db,@table=@tbl;
 END;
 FETCH NEXT FROM catalogs INTO @db,@tbl;
END;
CLOSE catalogs;
DEALLOCATE catalogs;
-- Kết quả từng bảng ở trên chính là truy vấn xác minh; không phải snapshot nhất quán nếu có cập nhật đồng thời.
