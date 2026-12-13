-- Tách chủ đề theo DB của từng service; không tạo cây cha-con, không đổi ID bài hay lịch sử học.
-- CUTOVER: triển khai code mới cùng migration này; code cũ chỉ ghi dbo.topics nên không thể ghi đè module_topics.
-- Giữ dbo.topics và các bảng sync cũ phục vụ rollback; KHÔNG đồng bộ ngược dữ liệu độc lập.
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
SET NUMERIC_ROUNDABORT OFF;
IF DB_ID(N'tnenglish') IS NULL OR DB_ID(N'tnenglish_vocabulary') IS NULL
 OR DB_ID(N'tnenglish_dictation') IS NULL OR DB_ID(N'tnenglish_speaking') IS NULL OR DB_ID(N'tnenglish_shadowing') IS NULL
 THROW 51065,N'Thiếu DB nguồn/đích; không áp dụng chuyển đổi.',1;
-- Sao lưu COPY_ONLY + CHECKSUM từng DB trước lần cutover đầu; đường dẫn thuộc SQL Server, không chứa credentials.
IF OBJECT_ID(N'tnenglish_speaking.dbo.module_topics',N'U') IS NULL
 OR OBJECT_ID(N'tnenglish_vocabulary.dbo.module_topics',N'U') IS NULL
 OR OBJECT_ID(N'tnenglish_dictation.dbo.module_topics',N'U') IS NULL
 OR OBJECT_ID(N'tnenglish_shadowing.dbo.module_topics',N'U') IS NULL
BEGIN
 DECLARE @dir nvarchar(4000)=CONVERT(nvarchar(4000),SERVERPROPERTY('InstanceDefaultBackupPath'));
 IF @dir IS NULL THROW 51065,N'Không xác định được thư mục backup SQL Server.',1;
 DECLARE @stamp varchar(40)=REPLACE(REPLACE(CONVERT(varchar(33),SYSUTCDATETIME(),126),':','-'),'.','-');
 DECLARE @db sysname,@path nvarchar(4000);
 DECLARE backups CURSOR LOCAL FAST_FORWARD FOR SELECT name FROM sys.databases
 WHERE name IN (N'tnenglish',N'tnenglish_vocabulary',N'tnenglish_dictation',N'tnenglish_speaking',N'tnenglish_shadowing');
 OPEN backups; FETCH NEXT FROM backups INTO @db;
 WHILE @@FETCH_STATUS=0
 BEGIN
  SET @path=@dir+CASE WHEN CHARINDEX(N'/',@dir)>0 THEN N'/' ELSE N'\' END+@db+N'_pre_module_catalog_'+@stamp+N'.bak';
  BACKUP DATABASE @db TO DISK=@path WITH COPY_ONLY,CHECKSUM;
  RESTORE VERIFYONLY FROM DISK=@path WITH CHECKSUM;
  FETCH NEXT FROM backups INTO @db;
 END;
 CLOSE backups; DEALLOCATE backups;
END;
BEGIN TRY
 BEGIN TRAN;
 -- Kiểm tra nguồn bắt buộc: không suy đoán danh mục từ tên hoặc category legacy (bộ sách/series).
 IF OBJECT_ID(N'tnenglish.dbo.topics',N'U') IS NULL
 OR OBJECT_ID(N'tnenglish_vocabulary.dbo.topics',N'U') IS NULL
 OR OBJECT_ID(N'tnenglish_dictation.dbo.topics',N'U') IS NULL
 THROW 51065,N'Thiếu bảng chủ đề nguồn; cần xử lý migration034 trước.',1;
 DECLARE @target sysname,@source sysname,@sql nvarchar(max);
 DECLARE modules CURSOR LOCAL FAST_FORWARD FOR
 SELECT N'tnenglish_vocabulary',N'tnenglish_vocabulary' UNION ALL
 SELECT N'tnenglish_dictation',N'tnenglish_dictation' UNION ALL
 SELECT N'tnenglish_speaking',N'tnenglish' UNION ALL
 SELECT N'tnenglish_shadowing',N'tnenglish_dictation';
 OPEN modules; FETCH NEXT FROM modules INTO @target,@source;
 WHILE @@FETCH_STATUS=0
 BEGIN
  -- Snapshot một lần: Vocabulary/Dictation giữ metadata đang hiển thị local; Speaking lấy nguồn owner hiện tại.
  -- Shadowing nhận chủ đề từ Dictation đúng thời điểm tách và sẽ tự quản lý sau đó.
  SET @sql=N'USE '+QUOTENAME(@target)+N';
  IF OBJECT_ID(N''dbo.module_topics'',N''U'') IS NULL
  BEGIN
   CREATE TABLE dbo.module_topics(
    id bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_module_topics PRIMARY KEY,
    name nvarchar(100) NOT NULL CONSTRAINT UK_module_topics_name UNIQUE,
    name_en nvarchar(100) NULL,slug nvarchar(100) NOT NULL CONSTRAINT UK_module_topics_slug UNIQUE,
    description nvarchar(500) NULL,is_active bit NOT NULL CONSTRAINT DF_module_topics_active DEFAULT 1,
    topic_version bigint NOT NULL CONSTRAINT DF_module_topics_version DEFAULT 0,
    created_at datetimeoffset(6) NOT NULL CONSTRAINT DF_module_topics_created DEFAULT SYSUTCDATETIME());
   SET IDENTITY_INSERT dbo.module_topics ON;
   INSERT dbo.module_topics(id,name,name_en,slug,description,is_active,topic_version,created_at)
    SELECT id,name,name_en,slug,description,is_active,topic_version,'+CASE WHEN @source=N'tnenglish' THEN N'created_at' ELSE N'SYSUTCDATETIME()' END+N' FROM '+QUOTENAME(@source)+N'.dbo.topics WITH(HOLDLOCK);
   SET IDENTITY_INSERT dbo.module_topics OFF;
   IF EXISTS(SELECT id FROM '+QUOTENAME(@source)+N'.dbo.topics EXCEPT SELECT id FROM dbo.module_topics)
    THROW 51065,N''Snapshot danh mục thiếu ID nguồn.'',1;
  END;
  IF OBJECT_ID(N''dbo.module_topic_audit'',N''U'') IS NULL
   CREATE TABLE dbo.module_topic_audit(id bigint IDENTITY PRIMARY KEY,topic_id bigint NOT NULL,
    actor nvarchar(200) NOT NULL,action nvarchar(30) NOT NULL,topic_version bigint NOT NULL,created_at datetimeoffset(6) NOT NULL);
  SELECT DB_NAME() AS module_database,COUNT_BIG(*) AS local_categories FROM dbo.module_topics;';
  EXEC sys.sp_executesql @sql;
  FETCH NEXT FROM modules INTO @target,@source;
 END;
 CLOSE modules; DEALLOCATE modules;
 -- Chỉ đổi đích FK chủ đề, GIỮ nguyên toàn bộ dòng liên kết và content version.
 IF EXISTS(SELECT 1 FROM tnenglish_vocabulary.dbo.vocabulary_collection_topics l LEFT JOIN tnenglish_vocabulary.dbo.module_topics t ON t.id=l.topic_id WHERE t.id IS NULL)
  THROW 51065,N'Có liên kết bộ từ không có danh mục local.',1;
 IF EXISTS(SELECT 1 FROM tnenglish_vocabulary.sys.foreign_keys WHERE name=N'FK_collection_topic_topic')
  ALTER TABLE tnenglish_vocabulary.dbo.vocabulary_collection_topics DROP CONSTRAINT FK_collection_topic_topic;
 IF NOT EXISTS(SELECT 1 FROM tnenglish_vocabulary.sys.foreign_keys WHERE name=N'FK_collection_module_topic')
  EXEC(N'USE tnenglish_vocabulary; ALTER TABLE dbo.vocabulary_collection_topics WITH CHECK ADD CONSTRAINT FK_collection_module_topic FOREIGN KEY(topic_id) REFERENCES dbo.module_topics(id);');
 IF EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.dictation_lesson_topics l LEFT JOIN tnenglish_dictation.dbo.module_topics t ON t.id=l.topic_id WHERE l.topic_id IS NOT NULL AND t.id IS NULL)
  THROW 51065,N'Có liên kết bài nghe không có danh mục local.',1;
 IF EXISTS(SELECT 1 FROM tnenglish_dictation.sys.foreign_keys WHERE name=N'FK_lesson_topic_topic')
  ALTER TABLE tnenglish_dictation.dbo.dictation_lesson_topics DROP CONSTRAINT FK_lesson_topic_topic;
 IF NOT EXISTS(SELECT 1 FROM tnenglish_dictation.sys.foreign_keys WHERE name=N'FK_lesson_module_topic')
  EXEC(N'USE tnenglish_dictation; ALTER TABLE dbo.dictation_lesson_topics WITH CHECK ADD CONSTRAINT FK_lesson_module_topic FOREIGN KEY(topic_id) REFERENCES dbo.module_topics(id);');
 -- Xác minh mọi ID trong bản nháp và phiên bản Speaking đã có metadata local; không sửa snapshot phiên học.
 IF EXISTS(SELECT 1 FROM tnenglish_speaking.dbo.speaking_scenarios s CROSS APPLY OPENJSON(s.topic_ids_json) j
  LEFT JOIN tnenglish_speaking.dbo.module_topics t ON t.id=TRY_CONVERT(bigint,j.value) WHERE t.id IS NULL)
 OR EXISTS(SELECT 1 FROM tnenglish_speaking.dbo.speaking_scenario_versions s CROSS APPLY OPENJSON(s.topic_ids_json) j
  LEFT JOIN tnenglish_speaking.dbo.module_topics t ON t.id=TRY_CONVERT(bigint,j.value) WHERE t.id IS NULL)
 THROW 51065,N'Có bài/phiên bản Speaking tham chiếu chủ đề không tồn tại.',1;
 COMMIT;
END TRY
BEGIN CATCH
 IF @@TRANCOUNT>0 ROLLBACK;
 THROW;
END CATCH;
-- Verification: liên kết giữ nguyên, FK local bật và trusted. Bảng legacy categories hoàn toàn không thay đổi.
SELECT COUNT_BIG(*) vocabulary_links FROM tnenglish_vocabulary.dbo.vocabulary_collection_topics;
SELECT COUNT_BIG(*) dictation_links FROM tnenglish_dictation.dbo.dictation_lesson_topics;
SELECT name,is_disabled,is_not_trusted FROM tnenglish_vocabulary.sys.foreign_keys WHERE name=N'FK_collection_module_topic';
SELECT name,is_disabled,is_not_trusted FROM tnenglish_dictation.sys.foreign_keys WHERE name=N'FK_lesson_module_topic';
-- ROLLBACK chi tiết (KHÔNG chạy tự động):
-- 1. Dừng writer của4service, lưu riêng module_topics/module_topic_audit cùng mọi liên kết mới sau cutover.
-- 2. Nếu chưa có ghi mới: dùng COPY_ONLY pre_module_catalog của đúng DB, RESTORE sau khi chủ dự án xác nhận.
-- 3. Nếu đã có ghi độc lập: KHÔNG gộp bằng ID. Các service có thể tạo ID giống nhau với nghĩa khác nhau.
--    Giữ bản export/backup, lập mapping theo từng service, chuyển liên kết mới trước khi quay lại mã cũ.
-- 4. Khi không có liên kết mới: bỏ FK_collection_module_topic/FK_lesson_module_topic rồi tái tạo FK tới dbo.topics
--    WITH CHECK; giữ bảng module_* để truy hồi, không DROP hay xóa lịch sử. Khôi phục mã cũ sau cùng.
