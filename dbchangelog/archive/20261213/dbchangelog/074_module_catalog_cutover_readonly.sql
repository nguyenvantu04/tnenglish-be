-- 074: Bằng chứng gọn trước/sau cutover 065/066, CHỈ ĐỌC cả bốn module.
-- Không chứa tài khoản, ghi âm cá nhân, token hay nội dung transcript; không ghi schema/dữ liệu.
SET NOCOUNT ON;
-- Đường dẫn máy chủ và trạng thái quiescence phải được xác nhận trước khi snapshot.
SELECT CONVERT(varchar(150),SERVERPROPERTY('InstanceDefaultBackupPath')) AS backup_directory;
SELECT (SELECT COUNT_BIG(*) FROM tnenglish_dictation.dbo.dictation_lessons WHERE status=N'PROCESSING') processing_dictation,
 (SELECT COUNT_BIG(*) FROM tnenglish_shadowing.dbo.shadowing_attempts WHERE status=N'PENDING') pending_shadowing;
-- Danh sách đầy đủ media catalog để đối chiếu filesystem, không đọc media attempt của học viên.
SELECT DISTINCT CONVERT(varchar(150),url) catalog_media FROM (
 SELECT audio_url url FROM tnenglish_dictation.dbo.dictation_lessons UNION ALL
 SELECT thumbnail_url FROM tnenglish_dictation.dbo.dictation_lessons UNION ALL
 SELECT audio_url FROM tnenglish_dictation.dbo.dictation_sentences) x WHERE url IS NOT NULL ORDER BY catalog_media;
-- Giữ số lượng/ID lịch sử và liên kết, phát hiện orphan trước cutover.
SELECT COUNT_BIG(*) attempts,MIN(id) min_id,MAX(id) max_id,COUNT(DISTINCT sentence_id) practiced_sentences,COUNT(DISTINCT lesson_id) practiced_lessons FROM tnenglish_shadowing.dbo.shadowing_attempts;
SELECT COUNT_BIG(*) source_orphan_attempts FROM tnenglish_shadowing.dbo.shadowing_attempts a LEFT JOIN tnenglish_dictation.dbo.dictation_sentences s ON s.id=a.sentence_id AND s.lesson_id=a.lesson_id WHERE s.id IS NULL;
SELECT (SELECT COUNT_BIG(*) FROM tnenglish_dictation.dbo.dictation_lessons) dictation_lessons,(SELECT COUNT_BIG(*) FROM tnenglish_dictation.dbo.dictation_sentences) dictation_sentences;
SELECT (SELECT COUNT_BIG(*) FROM tnenglish_vocabulary.dbo.vocabulary_collection_topics) vocabulary_links,(SELECT COUNT_BIG(*) FROM tnenglish_dictation.dbo.dictation_lesson_topics) dictation_links;
-- Kiểm tra bảng danh mục local bằng SQL động để chạy được cả khi chưa tạo bảng.
DECLARE @db sysname,@sql nvarchar(max);
DECLARE modules CURSOR LOCAL FAST_FORWARD FOR SELECT N'tnenglish_vocabulary' UNION ALL SELECT N'tnenglish_dictation' UNION ALL SELECT N'tnenglish_shadowing' UNION ALL SELECT N'tnenglish_speaking';
OPEN modules;FETCH NEXT FROM modules INTO @db;
WHILE @@FETCH_STATUS=0
BEGIN
 SET @sql=N'USE '+QUOTENAME(@db)+N'; SELECT CONVERT(varchar(30),DB_NAME()) module_db,OBJECT_ID(N''dbo.module_topics'',N''U'') table_id;
 IF OBJECT_ID(N''dbo.module_topics'',N''U'') IS NOT NULL SELECT id,CONVERT(varchar(60),name_en) name_en,is_active,topic_version FROM dbo.module_topics ORDER BY id;';
 EXEC sys.sp_executesql @sql;
 FETCH NEXT FROM modules INTO @db;
END;
CLOSE modules;DEALLOCATE modules;
-- Kiểm tra fidelity của bản sao nếu đã có. Không so nội dung tương lai với Dictation đã sở hữu độc lập.
IF OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_sentences',N'U') IS NOT NULL
 EXEC(N'SELECT (SELECT COUNT_BIG(*) FROM tnenglish_shadowing.dbo.shadowing_lessons) shadowing_lessons,(SELECT COUNT_BIG(*) FROM tnenglish_shadowing.dbo.shadowing_sentences) shadowing_sentences;
 SELECT COUNT_BIG(*) local_orphan_attempts FROM tnenglish_shadowing.dbo.shadowing_attempts a LEFT JOIN tnenglish_shadowing.dbo.shadowing_sentences s ON s.id=a.sentence_id AND s.lesson_id=a.lesson_id WHERE s.id IS NULL;');
-- Backup evidence chỉ tên DB/checksum/copy-only/ngày kết thúc, không đọc nội dung backup.
SELECT CONVERT(varchar(30),database_name) database_name,backup_finish_date,has_backup_checksums,is_copy_only
 FROM msdb.dbo.backupset WHERE backup_set_id IN(SELECT MAX(backup_set_id) FROM msdb.dbo.backupset WHERE database_name IN(N'tnenglish',N'tnenglish_vocabulary',N'tnenglish_dictation',N'tnenglish_shadowing',N'tnenglish_speaking') GROUP BY database_name) ORDER BY database_name;
-- Xác minh: các SELECT là bằng chứng; rollback không cần vì không có lệnh ghi.
