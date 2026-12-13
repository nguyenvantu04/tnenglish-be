-- Chủ đề nội dung DÙNG CHUNG, tách khỏi categories cũ (bộ sách/series).
-- User đã duyệt giữ nguyên các category và tạo topic riêng, không tự suy đoán mapping.
-- Không thay ID hoặc nội dung, lịch học, wordlist. Additive, không BREAKING.
SET XACT_ABORT ON;
SET NOCOUNT ON;
-- Sao lưu COPY_ONLY trước lần áp dụng đầu: bảo toàn cả taxonomy và dữ liệu học hiện có.
-- Đường dẫn mặc định do SQL Server quản lý, không ghi đè file backup trước.
IF OBJECT_ID(N'tnenglish.dbo.topics', N'U') IS NULL
BEGIN
 DECLARE @dir NVARCHAR(4000)=CONVERT(NVARCHAR(4000),SERVERPROPERTY('InstanceDefaultBackupPath'));
 DECLARE @stamp VARCHAR(40)=REPLACE(REPLACE(CONVERT(VARCHAR(33),SYSUTCDATETIME(),126),':','-'),'.','-');
 DECLARE @db SYSNAME, @path NVARCHAR(4000);
 DECLARE backups CURSOR LOCAL FAST_FORWARD FOR SELECT name FROM sys.databases WHERE name IN ('tnenglish','tnenglish_vocabulary','tnenglish_dictation');
 OPEN backups;
 FETCH NEXT FROM backups INTO @db;
 WHILE @@FETCH_STATUS=0
 BEGIN
  SET @path=@dir+N'\\'+@db+N'_pre_topics_'+@stamp+N'.bak';
  BACKUP DATABASE @db TO DISK=@path WITH COPY_ONLY, CHECKSUM;
  RESTORE VERIFYONLY FROM DISK=@path WITH CHECKSUM;
  FETCH NEXT FROM backups INTO @db;
 END;
 CLOSE backups;
 DEALLOCATE backups;
END;
GO
USE tnenglish;
GO
BEGIN TRAN;
-- Tạo owner topics trên DB API; slug và phiên bản không phụ thuộc category legacy.
IF OBJECT_ID(N'dbo.topics', N'U') IS NULL
CREATE TABLE dbo.topics (
 id BIGINT IDENTITY PRIMARY KEY, name NVARCHAR(100) NOT NULL UNIQUE,
 name_en NVARCHAR(100) NULL, slug NVARCHAR(100) NOT NULL UNIQUE,
 description NVARCHAR(500) NULL, is_active BIT NOT NULL DEFAULT 1,
 topic_version BIGINT NOT NULL DEFAULT 0, created_at DATETIMEOFFSET(6) NOT NULL DEFAULT SYSUTCDATETIME()
);
-- Khoá singleton bảo đảm snapshot và mọi writer cùng phiên bản nhất quán.
IF OBJECT_ID(N'dbo.topic_revision', N'U') IS NULL
CREATE TABLE dbo.topic_revision (id INT PRIMARY KEY, revision BIGINT NOT NULL);
IF NOT EXISTS (SELECT 1 FROM dbo.topic_revision WHERE id=1)
INSERT dbo.topic_revision VALUES (1,0);
-- Nhật ký sửa chủ đề; không FK để việc bảo toàn audit không phụ thuộc lifecycle của topic.
IF OBJECT_ID(N'dbo.topic_audit', N'U') IS NULL
CREATE TABLE dbo.topic_audit (
 id BIGINT IDENTITY PRIMARY KEY, topic_id BIGINT NOT NULL, actor NVARCHAR(200) NOT NULL,
 action NVARCHAR(30) NOT NULL, topic_version BIGINT NOT NULL, created_at DATETIMEOFFSET(6) NOT NULL
);
COMMIT;
-- Xác minh owner mới rỗng và các series cũ không thay đổi.
SELECT COUNT_BIG(*) AS topics FROM dbo.topics;
SELECT id, name, slug FROM dbo.categories ORDER BY id;
GO
USE tnenglish_vocabulary;
GO
BEGIN TRAN;
-- Bản đọc local: ID do owner cấp, tuyệt đối không IDENTITY hay gộp với categories.
IF OBJECT_ID(N'dbo.topics', N'U') IS NULL
CREATE TABLE dbo.topics (
 id BIGINT PRIMARY KEY, name NVARCHAR(100) NOT NULL, name_en NVARCHAR(100) NULL,
 slug NVARCHAR(100) NOT NULL, description NVARCHAR(500) NULL,
 is_active BIT NOT NULL, topic_version BIGINT NOT NULL
);
-- Trạng thái đồng bộ durable; khoá singleton khi áp dụng snapshot nguyên tử.
IF OBJECT_ID(N'dbo.topic_sync_state', N'U') IS NULL
CREATE TABLE dbo.topic_sync_state (id INT PRIMARY KEY, revision BIGINT NOT NULL, last_success DATETIMEOFFSET(6) NULL);
IF NOT EXISTS (SELECT 1 FROM dbo.topic_sync_state WHERE id=1)
INSERT dbo.topic_sync_state VALUES (1,-1,NULL);
-- Quan hệ nhiều topic cho một bộ từ, không thay vocabulary_set_categories legacy.
IF OBJECT_ID(N'dbo.vocabulary_collection_topics', N'U') IS NULL
CREATE TABLE dbo.vocabulary_collection_topics (
 id BIGINT IDENTITY PRIMARY KEY, collection_id BIGINT NOT NULL, topic_id BIGINT NOT NULL,
 CONSTRAINT UK_collection_topic UNIQUE (collection_id,topic_id),
 CONSTRAINT FK_collection_topic_collection FOREIGN KEY(collection_id) REFERENCES dbo.vocabulary_sets(id) ON DELETE CASCADE,
 CONSTRAINT FK_collection_topic_topic FOREIGN KEY(topic_id) REFERENCES dbo.topics(id)
);
COMMIT;
-- Xác minh liên kết legacy giữ nguyên; topic mới sẽ được admin gán có chủ đích.
SELECT * FROM dbo.topic_sync_state;
SELECT * FROM dbo.vocabulary_set_categories;
SELECT COUNT_BIG(*) AS new_links FROM dbo.vocabulary_collection_topics;
GO
USE tnenglish_dictation;
GO
BEGIN TRAN;
-- Bản đọc topic riêng, giữ nguyên dictation_lessons.category_id là nhóm/series cũ.
IF OBJECT_ID(N'dbo.topics', N'U') IS NULL
CREATE TABLE dbo.topics (
 id BIGINT PRIMARY KEY, name NVARCHAR(100) NOT NULL, name_en NVARCHAR(100) NULL,
 slug NVARCHAR(100) NOT NULL, description NVARCHAR(500) NULL,
 is_active BIT NOT NULL, topic_version BIGINT NOT NULL
);
IF OBJECT_ID(N'dbo.topic_sync_state', N'U') IS NULL
CREATE TABLE dbo.topic_sync_state (id INT PRIMARY KEY, revision BIGINT NOT NULL, last_success DATETIMEOFFSET(6) NULL);
IF NOT EXISTS (SELECT 1 FROM dbo.topic_sync_state WHERE id=1)
INSERT dbo.topic_sync_state VALUES (1,-1,NULL);
-- Một chủ đề chính cho mỗi bài, version riêng: sửa topic không đụng audio/câu/kết quả.
IF OBJECT_ID(N'dbo.dictation_lesson_topics', N'U') IS NULL
CREATE TABLE dbo.dictation_lesson_topics (
 lesson_id BIGINT PRIMARY KEY, topic_id BIGINT NULL, version BIGINT NOT NULL DEFAULT 0,
 CONSTRAINT FK_lesson_topic_lesson FOREIGN KEY(lesson_id) REFERENCES dbo.dictation_lessons(id) ON DELETE CASCADE,
 CONSTRAINT FK_lesson_topic_topic FOREIGN KEY(topic_id) REFERENCES dbo.topics(id)
);
COMMIT;
-- Xác minh topic mới chưa gán; 3 bài và category legacy phải còn nguyên.
SELECT * FROM dbo.topic_sync_state;
SELECT id,category_id FROM dbo.dictation_lessons ORDER BY id;
GO
-- ROLLBACK (chỉ khi đã dừng writer/sync mới và sao lưu topic/link/audit mới ra backup riêng):
-- 1. Tắt TOPICS_ENABLED và deploy bản code cũ; không rollback các dữ liệu học phát sinh.
-- 2. Nếu cần gỡ schema: xóa bảng con trước rồi bảng projection; owner xóa sau cùng.
--    Không chạy khi muốn giữ chủ đề đã tạo sau cutover; backup/restore riêng dữ liệu topic trước.
-- USE tnenglish_dictation;
-- DROP TABLE IF EXISTS dbo.dictation_lesson_topics;
-- DROP TABLE IF EXISTS dbo.topic_sync_state;
-- DROP TABLE IF EXISTS dbo.topics;
-- USE tnenglish_vocabulary;
-- DROP TABLE IF EXISTS dbo.vocabulary_collection_topics;
-- DROP TABLE IF EXISTS dbo.topic_sync_state;
-- DROP TABLE IF EXISTS dbo.topics;
-- USE tnenglish;
-- DROP TABLE IF EXISTS dbo.topic_audit;
-- DROP TABLE IF EXISTS dbo.topic_revision;
-- DROP TABLE IF EXISTS dbo.topics;
-- Verification rollback: kiểm tra categories/vocabulary_set_categories và ID bài/từ không đổi;
-- script 033 là bộ đối chiếu chỉ đọc. Bản backup SQL Server được tạo trước khi áp dụng.
