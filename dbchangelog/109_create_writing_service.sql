-- 109: Kho Writing độc lập; không cập nhật/xóa dữ liệu các kỹ năng hiện có.
-- Chủ dự án đã cho phép tạo và áp dụng trên SQL Server LOCAL. Không dùng cho production khi chưa duyệt vận hành.
USE master;
GO
-- Tạo DB mới nếu chưa có; không ghi đè DB hoặc restore dữ liệu khác.
IF DB_ID(N'tnenglish_writing') IS NULL CREATE DATABASE tnenglish_writing COLLATE SQL_Latin1_General_CP1_CI_AS;
GO
USE tnenglish_writing;
GO
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
SET NUMERIC_ROUNDABORT OFF;
SET XACT_ABORT ON;
BEGIN TRAN;
-- Danh mục tương thích ModuleTopicStore; giữ taxonomy riêng trong DB Writing.
IF OBJECT_ID(N'dbo.module_topics',N'U') IS NULL CREATE TABLE dbo.module_topics(id bigint IDENTITY PRIMARY KEY,name nvarchar(100) NOT NULL UNIQUE,name_en nvarchar(100),slug varchar(100) NOT NULL UNIQUE,description nvarchar(500),is_active bit NOT NULL DEFAULT 1,topic_version bigint NOT NULL DEFAULT 0);
IF OBJECT_ID(N'dbo.module_topic_audit',N'U') IS NULL CREATE TABLE dbo.module_topic_audit(id bigint IDENTITY PRIMARY KEY,topic_id bigint NOT NULL REFERENCES dbo.module_topics(id),actor nvarchar(200) NOT NULL,action varchar(32) NOT NULL,topic_version bigint NOT NULL,created_at datetime2 NOT NULL);
-- Lifecycle nằm ở lesson; mỗi version giữ nguyên đề/rubric/nguồn mà người học đã bắt đầu.
IF OBJECT_ID(N'dbo.writing_lessons',N'U') IS NULL CREATE TABLE dbo.writing_lessons(id uniqueidentifier PRIMARY KEY,lifecycle varchar(16) NOT NULL DEFAULT 'DRAFT',published_version_id uniqueidentifier NULL,access_blocked bit NOT NULL DEFAULT 0,row_revision bigint NOT NULL DEFAULT 0,created_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),updated_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),CONSTRAINT ck_writing_lifecycle CHECK(lifecycle IN('DRAFT','PUBLISHED','ARCHIVED')));
IF OBJECT_ID(N'dbo.writing_lesson_versions',N'U') IS NULL CREATE TABLE dbo.writing_lesson_versions(id uniqueidentifier PRIMARY KEY,lesson_id uniqueidentifier NOT NULL REFERENCES dbo.writing_lessons(id),version_number int NOT NULL,state varchar(16) NOT NULL DEFAULT 'DRAFT',title nvarchar(200) NOT NULL,level varchar(2) NOT NULL,task_type varchar(16) NOT NULL,category_id bigint NULL REFERENCES dbo.module_topics(id),document_json nvarchar(max) NOT NULL,row_revision bigint NOT NULL DEFAULT 0,published_at datetime2 NULL,CONSTRAINT uq_writing_version UNIQUE(lesson_id,version_number),CONSTRAINT uq_writing_version_owner UNIQUE(lesson_id,id),CONSTRAINT ck_writing_version_state CHECK(state IN('DRAFT','PUBLISHED','SUPERSEDED')),CONSTRAINT ck_writing_level CHECK(level IN('A1','A2','B1','B2','C1','C2')),CONSTRAINT ck_writing_type CHECK(task_type IN('EMAIL','DESCRIPTION','OPINION')),CONSTRAINT ck_writing_document CHECK(ISJSON(document_json)=1));
IF NOT EXISTS(SELECT 1 FROM sys.foreign_keys WHERE name='fk_writing_live') ALTER TABLE dbo.writing_lessons ADD CONSTRAINT fk_writing_live FOREIGN KEY(id,published_version_id) REFERENCES dbo.writing_lesson_versions(lesson_id,id);
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.writing_lesson_versions') AND name='uq_writing_draft') CREATE UNIQUE INDEX uq_writing_draft ON dbo.writing_lesson_versions(lesson_id) WHERE state='DRAFT';
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.writing_lesson_versions') AND name='uq_writing_live') CREATE UNIQUE INDEX uq_writing_live ON dbo.writing_lesson_versions(lesson_id) WHERE state='PUBLISHED';
-- OPEN/user/lesson duy nhất, pin đúng version, đợt EDITING có identity riêng không tái sử dụng.
IF OBJECT_ID(N'dbo.writing_works',N'U') IS NULL CREATE TABLE dbo.writing_works(id uniqueidentifier PRIMARY KEY,user_id nvarchar(36) NOT NULL,lesson_id uniqueidentifier NOT NULL,version_id uniqueidentifier NOT NULL,lifecycle varchar(16) NOT NULL DEFAULT 'OPEN',mode varchar(16) NOT NULL DEFAULT 'EDITING',active_edit_ref uniqueidentifier NULL,draft_text nvarchar(max) NOT NULL DEFAULT N'',draft_hash char(64) NOT NULL,row_revision bigint NOT NULL DEFAULT 0,created_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),updated_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),CONSTRAINT fk_writing_work_version FOREIGN KEY(lesson_id,version_id) REFERENCES dbo.writing_lesson_versions(lesson_id,id),CONSTRAINT ck_writing_work_state CHECK(lifecycle IN('OPEN','CLOSED','CANCELLED') AND mode IN('EDITING','REVIEW')),CONSTRAINT ck_writing_edit_ref CHECK((lifecycle='OPEN' AND mode='EDITING' AND active_edit_ref IS NOT NULL) OR ((lifecycle<>'OPEN' OR mode='REVIEW') AND active_edit_ref IS NULL)),CONSTRAINT ck_writing_draft_length CHECK(DATALENGTH(draft_text)<=20000));
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.writing_works') AND name='uq_writing_open') CREATE UNIQUE INDEX uq_writing_open ON dbo.writing_works(user_id,lesson_id) WHERE lifecycle='OPEN';
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.writing_works') AND name='uq_writing_edit_ref') CREATE UNIQUE INDEX uq_writing_edit_ref ON dbo.writing_works(active_edit_ref) WHERE active_edit_ref IS NOT NULL;
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.writing_works') AND name='ix_writing_history') CREATE INDEX ix_writing_history ON dbo.writing_works(user_id,updated_at DESC,id);
-- Bài nộp bất biến, sequence tăng theo work; không lưu email/tên tài khoản.
IF OBJECT_ID(N'dbo.writing_submissions',N'U') IS NULL CREATE TABLE dbo.writing_submissions(id uniqueidentifier PRIMARY KEY,work_id uniqueidentifier NOT NULL REFERENCES dbo.writing_works(id),sequence int NOT NULL,submitted_text nvarchar(max) NOT NULL,text_hash char(64) NOT NULL,word_count int NOT NULL,segments_json nvarchar(max) NOT NULL,policy_version varchar(40) NOT NULL,submitted_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),CONSTRAINT uq_writing_submission UNIQUE(work_id,sequence),CONSTRAINT ck_writing_submission CHECK(word_count BETWEEN 5 AND 1000 AND DATALENGTH(submitted_text)<=20000 AND ISJSON(segments_json)=1));
-- Job và reservation cùng transaction submit; UNKNOWN không được tính là miễn phí.
IF OBJECT_ID(N'dbo.writing_evaluations',N'U') IS NULL CREATE TABLE dbo.writing_evaluations(id uniqueidentifier PRIMARY KEY,submission_id uniqueidentifier NOT NULL REFERENCES dbo.writing_submissions(id),user_id nvarchar(36) NOT NULL,sequence int NOT NULL,state varchar(24) NOT NULL DEFAULT 'QUEUED',is_retry bit NOT NULL,quota_date date NOT NULL,config_hash char(64) NOT NULL,model nvarchar(200) NOT NULL,prompt_version varchar(40) NOT NULL DEFAULT 'TN_GENERAL_WRITING_V1',claim_token uniqueidentifier NULL,lease_until datetime2 NULL,dispatched_at datetime2 NULL,completed_at datetime2 NULL,error_code varchar(80) NULL,reservation_state varchar(16) NOT NULL DEFAULT 'RESERVED',usage_state varchar(16) NOT NULL DEFAULT 'UNKNOWN',input_tokens bigint NULL,output_tokens bigint NULL,created_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),CONSTRAINT uq_writing_evaluation UNIQUE(submission_id,sequence),CONSTRAINT ck_writing_evaluation CHECK(state IN('QUEUED','RUNNING','SUCCEEDED','NOT_ASSESSABLE','FAILED') AND reservation_state IN('RESERVED','CONSUMED','RELEASED','UNKNOWN') AND usage_state IN('REPORTED','UNKNOWN')));
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.writing_evaluations') AND name='ix_writing_jobs') CREATE INDEX ix_writing_jobs ON dbo.writing_evaluations(state,created_at,id) INCLUDE(user_id,submission_id,lease_until);
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.writing_evaluations') AND name='ix_writing_quota') CREATE INDEX ix_writing_quota ON dbo.writing_evaluations(quota_date,user_id,is_retry) INCLUDE(state,reservation_state);
-- Điểm tổng do server tính; không có điểm khi không đủ cơ sở. JSON chỉ chứa report đã validate.
IF OBJECT_ID(N'dbo.writing_evaluation_results',N'U') IS NULL CREATE TABLE dbo.writing_evaluation_results(evaluation_id uniqueidentifier PRIMARY KEY REFERENCES dbo.writing_evaluations(id),outcome varchar(24) NOT NULL,task_score int NULL,organisation_score int NULL,vocabulary_score int NULL,grammar_score int NULL,practice_score int NULL,report_json nvarchar(max) NOT NULL,created_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),CONSTRAINT ck_writing_result_json CHECK(ISJSON(report_json)=1),CONSTRAINT ck_writing_scores CHECK((outcome='SCORED' AND task_score BETWEEN 0 AND 5 AND organisation_score BETWEEN 0 AND 5 AND vocabulary_score BETWEEN 0 AND 5 AND grammar_score BETWEEN 0 AND 5 AND practice_score=5*(task_score+organisation_score+vocabulary_score+grammar_score) AND practice_score IS NOT NULL AND task_score IS NOT NULL AND organisation_score IS NOT NULL AND vocabulary_score IS NOT NULL AND grammar_score IS NOT NULL) OR (outcome='NOT_ASSESSABLE' AND task_score IS NULL AND organisation_score IS NULL AND vocabulary_score IS NULL AND grammar_score IS NULL AND practice_score IS NULL)));
-- Receipt không chứa bài; không prune để không cho key cũ tái tạo mutation. Audit chỉ editorial.
IF OBJECT_ID(N'dbo.writing_operations',N'U') IS NULL CREATE TABLE dbo.writing_operations(user_id nvarchar(36) NOT NULL,action varchar(32) NOT NULL,resource_id varchar(100) NOT NULL,operation_key varchar(100) NOT NULL,request_hash char(64) NOT NULL,receipt_json nvarchar(2000) NOT NULL,created_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),PRIMARY KEY(user_id,action,resource_id,operation_key),CONSTRAINT ck_writing_receipt CHECK(ISJSON(receipt_json)=1));
IF OBJECT_ID(N'dbo.writing_content_audit',N'U') IS NULL CREATE TABLE dbo.writing_content_audit(id bigint IDENTITY PRIMARY KEY,actor nvarchar(36) NOT NULL,lesson_id uniqueidentifier NOT NULL REFERENCES dbo.writing_lessons(id),action varchar(32) NOT NULL,revision bigint NOT NULL,reason nvarchar(500),created_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME());
COMMIT TRAN;
GO
-- Chặn sửa/xóa snapshot bằng lệnh thông thường; purge do chủ dự án duyệt cần quy trình riêng có backup.
CREATE OR ALTER TRIGGER dbo.writing_submission_immutable ON dbo.writing_submissions INSTEAD OF UPDATE,DELETE AS THROW 51001,N'Writing submissions are immutable; approved privacy purge required.',1;
GO
-- Bản đã publish chỉ được đổi trạng thái; nội dung/identity/version không bị viết đè.
CREATE OR ALTER TRIGGER dbo.writing_version_immutable ON dbo.writing_lesson_versions AFTER UPDATE AS
BEGIN
 IF EXISTS(SELECT 1 FROM deleted d JOIN inserted i ON i.id=d.id WHERE d.state<>'DRAFT' AND (i.document_json<>d.document_json OR i.lesson_id<>d.lesson_id OR i.version_number<>d.version_number OR i.title<>d.title OR i.level<>d.level OR i.task_type<>d.task_type)) THROW 51002,N'Published Writing content is immutable.',1;
END;
GO
-- Xác minh cấu trúc/index/trigger, tuyệt đối không đọc raw bài viết.
SELECT name FROM sys.tables WHERE name LIKE 'writing_%' OR name LIKE 'module_topic%' ORDER BY name;
SELECT name,is_unique,filter_definition FROM sys.indexes WHERE object_id IN(OBJECT_ID('writing_works'),OBJECT_ID('writing_lesson_versions')) AND name IS NOT NULL;
SELECT name,is_disabled FROM sys.triggers WHERE name LIKE 'writing_%';
-- Rollback: tắt learner/write/grading flags và route Writing, dừng worker; giữ DB/lịch sử và backup riêng DB mới.
-- Không DROP/restore tự động. Nếu chưa có dữ liệu người học, owner có thể duyệt xóa DB mới sau backup và kiểm tra dependency.
-- Nếu đã có bài nộp, rollback ứng dụng về trạng thái chỉ đọc; không xóa lịch sử để hoàn tác.
