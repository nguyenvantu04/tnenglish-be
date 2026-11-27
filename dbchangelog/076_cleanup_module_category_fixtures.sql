-- 076: Dọn đúng4danh mục tạm do phiên nghiệm thu tạo; không xóa danh mục gốc hay liên kết bài học.
-- Các danh mục này đã qua create/edit/retire/reactivate, cuối cùng đều ngừng dùng và không được gán bài.
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
SET NUMERIC_ROUNDABORT OFF;
DECLARE @fixtures TABLE(db sysname,id bigint,name nvarchar(100));
INSERT @fixtures VALUES
 (N'tnenglish_vocabulary',2,N'[Kiểm tra tạm] Danh mục vocabulary 20261127'),
 (N'tnenglish_dictation',2,N'[Kiểm tra tạm] Danh mục Dictation 20261127'),
 (N'tnenglish_shadowing',2,N'[Kiểm tra tạm] Danh mục shadowing 20261127'),
 (N'tnenglish_speaking',6,N'[Kiểm tra tạm] Danh mục speaking 20261127');
DECLARE @db sysname,@id bigint,@name nvarchar(100),@sql nvarchar(max),@exists bit;
DECLARE @dir nvarchar(4000)=CONVERT(nvarchar(4000),SERVERPROPERTY('InstanceDefaultBackupPath'));
IF @dir IS NULL THROW 51076,N'Không xác định được thư mục backup.',1;
DECLARE @stamp varchar(40)=REPLACE(REPLACE(CONVERT(varchar(33),SYSUTCDATETIME(),126),':','-'),'.','-'),@path nvarchar(4000);
-- Sao lưu từng DB có fixture, COPY_ONLY/CHECKSUM và VERIFYONLY trước mọi lệnh xóa.
DECLARE preflight CURSOR LOCAL FAST_FORWARD FOR SELECT db,id,name FROM @fixtures;
OPEN preflight; FETCH NEXT FROM preflight INTO @db,@id,@name;
WHILE @@FETCH_STATUS=0
BEGIN
 IF DB_ID(@db) IS NULL THROW 51076,N'Thiếu DB module.',1;
 SET @sql=N'USE '+QUOTENAME(@db)+N';
 IF OBJECT_ID(N''dbo.module_topics'',N''U'') IS NULL OR OBJECT_ID(N''dbo.module_topic_audit'',N''U'') IS NULL THROW 51076,N''Thiếu bảng module_topics/audit.'',1;
 IF EXISTS(SELECT 1 FROM dbo.module_topics WHERE id=@id AND (name<>@name OR is_active<>0)) THROW 51076,N''ID không đúng fixture ngừng dùng, không dọn.'',1;
 SELECT @exists=CASE WHEN EXISTS(SELECT 1 FROM dbo.module_topics WHERE id=@id AND name=@name AND is_active=0) THEN 1 ELSE 0 END;';
 EXEC sys.sp_executesql @sql,N'@id bigint,@name nvarchar(100),@exists bit OUTPUT',@id,@name,@exists OUTPUT;
 IF @exists=1
 BEGIN
  SET @path=@dir+N'\'+@db+N'_pre_cleanup076_'+@stamp+N'.bak';
  BACKUP DATABASE @db TO DISK=@path WITH COPY_ONLY,CHECKSUM;
  RESTORE VERIFYONLY FROM DISK=@path WITH CHECKSUM;
 END;
 FETCH NEXT FROM preflight INTO @db,@id,@name;
END;
CLOSE preflight; DEALLOCATE preflight;
BEGIN TRY
 BEGIN TRAN;
 DECLARE cleanup CURSOR LOCAL FAST_FORWARD FOR SELECT db,id,name FROM @fixtures;
 OPEN cleanup; FETCH NEXT FROM cleanup INTO @db,@id,@name;
 WHILE @@FETCH_STATUS=0
 BEGIN
  -- Khóa đúng category và chỉ xóa nếu tên/trạng thái vẫn khớp; mọi link mới làm toàn bộ cleanup rollback.
  SET @sql=N'USE '+QUOTENAME(@db)+N';
  IF EXISTS(SELECT 1 FROM dbo.module_topics WITH(UPDLOCK,HOLDLOCK) WHERE id=@id AND name=@name AND is_active=0)
  BEGIN '+CASE @db
   WHEN N'tnenglish_vocabulary' THEN N'IF EXISTS(SELECT 1 FROM dbo.vocabulary_collection_topics WITH(HOLDLOCK) WHERE topic_id=@id) THROW 51076,N''Fixture có bộ từ liên kết.'',1;'
   WHEN N'tnenglish_dictation' THEN N'IF EXISTS(SELECT 1 FROM dbo.dictation_lesson_topics WITH(HOLDLOCK) WHERE topic_id=@id) THROW 51076,N''Fixture có bài Chính tả liên kết.'',1;'
   WHEN N'tnenglish_shadowing' THEN N'IF EXISTS(SELECT 1 FROM dbo.shadowing_lessons WITH(HOLDLOCK) WHERE topic_id=@id) THROW 51076,N''Fixture có bài Shadowing liên kết.'',1;'
   WHEN N'tnenglish_speaking' THEN N'IF EXISTS(SELECT 1 FROM dbo.speaking_scenarios WITH(HOLDLOCK) CROSS APPLY OPENJSON(topic_ids_json) j WHERE TRY_CONVERT(bigint,j.value)=@id)
    OR EXISTS(SELECT 1 FROM dbo.speaking_scenario_versions WITH(HOLDLOCK) CROSS APPLY OPENJSON(topic_ids_json) j WHERE TRY_CONVERT(bigint,j.value)=@id) THROW 51076,N''Fixture có bài/phiên bản Speaking liên kết.'',1;'
   END+N'
   DELETE FROM dbo.module_topic_audit WHERE topic_id=@id;
   DELETE FROM dbo.module_topics WHERE id=@id AND name=@name AND is_active=0;
  END
  ELSE IF EXISTS(SELECT 1 FROM dbo.module_topics WHERE id=@id) THROW 51076,N''Fixture đã thay đổi, không dọn.'',1;';
  EXEC sys.sp_executesql @sql,N'@id bigint,@name nvarchar(100)',@id,@name;
  FETCH NEXT FROM cleanup INTO @db,@id,@name;
 END;
 CLOSE cleanup; DEALLOCATE cleanup;
 COMMIT TRAN;
END TRY
BEGIN CATCH
 IF @@TRANCOUNT>0 ROLLBACK TRAN;
 THROW;
END CATCH;
-- Verification: trở lại1/1/1/5danh mục gốc và1/1liên kết Vocabulary/Dictation;3bài45câu16attempt Shadowing.
SELECT N'Vocabulary' module,COUNT_BIG(*) categories FROM tnenglish_vocabulary.dbo.module_topics UNION ALL
 SELECT N'Dictation',COUNT_BIG(*) FROM tnenglish_dictation.dbo.module_topics UNION ALL
 SELECT N'Shadowing',COUNT_BIG(*) FROM tnenglish_shadowing.dbo.module_topics UNION ALL
 SELECT N'Speaking',COUNT_BIG(*) FROM tnenglish_speaking.dbo.module_topics;
SELECT collection_id,topic_id FROM tnenglish_vocabulary.dbo.vocabulary_collection_topics;
SELECT lesson_id,topic_id,version FROM tnenglish_dictation.dbo.dictation_lesson_topics;
SELECT (SELECT COUNT_BIG(*) FROM tnenglish_shadowing.dbo.shadowing_lessons) shadowing_lessons,
 (SELECT COUNT_BIG(*) FROM tnenglish_shadowing.dbo.shadowing_sentences) shadowing_sentences,
 (SELECT COUNT_BIG(*) FROM tnenglish_shadowing.dbo.shadowing_attempts) shadowing_attempts;
SELECT COUNT_BIG(*) orphan_attempts FROM tnenglish_shadowing.dbo.shadowing_attempts a LEFT JOIN tnenglish_shadowing.dbo.shadowing_sentences s ON s.id=a.sentence_id AND s.lesson_id=a.lesson_id WHERE s.id IS NULL;
-- ROLLBACK: transaction tự hoàn tác nếu lỗi. Sau commit giữ4backup pre_cleanup076 đã VERIFYONLY.
-- Nếu cần fixture: restore backup vào DB phụ rồi export đúng module_topics/audit của các ID/tên trên.
-- Không restore đè DB đang nhận lượt luyện mới; không reseed identity hay gộp ID giữa4service.
