-- 091: Tạo kho Reading độc lập. Chỉ thêm mới; không thay Vocabulary Reading hoặc dữ liệu kỹ năng khác.
-- Chạy trên SQL Server local được chủ dự án phê duyệt. DB mới dùng collation Unicode như hệ thống.
USE master;
GO
IF DB_ID(N'tnenglish_reading') IS NULL
    CREATE DATABASE tnenglish_reading COLLATE SQL_Latin1_General_CP1_CI_AS;
GO
USE tnenglish_reading;
GO
-- Các SET bắt buộc của filtered index SQL Server, áp dụng trước transaction tạo schema.
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
SET NUMERIC_ROUNDABORT OFF;
SET XACT_ABORT ON;
BEGIN TRAN;
-- Danh mục local giữ đúng contract ModuleTopicStore; không đồng bộ taxonomy liên dịch vụ.
IF OBJECT_ID(N'dbo.module_topics',N'U') IS NULL
CREATE TABLE dbo.module_topics(
 id bigint IDENTITY PRIMARY KEY,name nvarchar(100) NOT NULL,name_en nvarchar(100),slug varchar(100) NOT NULL UNIQUE,
 description nvarchar(500),is_active bit NOT NULL DEFAULT 1,topic_version bigint NOT NULL DEFAULT 0,
 CONSTRAINT uq_reading_topic_name UNIQUE(name));
IF OBJECT_ID(N'dbo.module_topic_audit',N'U') IS NULL
CREATE TABLE dbo.module_topic_audit(id bigint IDENTITY PRIMARY KEY,topic_id bigint NOT NULL REFERENCES dbo.module_topics(id),
 actor nvarchar(200) NOT NULL,action varchar(32) NOT NULL,topic_version bigint NOT NULL,created_at datetime2 NOT NULL);
-- Bài sở hữu lifecycle; version sở hữu mọi metadata/nội dung/nguồn để lịch sử không thay đổi sau publish.
IF OBJECT_ID(N'dbo.reading_lessons',N'U') IS NULL
CREATE TABLE dbo.reading_lessons(id uniqueidentifier PRIMARY KEY,lifecycle varchar(16) NOT NULL DEFAULT 'DRAFT',
 published_version_id uniqueidentifier NULL,access_blocked bit NOT NULL DEFAULT 0,row_revision bigint NOT NULL DEFAULT 0,
 created_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),updated_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),actor nvarchar(200) NOT NULL,
 CONSTRAINT ck_reading_lifecycle CHECK(lifecycle IN('DRAFT','PUBLISHED','ARCHIVED')));
IF OBJECT_ID(N'dbo.reading_lesson_versions',N'U') IS NULL
CREATE TABLE dbo.reading_lesson_versions(id uniqueidentifier PRIMARY KEY,lesson_id uniqueidentifier NOT NULL REFERENCES dbo.reading_lessons(id),
 version_number int NOT NULL,state varchar(16) NOT NULL,title nvarchar(200) NOT NULL,level varchar(2) NOT NULL,
 category_id bigint NULL REFERENCES dbo.module_topics(id),metadata_json nvarchar(max) NOT NULL,public_content_json nvarchar(max) NOT NULL,
 private_key_json nvarchar(max) NOT NULL,word_count int NOT NULL DEFAULT 0,slot_count int NOT NULL DEFAULT 0,
 schema_version int NOT NULL DEFAULT 1,normalizer_version varchar(32) NOT NULL DEFAULT 'EXACT_NORMALIZED_V1',
 row_revision bigint NOT NULL DEFAULT 0,published_at datetime2 NULL,
 CONSTRAINT uq_reading_version UNIQUE(lesson_id,version_number),CONSTRAINT uq_reading_version_owner UNIQUE(lesson_id,id),
 CONSTRAINT ck_reading_version_state CHECK(state IN('DRAFT','PUBLISHED','SUPERSEDED')),
 CONSTRAINT ck_reading_version_json CHECK(ISJSON(metadata_json)=1 AND ISJSON(public_content_json)=1 AND ISJSON(private_key_json)=1));
-- FK cặp đảm bảo con trỏ live không trỏ version của bài khác; NULL khi bài chưa publish.
IF NOT EXISTS(SELECT 1 FROM sys.foreign_keys WHERE name=N'fk_reading_live_version')
ALTER TABLE dbo.reading_lessons ADD CONSTRAINT fk_reading_live_version FOREIGN KEY(id,published_version_id) REFERENCES dbo.reading_lesson_versions(lesson_id,id);
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE name=N'uq_reading_one_draft' AND object_id=OBJECT_ID(N'dbo.reading_lesson_versions'))
CREATE UNIQUE INDEX uq_reading_one_draft ON dbo.reading_lesson_versions(lesson_id) WHERE state='DRAFT';
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE name=N'uq_reading_one_live' AND object_id=OBJECT_ID(N'dbo.reading_lesson_versions'))
CREATE UNIQUE INDEX uq_reading_one_live ON dbo.reading_lesson_versions(lesson_id) WHERE state='PUBLISHED';
-- Lượt làm pin version và userId claim; không FK sang DB Auth hoặc lưu username thay UUID.
IF OBJECT_ID(N'dbo.reading_attempts',N'U') IS NULL
CREATE TABLE dbo.reading_attempts(id uniqueidentifier PRIMARY KEY,user_id nvarchar(36) NOT NULL,lesson_id uniqueidentifier NOT NULL,
 version_id uniqueidentifier NOT NULL,status varchar(16) NOT NULL DEFAULT 'IN_PROGRESS',attempt_revision bigint NOT NULL DEFAULT 0,
 started_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),updated_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),submitted_at datetime2 NULL,
 correct_count int NULL,total int NULL,percentage int NULL,scoring_policy_version int NOT NULL DEFAULT 1,
 seen_feedback_before_start bit NOT NULL DEFAULT 0,closed_reason nvarchar(500),last_operation_id varchar(100),
 CONSTRAINT fk_reading_attempt_version FOREIGN KEY(lesson_id,version_id) REFERENCES dbo.reading_lesson_versions(lesson_id,id),
 CONSTRAINT ck_reading_attempt_status CHECK(status IN('IN_PROGRESS','SUBMITTED','ABANDONED','CANCELLED')),
 CONSTRAINT ck_reading_score CHECK((status='SUBMITTED' AND correct_count IS NOT NULL AND total>0 AND correct_count BETWEEN 0 AND total AND percentage BETWEEN 0 AND 100) OR
 (status<>'SUBMITTED' AND correct_count IS NULL AND total IS NULL AND percentage IS NULL)));
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE name=N'uq_reading_active' AND object_id=OBJECT_ID(N'dbo.reading_attempts'))
CREATE UNIQUE INDEX uq_reading_active ON dbo.reading_attempts(user_id,lesson_id) WHERE status='IN_PROGRESS';
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE name=N'ix_reading_history' AND object_id=OBJECT_ID(N'dbo.reading_attempts'))
CREATE INDEX ix_reading_history ON dbo.reading_attempts(user_id,updated_at DESC,id);
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE name=N'ix_reading_catalog' AND object_id=OBJECT_ID(N'dbo.reading_lesson_versions'))
CREATE INDEX ix_reading_catalog ON dbo.reading_lesson_versions(state,level,category_id,published_at DESC) INCLUDE(title,word_count,slot_count,lesson_id);
-- Answer/result lưu từng slot, không lấy correctness hay score từ client.
IF OBJECT_ID(N'dbo.reading_attempt_answers',N'U') IS NULL
CREATE TABLE dbo.reading_attempt_answers(attempt_id uniqueidentifier NOT NULL REFERENCES dbo.reading_attempts(id),slot_id varchar(100) NOT NULL,
 answer_json nvarchar(2000) NOT NULL,review_flag bit NOT NULL,answer_state varchar(12) NOT NULL,updated_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),
 PRIMARY KEY(attempt_id,slot_id),CONSTRAINT ck_reading_answer_json CHECK(ISJSON(answer_json)=1),CONSTRAINT ck_reading_answer_state CHECK(answer_state IN('ANSWERED','UNANSWERED')));
IF OBJECT_ID(N'dbo.reading_attempt_results',N'U') IS NULL
CREATE TABLE dbo.reading_attempt_results(attempt_id uniqueidentifier NOT NULL REFERENCES dbo.reading_attempts(id),slot_id varchar(100) NOT NULL,
 result_json nvarchar(max) NOT NULL,PRIMARY KEY(attempt_id,slot_id),CONSTRAINT ck_reading_result_json CHECK(ISJSON(result_json)=1));
-- Receipt nhẹ cùng transaction với domain write. Không lưu passage/key, kiểm tra block hiện tại trước replay.
IF OBJECT_ID(N'dbo.reading_operations',N'U') IS NULL
CREATE TABLE dbo.reading_operations(user_id nvarchar(36) NOT NULL,action varchar(32) NOT NULL,resource_id varchar(100) NOT NULL,
 operation_key varchar(100) NOT NULL,request_hash char(64) NOT NULL,receipt_json nvarchar(2000) NOT NULL,
 created_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),PRIMARY KEY(user_id,action,resource_id,operation_key),CONSTRAINT ck_reading_receipt_json CHECK(ISJSON(receipt_json)=1));
IF OBJECT_ID(N'dbo.reading_content_audit',N'U') IS NULL
CREATE TABLE dbo.reading_content_audit(id bigint IDENTITY PRIMARY KEY,actor nvarchar(200) NOT NULL,action varchar(32) NOT NULL,
 lesson_id uniqueidentifier NOT NULL REFERENCES dbo.reading_lessons(id),version_id uniqueidentifier NULL,revision bigint NOT NULL,
 reason nvarchar(500),created_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME());
COMMIT TRAN;
-- Xác minh cấu trúc/index sau migration; không đọc dữ liệu cá nhân hoặc đáp án.
SELECT name FROM sys.tables WHERE name LIKE 'reading_%' OR name LIKE 'module_topic%' ORDER BY name;
SELECT name,is_unique,filter_definition FROM sys.indexes WHERE object_id IN(OBJECT_ID(N'dbo.reading_attempts'),OBJECT_ID(N'dbo.reading_lesson_versions')) AND name IS NOT NULL;
-- Rollback an toàn: tắt route/nav/tracker Reading, giữ DB và lịch sử. Không drop DB tự động.
-- Chỉ khi chủ dự án duyệt riêng và DB hoàn toàn chưa có dữ liệu người học: backup DB Reading rồi xóa DB mới bằng thao tác quản trị riêng.
-- Tuyệt đối không restore đè các DB khác hoặc xóa history để hoàn tác rollout.
GO
