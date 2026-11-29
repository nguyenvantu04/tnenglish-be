/* Kiểm tra CHỈ ĐỌC tham chiếu mềm và đường dẫn trước xóa danh mục theo yêu cầu chủ dự án.
   Không sao lưu payload/transcript/kết quả, chỉ xuất ID, số lượng, hash và đường dẫn cần kiểm tra.
   Rollback: không cần, mọi câu lệnh chỉ SELECT metadata/dữ liệu hiện có. */
SET NOCOUNT ON;
-- Chi tiết câu/kết quả để khóa đúng số lượng và thu thập file riêng của bài.
SELECT 'dictation' module,lesson_id,COUNT(*) sentence_count FROM tnenglish_dictation.dbo.dictation_sentences GROUP BY lesson_id;
SELECT 'shadowing' module,lesson_id,COUNT(*) sentence_count FROM tnenglish_shadowing.dbo.shadowing_sentences GROUP BY lesson_id;
SELECT 'dictation_sentence' kind,id,lesson_id,audio_url FROM tnenglish_dictation.dbo.dictation_sentences WHERE audio_url IS NOT NULL;
SELECT 'shadowing_sentence' kind,id,lesson_id,audio_url FROM tnenglish_shadowing.dbo.shadowing_sentences WHERE audio_url IS NOT NULL;
SELECT 'shadowing_attempt' kind,id,lesson_id,sentence_id,audio_url,status FROM tnenglish_shadowing.dbo.shadowing_attempts;
-- Chỉ kiểm tra số lượng orphan; không mở rộng xóa sang lịch sử không xác định được bài.
SELECT 'dictation_result_orphans' kind,COUNT(*) count FROM tnenglish_dictation.dbo.dictation_results r LEFT JOIN tnenglish_dictation.dbo.dictation_sentences s ON r.sentence_id=s.id WHERE s.id IS NULL;
SELECT 'shadowing_attempt_orphans' kind,COUNT(*) count FROM tnenglish_shadowing.dbo.shadowing_attempts a LEFT JOIN tnenglish_shadowing.dbo.shadowing_lessons l ON a.lesson_id=l.id WHERE l.id IS NULL;
-- Registry immutable chỉ dùng cho hai danh mục; lấy đường dẫn vault từ JSON, không xuất nội dung lời đọc.
SELECT 'shared_link' kind,module,lesson_id,version_id FROM tnenglish_dictation.dbo.practice_content_links;
SELECT 'shared_version' kind,id,origin_module,origin_lesson_id,JSON_VALUE(payload,'$.audioUrl') audio_url,JSON_VALUE(payload,'$.audio') audio,JSON_VALUE(payload,'$.mediaPath') media_path,CONVERT(varchar(64),HASHBYTES('SHA2_256',CONVERT(varbinary(max),payload)),2) payload_hash FROM tnenglish_dictation.dbo.practice_content_versions;
-- Kiểm tra phân loại có dữ liệu ngoài danh mục không; không xóa theo tên bảng đơn thuần.
SELECT 'dictation_classification' kind,content_kind,content_id FROM tnenglish_dictation.dbo.content_classifications;
SELECT 'shadowing_classification' kind,content_kind,content_id FROM tnenglish_shadowing.dbo.content_classifications;
-- Rà cột tham chiếu xuyên DB ứng dụng đang hoạt động, bỏ snapshot/bootstrap DB và không đọc bí mật.
DECLARE @db sysname,@sql nvarchar(max);
DECLARE dbs CURSOR LOCAL FAST_FORWARD FOR SELECT name FROM sys.databases WHERE name IN('tnenglish','tnenglish_auth','tnenglish_vocabulary','tnenglish_speaking','tnenglish_reading','tnenglish_writing');
OPEN dbs;FETCH NEXT FROM dbs INTO @db;
WHILE @@FETCH_STATUS=0 BEGIN
 SET @sql=N'SELECT '+QUOTENAME(@db,'''')+N' database_name,t.name table_name,c.name column_name FROM '+QUOTENAME(@db)+N'.sys.tables t JOIN '+QUOTENAME(@db)+N'.sys.columns c ON c.object_id=t.object_id WHERE c.name LIKE ''%lesson%'' OR c.name LIKE ''%sentence%'' OR c.name LIKE ''%dictation%'' OR c.name LIKE ''%shadowing%'' OR c.name IN(''content_id'',''content_kind'',''module'',''module_type'',''activity_type'',''resource_id'',''audio_url'',''thumbnail_url'') ORDER BY t.name,c.column_id;';
 EXEC sys.sp_executesql @sql;FETCH NEXT FROM dbs INTO @db;
END;
CLOSE dbs;DEALLOCATE dbs;
-- Xác nhận các thư viện cá nhân tồn tại để giữ nguyên; không đọc tiêu đề/người dùng.
SELECT 'preserve_personal' kind,COUNT(*) media_count FROM tnenglish_shadowing.dbo.personal_media;
