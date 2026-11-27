-- 073: Phục hồi tiền đề danh mục CHỈ DB Vocabulary cho mã nguồn hiện tại (đã được chủ dự án duyệt).
-- Không chạy 065 đa dịch vụ; không đọc/ghi DB khác. Giữ ID, metadata, liên kết và lịch sử.
-- Chạy khi Vocabulary đã dừng; ddl-auto=validate, không cho Hibernate tự tạo schema.
-- Không BREAKING với dữ liệu hiện tại; mã cũ vẫn đọc topics, bảng cũ được giữ phục vụ rollback.
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
SET NUMERIC_ROUNDABORT OFF;
IF DB_NAME() <> N'tnenglish_vocabulary' THROW 51730,N'Sai CSDL Vocabulary.',1;
IF OBJECT_ID(N'dbo.topics',N'U') IS NULL OR OBJECT_ID(N'dbo.vocabulary_collection_topics',N'U') IS NULL
 THROW 51730,N'Thiếu nguồn topics hoặc bảng liên kết; không thực thi.',1;
-- Sao lưu toàn bộ DB duy nhất trước lần áp dụng đầu. COPY_ONLY không đổi chuỗi backup thường lệ.
IF OBJECT_ID(N'dbo.module_topics',N'U') IS NULL
BEGIN
 DECLARE @dir nvarchar(4000)=CONVERT(nvarchar(4000),SERVERPROPERTY('InstanceDefaultBackupPath'));
 IF @dir IS NULL THROW 51730,N'Không tìm thấy thư mục backup SQL Server.',1;
 DECLARE @path nvarchar(4000)=@dir+N'\tnenglish_vocabulary_pre_073_'+REPLACE(REPLACE(CONVERT(varchar(33),SYSUTCDATETIME(),126),':','-'),'.','-')+N'.bak';
 BACKUP DATABASE tnenglish_vocabulary TO DISK=@path WITH COPY_ONLY,CHECKSUM;
 RESTORE VERIFYONLY FROM DISK=@path WITH CHECKSUM;
 SELECT @path AS verified_backup_file;
END;
BEGIN TRY
 BEGIN TRAN;
 -- Khóa cutover cùng schema transaction; snapshot nguồn không bị thay đổi giữa kiểm tra và sao chép.
 DECLARE @lock int;
 EXEC @lock=sys.sp_getapplock @Resource=N'vocabulary_module_topics_cutover',@LockMode=N'Exclusive',@LockOwner=N'Transaction',@LockTimeout=10000;
 IF @lock<0 THROW 51730,N'Không khóa được cutover Vocabulary.',1;
 DECLARE @links bigint=(SELECT COUNT_BIG(*) FROM dbo.vocabulary_collection_topics WITH(UPDLOCK,HOLDLOCK));
 DECLARE @words bigint=(SELECT COUNT_BIG(*) FROM dbo.user_saved_words WITH(HOLDLOCK));
 DECLARE @mastered bigint=(SELECT COALESCE(SUM(CONVERT(bigint,mastered)),0) FROM dbo.user_saved_words WITH(HOLDLOCK));
 IF EXISTS(SELECT 1 FROM dbo.vocabulary_collection_topics l LEFT JOIN dbo.topics t WITH(HOLDLOCK) ON t.id=l.topic_id WHERE t.id IS NULL)
  THROW 51730,N'Liên kết nguồn thiếu danh mục; không chuyển FK.',1;
 -- Tạo đúng schema mà VocabularyTopicEntity/ModuleTopicStore cần; IDENTITY cho các danh mục mới.
 IF OBJECT_ID(N'dbo.module_topics',N'U') IS NULL
 BEGIN
  CREATE TABLE dbo.module_topics(
   id bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_module_topics PRIMARY KEY,
   name nvarchar(100) NOT NULL CONSTRAINT UK_module_topics_name UNIQUE,
   name_en nvarchar(100) NULL,slug nvarchar(100) NOT NULL CONSTRAINT UK_module_topics_slug UNIQUE,
   description nvarchar(500) NULL,is_active bit NOT NULL CONSTRAINT DF_module_topics_active DEFAULT 1,
   topic_version bigint NOT NULL CONSTRAINT DF_module_topics_version DEFAULT 0,
   created_at datetimeoffset(6) NOT NULL CONSTRAINT DF_module_topics_created DEFAULT SYSUTCDATETIME());
  SET IDENTITY_INSERT dbo.module_topics ON;
  INSERT dbo.module_topics(id,name,name_en,slug,description,is_active,topic_version)
   SELECT id,name,name_en,slug,description,is_active,topic_version FROM dbo.topics WITH(HOLDLOCK);
  SET IDENTITY_INSERT dbo.module_topics OFF;
  -- Đối chiếu hai chiều toàn bộ metadata, không chỉ số dòng, trước khi cho phép chuyển liên kết.
  IF EXISTS(SELECT id,name,name_en,slug,description,is_active,topic_version FROM dbo.topics EXCEPT SELECT id,name,name_en,slug,description,is_active,topic_version FROM dbo.module_topics)
   OR EXISTS(SELECT id,name,name_en,slug,description,is_active,topic_version FROM dbo.module_topics EXCEPT SELECT id,name,name_en,slug,description,is_active,topic_version FROM dbo.topics)
   THROW 51730,N'Snapshot danh mục không khớp nguồn.',1;
 END;
 -- Audit là bảng phụ bắt buộc khi quản trị danh mục mới; không sinh sự kiện giả cho dữ liệu snapshot.
 IF OBJECT_ID(N'dbo.module_topic_audit',N'U') IS NULL
  CREATE TABLE dbo.module_topic_audit(id bigint IDENTITY PRIMARY KEY,topic_id bigint NOT NULL,
   actor nvarchar(200) NOT NULL,action nvarchar(30) NOT NULL,topic_version bigint NOT NULL,created_at datetimeoffset(6) NOT NULL);
 -- Chuyển FK bằng cùng các ID. Không xóa/chèn lại bất kỳ liên kết bộ từ nào.
 IF EXISTS(SELECT 1 FROM dbo.vocabulary_collection_topics l LEFT JOIN dbo.module_topics t ON t.id=l.topic_id WHERE t.id IS NULL)
  THROW 51730,N'Danh mục local chưa đủ ID cho liên kết.',1;
 IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE name=N'FK_collection_topic_topic' AND parent_object_id=OBJECT_ID(N'dbo.vocabulary_collection_topics'))
  ALTER TABLE dbo.vocabulary_collection_topics DROP CONSTRAINT FK_collection_topic_topic;
 IF NOT EXISTS(SELECT 1 FROM sys.foreign_keys WHERE name=N'FK_collection_module_topic' AND parent_object_id=OBJECT_ID(N'dbo.vocabulary_collection_topics'))
  ALTER TABLE dbo.vocabulary_collection_topics WITH CHECK ADD CONSTRAINT FK_collection_module_topic FOREIGN KEY(topic_id) REFERENCES dbo.module_topics(id);
 ALTER TABLE dbo.vocabulary_collection_topics WITH CHECK CHECK CONSTRAINT FK_collection_module_topic;
 -- Bất kỳ thay đổi số liên kết/từ/tiến độ nào làm transaction thất bại thay vì chấp nhận âm thầm.
 IF @links<>(SELECT COUNT_BIG(*) FROM dbo.vocabulary_collection_topics)
  OR @words<>(SELECT COUNT_BIG(*) FROM dbo.user_saved_words)
  OR @mastered<>(SELECT COALESCE(SUM(CONVERT(bigint,mastered)),0) FROM dbo.user_saved_words)
  THROW 51730,N'Số lượng liên kết hoặc tiến độ thay đổi ngoài phạm vi.',1;
 COMMIT TRAN;
END TRY
BEGIN CATCH
 IF @@TRANCOUNT>0 ROLLBACK TRAN;
 THROW;
END CATCH;
-- Verification: số danh mục, liên kết, tiến độ và FK enabled/trusted sau commit.
SELECT COUNT_BIG(*) AS local_categories FROM dbo.module_topics;
SELECT COUNT_BIG(*) AS collection_topic_links FROM dbo.vocabulary_collection_topics;
SELECT COUNT_BIG(*) AS saved_words,SUM(CONVERT(bigint,mastered)) AS mastered_words FROM dbo.user_saved_words;
SELECT name,is_disabled,is_not_trusted FROM sys.foreign_keys WHERE name=N'FK_collection_module_topic';
-- ROLLBACK CHI TIẾT (không tự chạy):
-- 1. Dừng riêng Vocabulary, sao lưu module_topics/module_topic_audit và các liên kết mới nếu đã có ghi sau cutover.
-- 2. Nếu chưa có ghi mới: chủ dự án có thể RESTORE đúng file verified_backup_file ở trên, chỉ DB Vocabulary.
-- 3. Nếu cần quay lại mã cũ mà giữ dữ liệu: xác minh mọi topic_id hiện tại có trong dbo.topics và metadata chưa phân kỳ;
--    BEGIN TRAN; ALTER TABLE dbo.vocabulary_collection_topics DROP CONSTRAINT FK_collection_module_topic;
--    ALTER TABLE dbo.vocabulary_collection_topics WITH CHECK ADD CONSTRAINT FK_collection_topic_topic FOREIGN KEY(topic_id) REFERENCES dbo.topics(id); COMMIT TRAN;
--    Giữ module_topics/module_topic_audit để truy hồi, không DROP hay xóa lịch sử. Sau cùng mới chạy mã cũ.
-- 4. Nếu đã tạo/sửa danh mục local: không chuyển FK/restore mù. Export trước, lập mapping bảo toàn dữ liệu cùng chủ dự án.
