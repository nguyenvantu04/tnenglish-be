-- Tách kho biên soạn Shadowing khỏi Dictation, GIỮ nguyên ID bài/câu để lịch sử không đứt.
-- Yêu cầu: migration065 đã áp dụng, backup COPY_ONLY pre_module_catalog đã VERIFYONLY.
-- Media phải được copy và checksum trước cutover: uploads/dictation -> uploads/shadowing/catalog.
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
SET NUMERIC_ROUNDABORT OFF;
IF DB_NAME()<>N'tnenglish_shadowing' THROW 51066,N'Chạy script trong DB tnenglish_shadowing.',1;
IF OBJECT_ID(N'dbo.module_topics',N'U') IS NULL THROW 51066,N'Chưa áp dụng065.',1;
IF OBJECT_ID(N'tnenglish_dictation.dbo.dictation_lessons',N'U') IS NULL
 OR OBJECT_ID(N'tnenglish_dictation.dbo.dictation_sentences',N'U') IS NULL
 THROW 51066,N'Thiếu nguồn bài/câu Dictation.',1;
-- Chỉ so sánh nguồn khi tạo snapshot đầu; chạy lại không ghi đè nội dung độc lập đã biên tập.
DECLARE @initialCopy bit=CASE WHEN OBJECT_ID(N'dbo.shadowing_lessons',N'U') IS NULL OR OBJECT_ID(N'dbo.shadowing_sentences',N'U') IS NULL THEN 1 ELSE 0 END;
BEGIN TRY
 BEGIN TRAN;
 -- Không snapshot bài/attempt đang xử lý để tránh mất cập nhật hoặc job chấm đang thực thi.
 IF @initialCopy=1 AND (EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.dictation_lessons WHERE status=N'PROCESSING')
  OR EXISTS(SELECT 1 FROM dbo.shadowing_attempts WHERE status=N'PENDING'))
 THROW 51066,N'Còn bài/attempt đang xử lý; đợi hoàn tất trước cutover.',1;
 -- Bảng bài độc lập, không FK chéo DB. source_* chỉ là provenance, không dùng cho truy vấn runtime.
 IF OBJECT_ID(N'dbo.shadowing_lessons',N'U') IS NULL
 BEGIN
  CREATE TABLE dbo.shadowing_lessons(
   id bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_shadowing_lessons PRIMARY KEY,
   title nvarchar(255) NOT NULL,description nvarchar(1000) NULL,
   youtube_url nvarchar(500) NULL,audio_url nvarchar(500) NULL,thumbnail_url nvarchar(500) NULL,
   level nvarchar(20) NULL,status nvarchar(20) NOT NULL CONSTRAINT DF_shadowing_lesson_status DEFAULT N'DRAFT',
   topic_id bigint NULL,content_version bigint NOT NULL CONSTRAINT DF_shadowing_lesson_version DEFAULT 0,
   source_dictation_id bigint NULL,created_at datetimeoffset(6) NOT NULL,updated_at datetimeoffset(6) NOT NULL,
   CONSTRAINT FK_shadowing_lesson_topic FOREIGN KEY(topic_id) REFERENCES dbo.module_topics(id),
   CONSTRAINT CK_shadowing_lesson_status CHECK(status IN(N'DRAFT',N'PUBLISHED',N'ARCHIVED')));
  CREATE INDEX IX_shadowing_lesson_catalog ON dbo.shadowing_lessons(status,topic_id,updated_at DESC,id DESC);
  -- Sao chép một lần, không upsert lại về sau vì dữ liệu Shadowing từ đây có quyền sở hữu riêng.
  SET IDENTITY_INSERT dbo.shadowing_lessons ON;
  INSERT dbo.shadowing_lessons(id,title,description,youtube_url,audio_url,thumbnail_url,level,status,topic_id,content_version,source_dictation_id,created_at,updated_at)
  SELECT l.id,l.title,l.description,l.youtube_url,
   CASE WHEN l.audio_url LIKE N'dictation/%' THEN N'/shadowing/catalog-media/'+SUBSTRING(l.audio_url,11,500)
        WHEN l.audio_url LIKE N'/uploads/dictation/%' THEN REPLACE(l.audio_url,N'/uploads/dictation/',N'/shadowing/catalog-media/') ELSE l.audio_url END,
   CASE WHEN l.thumbnail_url LIKE N'dictation/%' THEN N'/shadowing/catalog-media/'+SUBSTRING(l.thumbnail_url,11,500)
        WHEN l.thumbnail_url LIKE N'/uploads/dictation/%' THEN REPLACE(l.thumbnail_url,N'/uploads/dictation/',N'/shadowing/catalog-media/') ELSE l.thumbnail_url END,
   l.level,CASE WHEN l.status=N'PUBLISHED' THEN N'PUBLISHED' ELSE N'DRAFT' END,t.topic_id,0,l.id,
   COALESCE(l.created_at,SYSUTCDATETIME()),COALESCE(l.updated_at,SYSUTCDATETIME())
  FROM tnenglish_dictation.dbo.dictation_lessons l WITH(HOLDLOCK)
  LEFT JOIN tnenglish_dictation.dbo.dictation_lesson_topics t ON t.lesson_id=l.id;
  SET IDENTITY_INSERT dbo.shadowing_lessons OFF;
 END;
 -- Câu có khóa riêng và archived: khi đã có lịch sử, sửa nội dung tạo ID mới, ID cũ giữ lại.
 IF OBJECT_ID(N'dbo.shadowing_sentences',N'U') IS NULL
 BEGIN
  CREATE TABLE dbo.shadowing_sentences(
   id bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_shadowing_sentences PRIMARY KEY,
   lesson_id bigint NOT NULL,order_index int NOT NULL,start_time float NOT NULL,end_time float NOT NULL,
   audio_url nvarchar(500) NULL,transcript nvarchar(2000) NOT NULL,word_timings nvarchar(max) NULL,
   archived bit NOT NULL CONSTRAINT DF_shadowing_sentence_archived DEFAULT 0,
   created_at datetimeoffset(6) NOT NULL,
   CONSTRAINT FK_shadowing_sentence_lesson FOREIGN KEY(lesson_id) REFERENCES dbo.shadowing_lessons(id),
   CONSTRAINT CK_shadowing_sentence_times CHECK(start_time>=0 AND end_time>start_time));
  CREATE INDEX IX_shadowing_sentence_lesson ON dbo.shadowing_sentences(lesson_id,archived,order_index,id);
  SET IDENTITY_INSERT dbo.shadowing_sentences ON;
  INSERT dbo.shadowing_sentences(id,lesson_id,order_index,start_time,end_time,audio_url,transcript,word_timings,archived,created_at)
  SELECT s.id,s.lesson_id,s.order_index,s.start_time,s.end_time,
   CASE WHEN s.audio_url LIKE N'dictation/%' THEN N'/shadowing/catalog-media/'+SUBSTRING(s.audio_url,11,500)
        WHEN s.audio_url LIKE N'/uploads/dictation/%' THEN REPLACE(s.audio_url,N'/uploads/dictation/',N'/shadowing/catalog-media/') ELSE s.audio_url END,
   s.transcript,s.word_timings,0,COALESCE(s.created_at,SYSUTCDATETIME())
  FROM tnenglish_dictation.dbo.dictation_sentences s WITH(HOLDLOCK);
  SET IDENTITY_INSERT dbo.shadowing_sentences OFF;
 END;
 -- Chặn cutover nếu thiếu bản sao hoặc lịch sử không còn khớp bài/câu. Không sửa attempt/điểm/audio cá nhân.
 IF EXISTS(SELECT id FROM tnenglish_dictation.dbo.dictation_lessons EXCEPT SELECT source_dictation_id FROM dbo.shadowing_lessons)
 OR EXISTS(SELECT id FROM tnenglish_dictation.dbo.dictation_sentences EXCEPT SELECT id FROM dbo.shadowing_sentences)
 THROW 51066,N'Bản sao Shadowing thiếu bài hoặc câu.',1;
 IF EXISTS(SELECT 1 FROM dbo.shadowing_attempts a LEFT JOIN dbo.shadowing_sentences s ON s.id=a.sentence_id AND s.lesson_id=a.lesson_id WHERE s.id IS NULL)
 THROW 51066,N'Lịch sử Shadowing không khớp bản sao; không tự sửa ID.',1;
 -- Chặn commit nếu transcript/mốc thời gian/mốc từ của bản sao không khớp nguồn tại cutover.
 IF @initialCopy=1 AND EXISTS(SELECT 1 FROM dbo.shadowing_sentences s JOIN tnenglish_dictation.dbo.dictation_sentences d ON d.id=s.id
  WHERE s.transcript COLLATE Latin1_General_100_BIN2<>d.transcript COLLATE Latin1_General_100_BIN2
   OR s.start_time<>d.start_time OR s.end_time<>d.end_time
   OR ISNULL(s.word_timings,N'') COLLATE Latin1_General_100_BIN2<>ISNULL(d.word_timings,N'') COLLATE Latin1_General_100_BIN2)
 THROW 51066,N'Bản sao transcript hoặc mốc thời gian không khớp nguồn; rollback.',1;
 -- Audit cho biên tập và xuất bản mới, không chứa transcript/ghi âm/người học.
 IF OBJECT_ID(N'dbo.shadowing_catalog_audit',N'U') IS NULL
 CREATE TABLE dbo.shadowing_catalog_audit(id bigint IDENTITY PRIMARY KEY,lesson_id bigint NOT NULL,
  actor nvarchar(200) NOT NULL,action nvarchar(40) NOT NULL,content_version bigint NOT NULL,created_at datetimeoffset(6) NOT NULL);
 COMMIT;
END TRY
BEGIN CATCH
 IF @@TRANCOUNT>0 ROLLBACK;
 THROW;
END CATCH;
-- Verification: giữ đúng ID, nội dung câu, mốc từ và16attempt hiện có; chỉ đường dẫn media thuộc namespace mới.
SELECT COUNT_BIG(*) lessons FROM dbo.shadowing_lessons;
SELECT COUNT_BIG(*) sentences FROM dbo.shadowing_sentences;
SELECT COUNT_BIG(*) attempts FROM dbo.shadowing_attempts;
SELECT COUNT_BIG(*) orphan_attempts FROM dbo.shadowing_attempts a LEFT JOIN dbo.shadowing_sentences s ON s.id=a.sentence_id AND s.lesson_id=a.lesson_id WHERE s.id IS NULL;
SELECT COUNT_BIG(*) changed_source_sentences FROM dbo.shadowing_sentences s JOIN tnenglish_dictation.dbo.dictation_sentences d ON d.id=s.id
 WHERE s.transcript<>d.transcript OR s.start_time<>d.start_time OR s.end_time<>d.end_time OR ISNULL(s.word_timings,N'')<>ISNULL(d.word_timings,N'');
SELECT id,title,status,topic_id,audio_url FROM dbo.shadowing_lessons ORDER BY id;
-- ROLLBACK chi tiết:
-- 1. Dừng writer/chấm điểm Shadowing, sao lưu DB và media hiện tại. Không xóa bài/câu/attempt mới.
-- 2. Nếu chưa có nội dung/lịch sử mới sau cutover: quay mã FE/BE về nguồn Dictation cũ; ID cũ còn nguyên.
-- 3. Nếu đã có bài hoặc câu Shadowing mới: KHÔNG quay runtime về Dictation vì ID mới không tồn tại bên đó.
--    Giữ bản backup, lập mapping và kế hoạch chuyển riêng; không gộp theo số ID trùng nhau.
-- 4. Bảng source Dictation và toàn bộ lịch sử cũ chưa bị thay đổi; không cần restore DB nguồn.
-- 5. Chỉ xóa media copy/bảng mới sau khi đã export và có quyết định riêng; không DROP tự động.
