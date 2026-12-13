-- Kiểm tra chỉ đọc trước/sau tách danh mục và kho bài Shadowing; không chứa dữ liệu tài khoản/ghi âm.
SET NOCOUNT ON;
-- Preflight: không được chuyển đổi khi còn bài/attempt đang xử lý; backup nằm trên SQL Server.
SELECT SERVERPROPERTY('InstanceDefaultBackupPath') AS server_backup_directory;
SELECT COUNT_BIG(*) processing_dictation FROM tnenglish_dictation.dbo.dictation_lessons WHERE status=N'PROCESSING';
SELECT COUNT_BIG(*) pending_shadowing FROM tnenglish_shadowing.dbo.shadowing_attempts WHERE status=N'PENDING';
-- Media inventory: xác nhận tất cả đường dẫn nội bộ đều có file riêng trước khi đổi namespace.
SELECT id,audio_url,thumbnail_url FROM tnenglish_dictation.dbo.dictation_lessons ORDER BY id;
SELECT DISTINCT audio_url FROM tnenglish_dictation.dbo.dictation_sentences WHERE audio_url IS NOT NULL;
-- Xác minh hiện trạng cutover qua truy vấn động để script vẫn chạy khi chưa có bảng mới.
DECLARE @db sysname,@sql nvarchar(max);
DECLARE modules CURSOR LOCAL FAST_FORWARD FOR SELECT N'tnenglish_vocabulary' UNION ALL SELECT N'tnenglish_dictation' UNION ALL SELECT N'tnenglish_speaking' UNION ALL SELECT N'tnenglish_shadowing';
OPEN modules; FETCH NEXT FROM modules INTO @db;
WHILE @@FETCH_STATUS=0
BEGIN
 SET @sql=N'USE '+QUOTENAME(@db)+N'; SELECT DB_NAME() module_database,OBJECT_ID(N''dbo.module_topics'',N''U'') local_topics_table; IF OBJECT_ID(N''dbo.module_topics'',N''U'') IS NOT NULL SELECT id,name,name_en,is_active,topic_version FROM dbo.module_topics ORDER BY id;';
 EXEC sys.sp_executesql @sql;
 FETCH NEXT FROM modules INTO @db;
END;
CLOSE modules; DEALLOCATE modules;
-- Snapshot chỉ số lịch sử, không truy vấn nội dung cá nhân.
SELECT COUNT_BIG(*) attempts,MIN(id) min_attempt,MAX(id) max_attempt FROM tnenglish_shadowing.dbo.shadowing_attempts;
IF OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_sentences',N'U') IS NOT NULL
 EXEC(N'SELECT COUNT_BIG(*) orphan_attempts FROM tnenglish_shadowing.dbo.shadowing_attempts a LEFT JOIN tnenglish_shadowing.dbo.shadowing_sentences s ON s.id=a.sentence_id AND s.lesson_id=a.lesson_id WHERE s.id IS NULL; SELECT COUNT_BIG(*) shadowing_lessons FROM tnenglish_shadowing.dbo.shadowing_lessons; SELECT COUNT_BIG(*) shadowing_sentences FROM tnenglish_shadowing.dbo.shadowing_sentences;');
-- Verification: các SELECT trên là bằng chứng; rollback không cần vì không có ghi dữ liệu.
