/* Kiểm tra CHỈ ĐỌC quyền sở hữu media trước khi xóa vĩnh viễn danh mục.
 Không xuất bí mật hoặc nội dung lời đọc; chỉ xuất bảng/cột và số tham chiếu đường dẫn.
 Giữ snapshot/bootstrap/backup cũ, không tạo backup mới. Rollback không cần vì chỉ SELECT.
*/
SET NOCOUNT ON;
-- Băm nhận dạng dữ liệu bài/câu/lịch sử để phát hiện thay đổi giữa kiểm kê và xóa, không xuất payload.
SELECT 'dictation_lessons' kind,id,CONVERT(varchar(64),HASHBYTES('SHA2_256',(SELECT l.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER)),2) row_hash FROM tnenglish_dictation.dbo.dictation_lessons l ORDER BY id;
SELECT 'shadowing_lessons' kind,id,CONVERT(varchar(64),HASHBYTES('SHA2_256',(SELECT l.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER)),2) row_hash FROM tnenglish_shadowing.dbo.shadowing_lessons l ORDER BY id;
-- Lấy trạng thái/ID và JSON-key của registry, không xuất transcript immutable.
SELECT 'version_keys' kind,v.id,j.[key],CASE WHEN j.[key] IN('audioFile','media','audioPath','vaultFile') THEN j.value ELSE NULL END path_value FROM tnenglish_dictation.dbo.practice_content_versions v CROSS APPLY OPENJSON(v.payload) j;
-- Rà tham chiếu media danh mục trong tất cả cột chuỗi của DB đang dùng; bỏ bảng backup/snapshot và bảng sẽ xóa.
DECLARE @db sysname,@table sysname,@col sysname,@sql nvarchar(max),@meta nvarchar(max);
CREATE TABLE #columns(db sysname,tbl sysname,col sysname);
DECLARE dbs CURSOR LOCAL FAST_FORWARD FOR SELECT name FROM sys.databases WHERE name IN('tnenglish','tnenglish_auth','tnenglish_dictation','tnenglish_shadowing','tnenglish_vocabulary','tnenglish_speaking','tnenglish_reading','tnenglish_writing');
OPEN dbs;FETCH NEXT FROM dbs INTO @db;
WHILE @@FETCH_STATUS=0 BEGIN
 SET @meta=N'INSERT #columns SELECT '+QUOTENAME(@db,'''')+N',t.name,c.name FROM '+QUOTENAME(@db)+N'.sys.tables t JOIN '+QUOTENAME(@db)+N'.sys.columns c ON c.object_id=t.object_id WHERE c.system_type_id IN(167,175,231,239) AND t.name NOT LIKE ''zz[_]%'' AND t.name NOT LIKE ''%migration%'' AND t.name NOT LIKE ''%[_]before%'' AND t.name NOT LIKE ''%[_]after%'' AND t.name NOT LIKE ''%backup%'' AND NOT ('+QUOTENAME(@db,'''')+N'=''tnenglish_dictation'' AND t.name IN(''dictation_lessons'',''dictation_sentences'',''dictation_results'',''audio_quality_reviews'',''practice_content_versions'')) AND NOT ('+QUOTENAME(@db,'''')+N'=''tnenglish_shadowing'' AND t.name IN(''shadowing_lessons'',''shadowing_sentences'',''shadowing_attempts'',''audio_quality_reviews''));';
 EXEC sys.sp_executesql @meta;FETCH NEXT FROM dbs INTO @db;
END;
CLOSE dbs;DEALLOCATE dbs;
DECLARE cols CURSOR LOCAL FAST_FORWARD FOR SELECT db,tbl,col FROM #columns;
OPEN cols;FETCH NEXT FROM cols INTO @db,@table,@col;
WHILE @@FETCH_STATUS=0 BEGIN
 SET @sql=N'SELECT '+QUOTENAME(@db,'''')+N' database_name,'+QUOTENAME(@table,'''')+N' table_name,'+QUOTENAME(@col,'''')+N' column_name,COUNT_BIG(*) matching_refs FROM '+QUOTENAME(@db)+N'.dbo.'+QUOTENAME(@table)+N' WHERE '+QUOTENAME(@col)+N' LIKE ''%dictation/%'' OR '+QUOTENAME(@col)+N' LIKE ''%dictation\%'' OR '+QUOTENAME(@col)+N' LIKE ''%shadowing/catalog%'' OR '+QUOTENAME(@col)+N' LIKE ''%shadowing\catalog%'' OR '+QUOTENAME(@col)+N' LIKE ''%practice-content%'' HAVING COUNT_BIG(*)>0;';
 EXEC sys.sp_executesql @sql;FETCH NEXT FROM cols INTO @db,@table,@col;
END;
CLOSE cols;DEALLOCATE cols;
-- Số lượng và checksum thư viện cá nhân/chủ đề/cấu hình để xác minh bảo toàn sau xóa.
SELECT 'personal_media' preserve_table,COUNT_BIG(*) n,CHECKSUM_AGG(BINARY_CHECKSUM(*)) checksum_value FROM tnenglish_shadowing.dbo.personal_media;
SELECT 'personal_media_operations' preserve_table,COUNT_BIG(*) n,CHECKSUM_AGG(BINARY_CHECKSUM(*)) checksum_value FROM tnenglish_shadowing.dbo.personal_media_operations;
SELECT 'personal_media_usage' preserve_table,COUNT_BIG(*) n,CHECKSUM_AGG(BINARY_CHECKSUM(*)) checksum_value FROM tnenglish_shadowing.dbo.personal_media_usage;
SELECT 'dictation_topics' preserve_table,COUNT_BIG(*) n,CHECKSUM_AGG(BINARY_CHECKSUM(*)) checksum_value FROM tnenglish_dictation.dbo.module_topics;
SELECT 'shadowing_topics' preserve_table,COUNT_BIG(*) n,CHECKSUM_AGG(BINARY_CHECKSUM(*)) checksum_value FROM tnenglish_shadowing.dbo.module_topics;
SELECT 'dictation_settings' preserve_table,COUNT_BIG(*) n,CHECKSUM_AGG(BINARY_CHECKSUM(*)) checksum_value FROM tnenglish_dictation.dbo.dictation_runtime_settings;
SELECT 'shadowing_settings' preserve_table,COUNT_BIG(*) n,CHECKSUM_AGG(BINARY_CHECKSUM(*)) checksum_value FROM tnenglish_shadowing.dbo.shadowing_runtime_settings;
DROP TABLE #columns;
