-- 075: Dọn đúng bài kiểm tra giao diện đã tạo sau cutover; không xóa bài thật hay lịch sử học.
-- Bài45 có tên kiểm tra cố định, phải ARCHIVED, không có attempt và không có provenance Dictation.
-- Trước dọn: xác minh câu382 giữ nguyên khi chỉ sửa mô tả, câu383/384 tạo mới khi đổi transcript/media.
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
SET NUMERIC_ROUNDABORT OFF;
IF DB_NAME()<>N'tnenglish_shadowing' THROW 51075,N'Sai DB Shadowing.',1;
IF OBJECT_ID(N'dbo.shadowing_lessons',N'U') IS NULL OR OBJECT_ID(N'dbo.shadowing_sentences',N'U') IS NULL THROW 51075,N'Thiếu kho Shadowing.',1;
-- Sao lưu có checksum để hoàn tác cleanup nếu chủ dự án cần truy hồi bản nháp tạm.
IF EXISTS(SELECT 1 FROM dbo.shadowing_lessons WHERE id=45)
BEGIN
 IF NOT EXISTS(SELECT 1 FROM dbo.shadowing_lessons WHERE id=45 AND title=N'[Kiểm tra tạm] Kho Shadowing 20261127' AND status=N'ARCHIVED' AND source_dictation_id IS NULL)
  THROW 51075,N'Bài45 không đúng fixture đã lưu trữ; không dọn.',1;
 DECLARE @dir nvarchar(4000)=CONVERT(nvarchar(4000),SERVERPROPERTY('InstanceDefaultBackupPath'));
 IF @dir IS NULL THROW 51075,N'Không có thư mục backup.',1;
 DECLARE @backup nvarchar(4000)=@dir+N'\tnenglish_shadowing_pre_cleanup075_'+REPLACE(REPLACE(CONVERT(varchar(33),SYSUTCDATETIME(),126),':','-'),'.','-')+N'.bak';
 BACKUP DATABASE tnenglish_shadowing TO DISK=@backup WITH COPY_ONLY,CHECKSUM;
 RESTORE VERIFYONLY FROM DISK=@backup WITH CHECKSUM;
END;
BEGIN TRY
 BEGIN TRAN;
 -- Khóa đúng bài để không nhận chỉnh sửa đồng thời; chặn dọn nếu có bất kỳ lịch sử mới.
 DECLARE @fixture bigint=(SELECT id FROM dbo.shadowing_lessons WITH(UPDLOCK,HOLDLOCK) WHERE id=45 AND title=N'[Kiểm tra tạm] Kho Shadowing 20261127' AND status=N'ARCHIVED' AND source_dictation_id IS NULL);
 IF @fixture IS NOT NULL
 BEGIN
  IF EXISTS(SELECT 1 FROM dbo.shadowing_attempts WITH(HOLDLOCK) WHERE lesson_id=@fixture OR sentence_id IN(382,383,384))
   THROW 51075,N'Fixture đã có lịch sử, phải giữ nguyên.',1;
  IF EXISTS(SELECT 1 FROM dbo.shadowing_sentences WHERE lesson_id=@fixture AND id NOT IN(382,383,384))
   THROW 51075,N'Có câu ngoài fixture; không dọn tự động.',1;
  SELECT id,lesson_id,archived,start_time,end_time FROM dbo.shadowing_sentences WHERE lesson_id=@fixture ORDER BY id;
  -- Chỉ xóa câu/audit/bài do agent tạo trong phiên nghiệm thu; không sửa bất kỳ attempt nào.
  DELETE FROM dbo.shadowing_catalog_audit WHERE lesson_id=@fixture;
  DELETE FROM dbo.shadowing_sentences WHERE lesson_id=@fixture;
  DELETE FROM dbo.shadowing_lessons WHERE id=@fixture;
 END;
 COMMIT TRAN;
END TRY
BEGIN CATCH
 IF @@TRANCOUNT>0 ROLLBACK TRAN;
 THROW;
END CATCH;
-- Verification: trở lại3bài45câu16attempt,0orphan, các bài nguồn41/43/44 không thay đổi.
SELECT COUNT_BIG(*) lessons FROM dbo.shadowing_lessons;
SELECT COUNT_BIG(*) sentences FROM dbo.shadowing_sentences;
SELECT COUNT_BIG(*) attempts FROM dbo.shadowing_attempts;
SELECT COUNT_BIG(*) orphan_attempts FROM dbo.shadowing_attempts a LEFT JOIN dbo.shadowing_sentences s ON s.id=a.sentence_id AND s.lesson_id=a.lesson_id WHERE s.id IS NULL;
SELECT COUNT_BIG(*) remaining_fixture FROM dbo.shadowing_lessons WHERE id=45;
-- Xác nhận upload riêng không còn liên kết sau dọn; KHÔNG xóa media gốc Dictation hoặc bản sao3bài.
SELECT COUNT_BIG(*) upload_references FROM (
 SELECT audio_url url FROM dbo.shadowing_lessons UNION ALL SELECT thumbnail_url FROM dbo.shadowing_lessons UNION ALL SELECT audio_url FROM dbo.shadowing_sentences) x
 WHERE url=N'/shadowing/catalog-media/d5231cc7-618b-4a06-ac67-f4847c051c1c.mp3';
-- ROLLBACK: cleanup nằm trong transaction. Nếu đã commit, giữ file backuppre_cleanup075 đã VERIFYONLY.
-- Không restore cả DB sau khi có lượt luyện mới. Chủ dự án có thể restore backup vào DB phụ,
-- export đúng bài45/câu382-384/audit và phục hồi có mapping nếu thực sự cần fixture; không đổi ID bài thật.
