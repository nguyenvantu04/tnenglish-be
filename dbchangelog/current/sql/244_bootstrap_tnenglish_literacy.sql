/* 244 - Bo cai day du catalog hien hanh: tnenglish_literacy, tnenglish-clean-20261213_v9.
Muc dich: cai DB moi/rong; khong nang cap, ghi de hoac reset DB dang dung.
Khong BREAKING voi DB cu vi guard tu choi truoc khi ghi.
Rollback: loi tu rollback transaction cua DB nay; DB rong co the con.
Neu can huy cai dat: operator kiem tra marker va ten DB, backup du lieu moi, xu ly thu cong.
Khong tu DROP DB va khong dung snapshot de rollback DB da su dung. */
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
USE [master];
GO
-- Tao DB moi neu chua co, giu collation nguon; khong sua DB da co.
IF DB_ID(N'tnenglish_literacy') IS NULL EXEC(N'CREATE DATABASE [tnenglish_literacy] COLLATE SQL_Latin1_General_CP1_CI_AS');
GO
USE [tnenglish_literacy];
GO
-- Chi chap nhan DB rong hoac bo qua READY dung goi; khong ghi de du lieu.
IF OBJECT_ID(N'dbo.bootstrap_installation',N'U') IS NOT NULL
BEGIN
 DECLARE @ready bit=0;
 EXEC sys.sp_executesql N'SELECT @r=1 FROM dbo.bootstrap_installation WHERE package_id=N''tnenglish-clean-20261213_v9'' AND status=N''READY''',N'@r bit OUTPUT',@r=@ready OUTPUT;
 IF @ready<>1 THROW 51239,N'Marker khac goi; can migration, khong ghi de.',1;
 PRINT N'BOOTSTRAP_SKIP_READY tnenglish_literacy';
 SET NOEXEC ON;
END
ELSE IF EXISTS(SELECT 1 FROM sys.objects WHERE is_ms_shipped=0 AND type NOT IN ('S','IT')) THROW 51239,N'DB da co doi tuong; khong ghi de.',1;
GO
BEGIN TRANSACTION;
GO
-- Marker nam trong cung transaction voi schema va seed.
CREATE TABLE dbo.bootstrap_installation(package_id nvarchar(100) NOT NULL PRIMARY KEY,status nvarchar(20) NOT NULL CHECK(status IN(N'INSTALLING',N'READY')),installed_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME());
INSERT dbo.bootstrap_installation(package_id,status) VALUES(N'tnenglish-clean-20261213_v9',N'INSTALLING');
GO
-- Tao schema module, khong thay doi default schema cua login.
IF SCHEMA_ID(N'reading') IS NULL EXEC(N'CREATE SCHEMA [reading] AUTHORIZATION dbo');
GO
-- Tao schema module, khong thay doi default schema cua login.
IF SCHEMA_ID(N'writing') IS NULL EXEC(N'CREATE SCHEMA [writing] AUTHORIZATION dbo');
GO
-- Khoi schema 1: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 2: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 3: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 4: bang, cot, constraint va index hien hanh.
CREATE TABLE [reading].[module_topic_audit](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[topic_id] [bigint] NOT NULL,
	[actor] [nvarchar](200) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[action] [varchar](32) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[topic_version] [bigint] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 5: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 6: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 7: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 8: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 9: bang, cot, constraint va index hien hanh.
CREATE TABLE [reading].[module_topics](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[name] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[name_en] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[slug] [varchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[topic_version] [bigint] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
UNIQUE NONCLUSTERED 
(
	[slug] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
 CONSTRAINT [uq_reading_topic_name] UNIQUE NONCLUSTERED 
(
	[name] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 10: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 11: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 12: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 13: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 14: bang, cot, constraint va index hien hanh.
CREATE TABLE [reading].[reading_ai_explanations](
	[attempt_id] [uniqueidentifier] NOT NULL,
	[slot_id] [varchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[language] [varchar](2) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[prompt_version] [int] NOT NULL,
	[state] [varchar](10) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[lease_id] [uniqueidentifier] NOT NULL,
	[lease_until] [datetime2](7) NOT NULL,
	[payload_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[expires_at] [datetime2](7) NULL,
	[feedback] [varchar](10) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[updated_at] [datetime2](7) NOT NULL,
 CONSTRAINT [pk_reading_ai_explanations] PRIMARY KEY CLUSTERED 
(
	[attempt_id] ASC,
	[slot_id] ASC,
	[language] ASC,
	[prompt_version] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 15: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 16: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 17: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 18: bang, cot, constraint va index hien hanh.
CREATE TABLE [reading].[reading_ai_usage](
	[id] [uniqueidentifier] NOT NULL,
	[user_id] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
 CONSTRAINT [pk_reading_ai_usage] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 19: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 20: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 21: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 22: bang, cot, constraint va index hien hanh.
CREATE TABLE [reading].[reading_attempt_answers](
	[attempt_id] [uniqueidentifier] NOT NULL,
	[slot_id] [varchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[answer_json] [nvarchar](2000) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[review_flag] [bit] NOT NULL,
	[answer_state] [varchar](12) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[updated_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[attempt_id] ASC,
	[slot_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 23: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 24: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 25: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 26: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 27: bang, cot, constraint va index hien hanh.
CREATE TABLE [reading].[reading_attempt_results](
	[attempt_id] [uniqueidentifier] NOT NULL,
	[slot_id] [varchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[result_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[attempt_id] ASC,
	[slot_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 28: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 29: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 30: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 31: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 32: bang, cot, constraint va index hien hanh.
CREATE TABLE [reading].[reading_attempts](
	[id] [uniqueidentifier] NOT NULL,
	[user_id] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[lesson_id] [uniqueidentifier] NOT NULL,
	[version_id] [uniqueidentifier] NOT NULL,
	[status] [varchar](16) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[attempt_revision] [bigint] NOT NULL,
	[started_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NOT NULL,
	[submitted_at] [datetime2](7) NULL,
	[correct_count] [int] NULL,
	[total] [int] NULL,
	[percentage] [int] NULL,
	[scoring_policy_version] [int] NOT NULL,
	[seen_feedback_before_start] [bit] NOT NULL,
	[closed_reason] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[last_operation_id] [varchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 33: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 34: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 35: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 36: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 37: bang, cot, constraint va index hien hanh.
CREATE TABLE [reading].[reading_content_audit](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[actor] [nvarchar](200) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[action] [varchar](32) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[lesson_id] [uniqueidentifier] NOT NULL,
	[version_id] [uniqueidentifier] NULL,
	[revision] [bigint] NOT NULL,
	[reason] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 38: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 39: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 40: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 41: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 42: bang, cot, constraint va index hien hanh.
CREATE TABLE [reading].[reading_lesson_versions](
	[id] [uniqueidentifier] NOT NULL,
	[lesson_id] [uniqueidentifier] NOT NULL,
	[version_number] [int] NOT NULL,
	[state] [varchar](16) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[title] [nvarchar](200) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[level] [varchar](2) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[category_id] [bigint] NULL,
	[metadata_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[public_content_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[private_key_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[word_count] [int] NOT NULL,
	[slot_count] [int] NOT NULL,
	[schema_version] [int] NOT NULL,
	[normalizer_version] [varchar](32) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[row_revision] [bigint] NOT NULL,
	[published_at] [datetime2](7) NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
 CONSTRAINT [uq_reading_version] UNIQUE NONCLUSTERED 
(
	[lesson_id] ASC,
	[version_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
 CONSTRAINT [uq_reading_version_owner] UNIQUE NONCLUSTERED 
(
	[lesson_id] ASC,
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 43: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 44: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 45: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 46: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 47: bang, cot, constraint va index hien hanh.
CREATE TABLE [reading].[reading_lessons](
	[id] [uniqueidentifier] NOT NULL,
	[lifecycle] [varchar](16) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[published_version_id] [uniqueidentifier] NULL,
	[access_blocked] [bit] NOT NULL,
	[row_revision] [bigint] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NOT NULL,
	[actor] [nvarchar](200) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 48: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 49: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 50: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 51: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 52: bang, cot, constraint va index hien hanh.
CREATE TABLE [reading].[reading_operations](
	[user_id] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[action] [varchar](32) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[resource_id] [varchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[operation_key] [varchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[request_hash] [char](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[receipt_json] [nvarchar](2000) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[user_id] ASC,
	[action] ASC,
	[resource_id] ASC,
	[operation_key] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 53: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 54: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 55: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 56: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 57: bang, cot, constraint va index hien hanh.
CREATE TABLE [writing].[module_topic_audit](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[topic_id] [bigint] NOT NULL,
	[actor] [nvarchar](200) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[action] [varchar](32) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[topic_version] [bigint] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 58: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 59: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 60: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 61: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 62: bang, cot, constraint va index hien hanh.
CREATE TABLE [writing].[module_topics](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[name] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[name_en] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[slug] [varchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[topic_version] [bigint] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
UNIQUE NONCLUSTERED 
(
	[slug] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
UNIQUE NONCLUSTERED 
(
	[name] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 63: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 64: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 65: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 66: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 67: bang, cot, constraint va index hien hanh.
CREATE TABLE [writing].[writing_content_audit](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[actor] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[lesson_id] [uniqueidentifier] NOT NULL,
	[action] [varchar](32) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[revision] [bigint] NOT NULL,
	[reason] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 68: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 69: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 70: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 71: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 72: bang, cot, constraint va index hien hanh.
CREATE TABLE [writing].[writing_evaluation_results](
	[evaluation_id] [uniqueidentifier] NOT NULL,
	[outcome] [varchar](24) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[task_score] [int] NULL,
	[organisation_score] [int] NULL,
	[vocabulary_score] [int] NULL,
	[grammar_score] [int] NULL,
	[practice_score] [int] NULL,
	[report_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[evaluation_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 73: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 74: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 75: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 76: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 77: bang, cot, constraint va index hien hanh.
CREATE TABLE [writing].[writing_evaluations](
	[id] [uniqueidentifier] NOT NULL,
	[submission_id] [uniqueidentifier] NOT NULL,
	[user_id] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[sequence] [int] NOT NULL,
	[state] [varchar](24) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[is_retry] [bit] NOT NULL,
	[quota_date] [date] NOT NULL,
	[config_hash] [char](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[model] [nvarchar](200) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[prompt_version] [varchar](40) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[claim_token] [uniqueidentifier] NULL,
	[lease_until] [datetime2](7) NULL,
	[dispatched_at] [datetime2](7) NULL,
	[completed_at] [datetime2](7) NULL,
	[error_code] [varchar](80) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[reservation_state] [varchar](16) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[usage_state] [varchar](16) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[input_tokens] [bigint] NULL,
	[output_tokens] [bigint] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[ai_connection_id] [uniqueidentifier] NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
 CONSTRAINT [uq_writing_evaluation] UNIQUE NONCLUSTERED 
(
	[submission_id] ASC,
	[sequence] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 78: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 79: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 80: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 81: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 82: bang, cot, constraint va index hien hanh.
CREATE TABLE [writing].[writing_lesson_versions](
	[id] [uniqueidentifier] NOT NULL,
	[lesson_id] [uniqueidentifier] NOT NULL,
	[version_number] [int] NOT NULL,
	[state] [varchar](16) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[title] [nvarchar](200) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[level] [varchar](2) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[task_type] [varchar](16) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[category_id] [bigint] NULL,
	[document_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[row_revision] [bigint] NOT NULL,
	[published_at] [datetime2](7) NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
 CONSTRAINT [uq_writing_version] UNIQUE NONCLUSTERED 
(
	[lesson_id] ASC,
	[version_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
 CONSTRAINT [uq_writing_version_owner] UNIQUE NONCLUSTERED 
(
	[lesson_id] ASC,
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 83: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 84: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 85: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 86: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 87: bang, cot, constraint va index hien hanh.
CREATE TABLE [writing].[writing_lessons](
	[id] [uniqueidentifier] NOT NULL,
	[lifecycle] [varchar](16) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[published_version_id] [uniqueidentifier] NULL,
	[access_blocked] [bit] NOT NULL,
	[row_revision] [bigint] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 88: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 89: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 90: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 91: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 92: bang, cot, constraint va index hien hanh.
CREATE TABLE [writing].[writing_operations](
	[user_id] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[action] [varchar](32) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[resource_id] [varchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[operation_key] [varchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[request_hash] [char](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[receipt_json] [nvarchar](2000) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[user_id] ASC,
	[action] ASC,
	[resource_id] ASC,
	[operation_key] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 93: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 94: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 95: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 96: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 97: bang, cot, constraint va index hien hanh.
CREATE TABLE [writing].[writing_submissions](
	[id] [uniqueidentifier] NOT NULL,
	[work_id] [uniqueidentifier] NOT NULL,
	[sequence] [int] NOT NULL,
	[submitted_text] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[text_hash] [char](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[word_count] [int] NOT NULL,
	[segments_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[policy_version] [varchar](40) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[submitted_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
 CONSTRAINT [uq_writing_submission] UNIQUE NONCLUSTERED 
(
	[work_id] ASC,
	[sequence] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 98: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 99: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 100: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 101: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 102: bang, cot, constraint va index hien hanh.
CREATE TABLE [writing].[writing_task_type_audit](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[type_id] [uniqueidentifier] NOT NULL,
	[actor] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[action] [varchar](16) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[revision] [bigint] NOT NULL,
	[document_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 103: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 104: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 105: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 106: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 107: bang, cot, constraint va index hien hanh.
CREATE TABLE [writing].[writing_task_types](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](16) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[name_vi] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[name_en] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[description_vi] [nvarchar](600) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[description_en] [nvarchar](600) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[sort_order] [int] NOT NULL,
	[active] [bit] NOT NULL,
	[row_revision] [bigint] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NOT NULL,
 CONSTRAINT [pk_writing_task_types] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
 CONSTRAINT [uq_writing_task_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 108: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 109: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 110: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 111: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 112: bang, cot, constraint va index hien hanh.
CREATE TABLE [writing].[writing_works](
	[id] [uniqueidentifier] NOT NULL,
	[user_id] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[lesson_id] [uniqueidentifier] NOT NULL,
	[version_id] [uniqueidentifier] NOT NULL,
	[lifecycle] [varchar](16) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[mode] [varchar](16) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[active_edit_ref] [uniqueidentifier] NULL,
	[draft_text] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[draft_hash] [char](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[row_revision] [bigint] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 113: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 114: bang, cot, constraint va index hien hanh.
CREATE NONCLUSTERED INDEX [ix_reading_ai_usage_time] ON [reading].[reading_ai_usage]
(
	[created_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 115: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON

GO
-- Khoi schema 116: bang, cot, constraint va index hien hanh.
CREATE NONCLUSTERED INDEX [ix_reading_ai_usage_user] ON [reading].[reading_ai_usage]
(
	[user_id] ASC,
	[created_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 117: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON

GO
-- Khoi schema 118: bang, cot, constraint va index hien hanh.
CREATE NONCLUSTERED INDEX [ix_reading_history] ON [reading].[reading_attempts]
(
	[user_id] ASC,
	[updated_at] DESC,
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 119: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON

GO
-- Khoi schema 120: bang, cot, constraint va index hien hanh.
CREATE UNIQUE NONCLUSTERED INDEX [uq_reading_active] ON [reading].[reading_attempts]
(
	[user_id] ASC,
	[lesson_id] ASC
)
WHERE ([status]='IN_PROGRESS')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 121: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON

GO
-- Khoi schema 122: bang, cot, constraint va index hien hanh.
CREATE NONCLUSTERED INDEX [ix_reading_catalog] ON [reading].[reading_lesson_versions]
(
	[state] ASC,
	[level] ASC,
	[category_id] ASC,
	[published_at] DESC
)
INCLUDE([title],[word_count],[slot_count],[lesson_id]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 123: bang, cot, constraint va index hien hanh.
CREATE UNIQUE NONCLUSTERED INDEX [uq_reading_one_draft] ON [reading].[reading_lesson_versions]
(
	[lesson_id] ASC
)
WHERE ([state]='DRAFT')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 124: bang, cot, constraint va index hien hanh.
CREATE UNIQUE NONCLUSTERED INDEX [uq_reading_one_live] ON [reading].[reading_lesson_versions]
(
	[lesson_id] ASC
)
WHERE ([state]='PUBLISHED')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 125: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON

GO
-- Khoi schema 126: bang, cot, constraint va index hien hanh.
CREATE NONCLUSTERED INDEX [ix_writing_jobs] ON [writing].[writing_evaluations]
(
	[state] ASC,
	[created_at] ASC,
	[id] ASC
)
INCLUDE([user_id],[submission_id],[lease_until]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 127: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON

GO
-- Khoi schema 128: bang, cot, constraint va index hien hanh.
CREATE NONCLUSTERED INDEX [ix_writing_quota] ON [writing].[writing_evaluations]
(
	[quota_date] ASC,
	[user_id] ASC,
	[is_retry] ASC
)
INCLUDE([state],[reservation_state]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 129: bang, cot, constraint va index hien hanh.
CREATE UNIQUE NONCLUSTERED INDEX [uq_writing_draft] ON [writing].[writing_lesson_versions]
(
	[lesson_id] ASC
)
WHERE ([state]='DRAFT')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 130: bang, cot, constraint va index hien hanh.
CREATE UNIQUE NONCLUSTERED INDEX [uq_writing_live] ON [writing].[writing_lesson_versions]
(
	[lesson_id] ASC
)
WHERE ([state]='PUBLISHED')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 131: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON

GO
-- Khoi schema 132: bang, cot, constraint va index hien hanh.
CREATE NONCLUSTERED INDEX [ix_writing_history] ON [writing].[writing_works]
(
	[user_id] ASC,
	[updated_at] DESC,
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 133: bang, cot, constraint va index hien hanh.
CREATE UNIQUE NONCLUSTERED INDEX [uq_writing_edit_ref] ON [writing].[writing_works]
(
	[active_edit_ref] ASC
)
WHERE ([active_edit_ref] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 134: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON

GO
-- Khoi schema 135: bang, cot, constraint va index hien hanh.
CREATE UNIQUE NONCLUSTERED INDEX [uq_writing_open] ON [writing].[writing_works]
(
	[user_id] ASC,
	[lesson_id] ASC
)
WHERE ([lifecycle]='OPEN')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 136: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[module_topics] ADD  DEFAULT ((1)) FOR [is_active]
GO
-- Khoi schema 137: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[module_topics] ADD  DEFAULT ((0)) FOR [topic_version]
GO
-- Khoi schema 138: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_ai_explanations] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khoi schema 139: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_ai_usage] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khoi schema 140: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_attempt_answers] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khoi schema 141: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_attempts] ADD  DEFAULT ('IN_PROGRESS') FOR [status]
GO
-- Khoi schema 142: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_attempts] ADD  DEFAULT ((0)) FOR [attempt_revision]
GO
-- Khoi schema 143: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_attempts] ADD  DEFAULT (sysutcdatetime()) FOR [started_at]
GO
-- Khoi schema 144: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_attempts] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khoi schema 145: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_attempts] ADD  DEFAULT ((1)) FOR [scoring_policy_version]
GO
-- Khoi schema 146: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_attempts] ADD  DEFAULT ((0)) FOR [seen_feedback_before_start]
GO
-- Khoi schema 147: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_content_audit] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khoi schema 148: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_lesson_versions] ADD  DEFAULT ((0)) FOR [word_count]
GO
-- Khoi schema 149: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_lesson_versions] ADD  DEFAULT ((0)) FOR [slot_count]
GO
-- Khoi schema 150: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_lesson_versions] ADD  DEFAULT ((1)) FOR [schema_version]
GO
-- Khoi schema 151: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_lesson_versions] ADD  DEFAULT ('EXACT_NORMALIZED_V1') FOR [normalizer_version]
GO
-- Khoi schema 152: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_lesson_versions] ADD  DEFAULT ((0)) FOR [row_revision]
GO
-- Khoi schema 153: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_lessons] ADD  DEFAULT ('DRAFT') FOR [lifecycle]
GO
-- Khoi schema 154: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_lessons] ADD  DEFAULT ((0)) FOR [access_blocked]
GO
-- Khoi schema 155: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_lessons] ADD  DEFAULT ((0)) FOR [row_revision]
GO
-- Khoi schema 156: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_lessons] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khoi schema 157: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_lessons] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khoi schema 158: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_operations] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khoi schema 159: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[module_topics] ADD  DEFAULT ((1)) FOR [is_active]
GO
-- Khoi schema 160: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[module_topics] ADD  DEFAULT ((0)) FOR [topic_version]
GO
-- Khoi schema 161: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_content_audit] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khoi schema 162: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_evaluation_results] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khoi schema 163: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_evaluations] ADD  DEFAULT ('QUEUED') FOR [state]
GO
-- Khoi schema 164: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_evaluations] ADD  DEFAULT ('TN_GENERAL_WRITING_V1') FOR [prompt_version]
GO
-- Khoi schema 165: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_evaluations] ADD  DEFAULT ('RESERVED') FOR [reservation_state]
GO
-- Khoi schema 166: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_evaluations] ADD  DEFAULT ('UNKNOWN') FOR [usage_state]
GO
-- Khoi schema 167: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_evaluations] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khoi schema 168: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_lesson_versions] ADD  DEFAULT ('DRAFT') FOR [state]
GO
-- Khoi schema 169: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_lesson_versions] ADD  DEFAULT ((0)) FOR [row_revision]
GO
-- Khoi schema 170: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_lessons] ADD  DEFAULT ('DRAFT') FOR [lifecycle]
GO
-- Khoi schema 171: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_lessons] ADD  DEFAULT ((0)) FOR [access_blocked]
GO
-- Khoi schema 172: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_lessons] ADD  DEFAULT ((0)) FOR [row_revision]
GO
-- Khoi schema 173: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_lessons] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khoi schema 174: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_lessons] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khoi schema 175: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_operations] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khoi schema 176: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_submissions] ADD  DEFAULT (sysutcdatetime()) FOR [submitted_at]
GO
-- Khoi schema 177: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_task_type_audit] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khoi schema 178: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_task_types] ADD  DEFAULT (N'') FOR [description_vi]
GO
-- Khoi schema 179: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_task_types] ADD  DEFAULT (N'') FOR [description_en]
GO
-- Khoi schema 180: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_task_types] ADD  DEFAULT ((0)) FOR [sort_order]
GO
-- Khoi schema 181: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_task_types] ADD  DEFAULT ((1)) FOR [active]
GO
-- Khoi schema 182: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_task_types] ADD  DEFAULT ((0)) FOR [row_revision]
GO
-- Khoi schema 183: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_task_types] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khoi schema 184: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_task_types] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khoi schema 185: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_works] ADD  DEFAULT ('OPEN') FOR [lifecycle]
GO
-- Khoi schema 186: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_works] ADD  DEFAULT ('EDITING') FOR [mode]
GO
-- Khoi schema 187: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_works] ADD  DEFAULT (N'') FOR [draft_text]
GO
-- Khoi schema 188: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_works] ADD  DEFAULT ((0)) FOR [row_revision]
GO
-- Khoi schema 189: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_works] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khoi schema 190: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_works] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khoi schema 191: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[module_topic_audit]  WITH CHECK ADD FOREIGN KEY([topic_id])
REFERENCES [reading].[module_topics] ([id])
GO
-- Khoi schema 192: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_ai_explanations]  WITH CHECK ADD  CONSTRAINT [fk_reading_ai_result] FOREIGN KEY([attempt_id], [slot_id])
REFERENCES [reading].[reading_attempt_results] ([attempt_id], [slot_id])
GO
-- Khoi schema 193: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_ai_explanations] CHECK CONSTRAINT [fk_reading_ai_result]
GO
-- Khoi schema 194: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_attempt_answers]  WITH CHECK ADD FOREIGN KEY([attempt_id])
REFERENCES [reading].[reading_attempts] ([id])
GO
-- Khoi schema 195: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_attempt_results]  WITH CHECK ADD FOREIGN KEY([attempt_id])
REFERENCES [reading].[reading_attempts] ([id])
GO
-- Khoi schema 196: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_attempts]  WITH CHECK ADD  CONSTRAINT [fk_reading_attempt_version] FOREIGN KEY([lesson_id], [version_id])
REFERENCES [reading].[reading_lesson_versions] ([lesson_id], [id])
GO
-- Khoi schema 197: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_attempts] CHECK CONSTRAINT [fk_reading_attempt_version]
GO
-- Khoi schema 198: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_content_audit]  WITH CHECK ADD FOREIGN KEY([lesson_id])
REFERENCES [reading].[reading_lessons] ([id])
GO
-- Khoi schema 199: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_lesson_versions]  WITH CHECK ADD FOREIGN KEY([category_id])
REFERENCES [reading].[module_topics] ([id])
GO
-- Khoi schema 200: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_lesson_versions]  WITH CHECK ADD FOREIGN KEY([lesson_id])
REFERENCES [reading].[reading_lessons] ([id])
GO
-- Khoi schema 201: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_lessons]  WITH CHECK ADD  CONSTRAINT [fk_reading_live_version] FOREIGN KEY([id], [published_version_id])
REFERENCES [reading].[reading_lesson_versions] ([lesson_id], [id])
GO
-- Khoi schema 202: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_lessons] CHECK CONSTRAINT [fk_reading_live_version]
GO
-- Khoi schema 203: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[module_topic_audit]  WITH CHECK ADD FOREIGN KEY([topic_id])
REFERENCES [writing].[module_topics] ([id])
GO
-- Khoi schema 204: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_content_audit]  WITH CHECK ADD FOREIGN KEY([lesson_id])
REFERENCES [writing].[writing_lessons] ([id])
GO
-- Khoi schema 205: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_evaluation_results]  WITH CHECK ADD FOREIGN KEY([evaluation_id])
REFERENCES [writing].[writing_evaluations] ([id])
GO
-- Khoi schema 206: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_evaluations]  WITH CHECK ADD FOREIGN KEY([submission_id])
REFERENCES [writing].[writing_submissions] ([id])
GO
-- Khoi schema 207: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_lesson_versions]  WITH CHECK ADD FOREIGN KEY([category_id])
REFERENCES [writing].[module_topics] ([id])
GO
-- Khoi schema 208: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_lesson_versions]  WITH CHECK ADD FOREIGN KEY([lesson_id])
REFERENCES [writing].[writing_lessons] ([id])
GO
-- Khoi schema 209: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_lesson_versions]  WITH CHECK ADD  CONSTRAINT [fk_writing_version_type] FOREIGN KEY([task_type])
REFERENCES [writing].[writing_task_types] ([code])
GO
-- Khoi schema 210: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_lesson_versions] CHECK CONSTRAINT [fk_writing_version_type]
GO
-- Khoi schema 211: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_lessons]  WITH CHECK ADD  CONSTRAINT [fk_writing_live] FOREIGN KEY([id], [published_version_id])
REFERENCES [writing].[writing_lesson_versions] ([lesson_id], [id])
GO
-- Khoi schema 212: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_lessons] CHECK CONSTRAINT [fk_writing_live]
GO
-- Khoi schema 213: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_submissions]  WITH CHECK ADD FOREIGN KEY([work_id])
REFERENCES [writing].[writing_works] ([id])
GO
-- Khoi schema 214: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_task_type_audit]  WITH CHECK ADD FOREIGN KEY([type_id])
REFERENCES [writing].[writing_task_types] ([id])
GO
-- Khoi schema 215: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_works]  WITH CHECK ADD  CONSTRAINT [fk_writing_work_version] FOREIGN KEY([lesson_id], [version_id])
REFERENCES [writing].[writing_lesson_versions] ([lesson_id], [id])
GO
-- Khoi schema 216: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_works] CHECK CONSTRAINT [fk_writing_work_version]
GO
-- Khoi schema 217: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_ai_explanations]  WITH CHECK ADD  CONSTRAINT [ck_reading_ai_feedback] CHECK  (([feedback] IS NULL OR ([feedback]='UNCLEAR' OR [feedback]='HELPFUL')))
GO
-- Khoi schema 218: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_ai_explanations] CHECK CONSTRAINT [ck_reading_ai_feedback]
GO
-- Khoi schema 219: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_ai_explanations]  WITH CHECK ADD  CONSTRAINT [ck_reading_ai_language] CHECK  (([language]='en' OR [language]='vi'))
GO
-- Khoi schema 220: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_ai_explanations] CHECK CONSTRAINT [ck_reading_ai_language]
GO
-- Khoi schema 221: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_ai_explanations]  WITH CHECK ADD  CONSTRAINT [ck_reading_ai_payload] CHECK  (([payload_json] IS NULL OR isjson([payload_json])=(1)))
GO
-- Khoi schema 222: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_ai_explanations] CHECK CONSTRAINT [ck_reading_ai_payload]
GO
-- Khoi schema 223: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_ai_explanations]  WITH CHECK ADD  CONSTRAINT [ck_reading_ai_ready] CHECK  (([state]<>'READY' OR [payload_json] IS NOT NULL AND [expires_at] IS NOT NULL))
GO
-- Khoi schema 224: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_ai_explanations] CHECK CONSTRAINT [ck_reading_ai_ready]
GO
-- Khoi schema 225: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_ai_explanations]  WITH CHECK ADD  CONSTRAINT [ck_reading_ai_state] CHECK  (([state]='FAILED' OR [state]='READY' OR [state]='PENDING'))
GO
-- Khoi schema 226: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_ai_explanations] CHECK CONSTRAINT [ck_reading_ai_state]
GO
-- Khoi schema 227: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_attempt_answers]  WITH CHECK ADD  CONSTRAINT [ck_reading_answer_json] CHECK  ((isjson([answer_json])=(1)))
GO
-- Khoi schema 228: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_attempt_answers] CHECK CONSTRAINT [ck_reading_answer_json]
GO
-- Khoi schema 229: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_attempt_answers]  WITH CHECK ADD  CONSTRAINT [ck_reading_answer_state] CHECK  (([answer_state]='UNANSWERED' OR [answer_state]='ANSWERED'))
GO
-- Khoi schema 230: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_attempt_answers] CHECK CONSTRAINT [ck_reading_answer_state]
GO
-- Khoi schema 231: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_attempt_results]  WITH CHECK ADD  CONSTRAINT [ck_reading_result_json] CHECK  ((isjson([result_json])=(1)))
GO
-- Khoi schema 232: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_attempt_results] CHECK CONSTRAINT [ck_reading_result_json]
GO
-- Khoi schema 233: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_attempts]  WITH CHECK ADD  CONSTRAINT [ck_reading_attempt_status] CHECK  (([status]='CANCELLED' OR [status]='ABANDONED' OR [status]='SUBMITTED' OR [status]='IN_PROGRESS'))
GO
-- Khoi schema 234: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_attempts] CHECK CONSTRAINT [ck_reading_attempt_status]
GO
-- Khoi schema 235: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_attempts]  WITH CHECK ADD  CONSTRAINT [ck_reading_score] CHECK  (([status]='SUBMITTED' AND [correct_count] IS NOT NULL AND [total]>(0) AND ([correct_count]>=(0) AND [correct_count]<=[total]) AND ([percentage]>=(0) AND [percentage]<=(100)) OR [status]<>'SUBMITTED' AND [correct_count] IS NULL AND [total] IS NULL AND [percentage] IS NULL))
GO
-- Khoi schema 236: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_attempts] CHECK CONSTRAINT [ck_reading_score]
GO
-- Khoi schema 237: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_lesson_versions]  WITH CHECK ADD  CONSTRAINT [ck_reading_version_json] CHECK  ((isjson([metadata_json])=(1) AND isjson([public_content_json])=(1) AND isjson([private_key_json])=(1)))
GO
-- Khoi schema 238: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_lesson_versions] CHECK CONSTRAINT [ck_reading_version_json]
GO
-- Khoi schema 239: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_lesson_versions]  WITH CHECK ADD  CONSTRAINT [ck_reading_version_state] CHECK  (([state]='SUPERSEDED' OR [state]='PUBLISHED' OR [state]='DRAFT'))
GO
-- Khoi schema 240: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_lesson_versions] CHECK CONSTRAINT [ck_reading_version_state]
GO
-- Khoi schema 241: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_lessons]  WITH CHECK ADD  CONSTRAINT [ck_reading_lifecycle] CHECK  (([lifecycle]='ARCHIVED' OR [lifecycle]='PUBLISHED' OR [lifecycle]='DRAFT'))
GO
-- Khoi schema 242: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_lessons] CHECK CONSTRAINT [ck_reading_lifecycle]
GO
-- Khoi schema 243: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_operations]  WITH CHECK ADD  CONSTRAINT [ck_reading_receipt_json] CHECK  ((isjson([receipt_json])=(1)))
GO
-- Khoi schema 244: bang, cot, constraint va index hien hanh.
ALTER TABLE [reading].[reading_operations] CHECK CONSTRAINT [ck_reading_receipt_json]
GO
-- Khoi schema 245: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_evaluation_results]  WITH CHECK ADD  CONSTRAINT [ck_writing_result_json] CHECK  ((isjson([report_json])=(1)))
GO
-- Khoi schema 246: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_evaluation_results] CHECK CONSTRAINT [ck_writing_result_json]
GO
-- Khoi schema 247: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_evaluation_results]  WITH CHECK ADD  CONSTRAINT [ck_writing_scores] CHECK  (([outcome]='SCORED' AND ([task_score]>=(0) AND [task_score]<=(5)) AND ([organisation_score]>=(0) AND [organisation_score]<=(5)) AND ([vocabulary_score]>=(0) AND [vocabulary_score]<=(5)) AND ([grammar_score]>=(0) AND [grammar_score]<=(5)) AND [practice_score]=(5)*((([task_score]+[organisation_score])+[vocabulary_score])+[grammar_score]) AND [practice_score] IS NOT NULL AND [task_score] IS NOT NULL AND [organisation_score] IS NOT NULL AND [vocabulary_score] IS NOT NULL AND [grammar_score] IS NOT NULL OR [outcome]='NOT_ASSESSABLE' AND [task_score] IS NULL AND [organisation_score] IS NULL AND [vocabulary_score] IS NULL AND [grammar_score] IS NULL AND [practice_score] IS NULL))
GO
-- Khoi schema 248: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_evaluation_results] CHECK CONSTRAINT [ck_writing_scores]
GO
-- Khoi schema 249: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_evaluations]  WITH CHECK ADD  CONSTRAINT [ck_writing_evaluation] CHECK  ((([state]='FAILED' OR [state]='NOT_ASSESSABLE' OR [state]='SUCCEEDED' OR [state]='RUNNING' OR [state]='QUEUED') AND ([reservation_state]='UNKNOWN' OR [reservation_state]='RELEASED' OR [reservation_state]='CONSUMED' OR [reservation_state]='RESERVED') AND ([usage_state]='UNKNOWN' OR [usage_state]='REPORTED')))
GO
-- Khoi schema 250: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_evaluations] CHECK CONSTRAINT [ck_writing_evaluation]
GO
-- Khoi schema 251: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_lesson_versions]  WITH CHECK ADD  CONSTRAINT [ck_writing_document] CHECK  ((isjson([document_json])=(1)))
GO
-- Khoi schema 252: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_lesson_versions] CHECK CONSTRAINT [ck_writing_document]
GO
-- Khoi schema 253: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_lesson_versions]  WITH CHECK ADD  CONSTRAINT [ck_writing_level] CHECK  (([level]='C2' OR [level]='C1' OR [level]='B2' OR [level]='B1' OR [level]='A2' OR [level]='A1'))
GO
-- Khoi schema 254: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_lesson_versions] CHECK CONSTRAINT [ck_writing_level]
GO
-- Khoi schema 255: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_lesson_versions]  WITH CHECK ADD  CONSTRAINT [ck_writing_version_state] CHECK  (([state]='SUPERSEDED' OR [state]='PUBLISHED' OR [state]='DRAFT'))
GO
-- Khoi schema 256: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_lesson_versions] CHECK CONSTRAINT [ck_writing_version_state]
GO
-- Khoi schema 257: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_lessons]  WITH CHECK ADD  CONSTRAINT [ck_writing_lifecycle] CHECK  (([lifecycle]='ARCHIVED' OR [lifecycle]='PUBLISHED' OR [lifecycle]='DRAFT'))
GO
-- Khoi schema 258: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_lessons] CHECK CONSTRAINT [ck_writing_lifecycle]
GO
-- Khoi schema 259: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_operations]  WITH CHECK ADD  CONSTRAINT [ck_writing_receipt] CHECK  ((isjson([receipt_json])=(1)))
GO
-- Khoi schema 260: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_operations] CHECK CONSTRAINT [ck_writing_receipt]
GO
-- Khoi schema 261: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_submissions]  WITH CHECK ADD  CONSTRAINT [ck_writing_submission] CHECK  (([word_count]>=(5) AND [word_count]<=(1000) AND datalength([submitted_text])<=(20000) AND isjson([segments_json])=(1)))
GO
-- Khoi schema 262: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_submissions] CHECK CONSTRAINT [ck_writing_submission]
GO
-- Khoi schema 263: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_task_type_audit]  WITH CHECK ADD  CONSTRAINT [ck_writing_type_audit_json] CHECK  ((isjson([document_json])=(1)))
GO
-- Khoi schema 264: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_task_type_audit] CHECK CONSTRAINT [ck_writing_type_audit_json]
GO
-- Khoi schema 265: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_task_types]  WITH CHECK ADD  CONSTRAINT [ck_writing_task_type_code] CHECK  ((NOT [code] like ('%[^A-Z0-9_]%') collate Latin1_General_100_BIN2 AND [code] like ('[A-Z]%') collate Latin1_General_100_BIN2))
GO
-- Khoi schema 266: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_task_types] CHECK CONSTRAINT [ck_writing_task_type_code]
GO
-- Khoi schema 267: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_task_types]  WITH CHECK ADD  CONSTRAINT [ck_writing_task_type_fields] CHECK  ((len(ltrim(rtrim([name_vi])))>(0) AND len(ltrim(rtrim([name_en])))>(0) AND ([sort_order]>=(0) AND [sort_order]<=(9999)) AND [row_revision]>=(0)))
GO
-- Khoi schema 268: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_task_types] CHECK CONSTRAINT [ck_writing_task_type_fields]
GO
-- Khoi schema 269: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_works]  WITH CHECK ADD  CONSTRAINT [ck_writing_draft_length] CHECK  ((datalength([draft_text])<=(20000)))
GO
-- Khoi schema 270: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_works] CHECK CONSTRAINT [ck_writing_draft_length]
GO
-- Khoi schema 271: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_works]  WITH CHECK ADD  CONSTRAINT [ck_writing_edit_ref] CHECK  (([lifecycle]='OPEN' AND [mode]='EDITING' AND [active_edit_ref] IS NOT NULL OR ([lifecycle]<>'OPEN' OR [mode]='REVIEW') AND [active_edit_ref] IS NULL))
GO
-- Khoi schema 272: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_works] CHECK CONSTRAINT [ck_writing_edit_ref]
GO
-- Khoi schema 273: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_works]  WITH CHECK ADD  CONSTRAINT [ck_writing_work_state] CHECK  ((([lifecycle]='CANCELLED' OR [lifecycle]='CLOSED' OR [lifecycle]='OPEN') AND ([mode]='REVIEW' OR [mode]='EDITING')))
GO
-- Khoi schema 274: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_works] CHECK CONSTRAINT [ck_writing_work_state]
GO
-- Khoi schema 275: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 276: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 277: bang, cot, constraint va index hien hanh.
-- Khối schema 150: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.

-- Bản đã publish chỉ được đổi trạng thái; nội dung/identity/version không bị viết đè.
CREATE   TRIGGER [writing].[writing_version_immutable] ON [writing].[writing_lesson_versions] AFTER UPDATE AS
BEGIN
 IF EXISTS(SELECT 1 FROM deleted d JOIN inserted i ON i.id=d.id WHERE d.state<>'DRAFT' AND (i.document_json<>d.document_json OR i.lesson_id<>d.lesson_id OR i.version_number<>d.version_number OR i.title<>d.title OR i.level<>d.level OR i.task_type<>d.task_type)) THROW 51002,N'Published Writing content is immutable.',1;
END;


GO
-- Khoi schema 278: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_lesson_versions] ENABLE TRIGGER [writing_version_immutable]
GO
-- Khoi schema 279: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 280: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 281: bang, cot, constraint va index hien hanh.
-- Khối schema 154: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.

-- Chặn sửa/xóa snapshot bằng lệnh thông thường; purge do chủ dự án duyệt cần quy trình riêng có backup.
CREATE   TRIGGER [writing].[writing_submission_immutable] ON [writing].[writing_submissions] INSTEAD OF UPDATE,DELETE AS THROW 51001,N'Writing submissions are immutable; approved privacy purge required.',1;


GO
-- Khoi schema 282: bang, cot, constraint va index hien hanh.
ALTER TABLE [writing].[writing_submissions] ENABLE TRIGGER [writing_submission_immutable]
GO
-- Tam tat FK/CHECK cua reading.module_topic_audit de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [reading].[module_topic_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua reading.module_topics de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [reading].[module_topics] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua reading.reading_ai_explanations de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [reading].[reading_ai_explanations] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua reading.reading_ai_usage de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [reading].[reading_ai_usage] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua reading.reading_attempt_answers de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [reading].[reading_attempt_answers] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua reading.reading_attempt_results de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [reading].[reading_attempt_results] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua reading.reading_attempts de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [reading].[reading_attempts] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua reading.reading_content_audit de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [reading].[reading_content_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua reading.reading_lesson_versions de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [reading].[reading_lesson_versions] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua reading.reading_lessons de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [reading].[reading_lessons] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua reading.reading_operations de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [reading].[reading_operations] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua writing.module_topic_audit de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [writing].[module_topic_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua writing.module_topics de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [writing].[module_topics] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua writing.writing_content_audit de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [writing].[writing_content_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua writing.writing_evaluation_results de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [writing].[writing_evaluation_results] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua writing.writing_evaluations de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [writing].[writing_evaluations] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua writing.writing_lesson_versions de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [writing].[writing_lesson_versions] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua writing.writing_lessons de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [writing].[writing_lessons] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua writing.writing_operations de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [writing].[writing_operations] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua writing.writing_submissions de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [writing].[writing_submissions] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua writing.writing_task_type_audit de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [writing].[writing_task_type_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua writing.writing_task_types de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [writing].[writing_task_types] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua writing.writing_works de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [writing].[writing_works] NOCHECK CONSTRAINT ALL;
GO
-- Nap [reading].[module_topics]: 5 dong CATALOG; khong lay tai khoan, token, payment hay provider secret.
SET IDENTITY_INSERT [reading].[module_topics] ON;
INSERT [reading].[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version]) VALUES(1,N'Cuộc sống hằng ngày',N'Everyday life',N'everyday',N'Nội dung đọc tiếng Anh từ nguồn có quyền tái sử dụng.',1,0);
INSERT [reading].[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version]) VALUES(2,N'Công việc và giao tiếp',N'Work and communication',N'work',N'Nội dung đọc tiếng Anh từ nguồn có quyền tái sử dụng.',1,0);
INSERT [reading].[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version]) VALUES(3,N'Văn hóa và nghệ thuật',N'Culture and arts',N'culture',N'Nội dung đọc tiếng Anh từ nguồn có quyền tái sử dụng.',1,0);
INSERT [reading].[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version]) VALUES(4,N'Thiên nhiên và bảo tồn',N'Nature and conservation',N'nature',N'Nội dung đọc tiếng Anh từ nguồn có quyền tái sử dụng.',1,0);
INSERT [reading].[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version]) VALUES(5,N'Giáo dục và cộng đồng',N'Education and communities',N'education',N'Nội dung đọc tiếng Anh từ nguồn có quyền tái sử dụng.',1,0);
SET IDENTITY_INSERT [reading].[module_topics] OFF;
GO
-- Nap [reading].[reading_lesson_versions]: 14 dong CATALOG; khong lay tai khoan, token, payment hay provider secret.
INSERT [reading].[reading_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[category_id],[metadata_json],[public_content_json],[private_key_json],[word_count],[slot_count],[schema_version],[normalizer_version],[row_revision],[published_at]) VALUES(N'9ead0001-2026-4028-8000-000000000001',N'9ead0000-2026-4028-8000-000000000001',1,N'SUPERSEDED',N'Welcome to Irving Street',N'A1',1,N'{"title":"Welcome to Irving Street","summaryVi":"Đọc lời chào đầu tiên, cách đánh vần tên và địa chỉ mới của Anna.","summaryEn":"Read a first meeting, a name spelling and Anna’s new address.","level":"A1","categoryId":1,"format":"DIALOGUE","suggestedMinutes":8,"provenance":{"sourceName":"VOA Learning English","author":"VOA Learning English","sourceUrl":"https://learningenglish.voanews.com/a/lets-learn-english-lesson-one/3111026.html","rightsUrl":"https://learningenglish.voanews.com/p/6861.html","license":"VOA original educational text: public domain with attribution under its published reuse policy; no third-party media included.","attribution":"Source: VOA Learning English (learningenglish.voanews.com). Original conversation text; Professor Bot teaching asides and multimedia are omitted. Paragraph grouping and comprehension questions by TNEnglish.","rightsConfirmed":true,"levelBasis":"TNEnglish editorial assessment: A1. Short familiar exchanges; names, places and explicit detail. Not an official VOA CEFR rating.","questionAuthor":"TNEnglish editorial preparation, 2026-11-28"}}',N'{"paragraphs":[{"id":"p1","text":"Pete: Hi! Are you Anna?\nAnna: Yes! Hi there! Are you Pete?\nPete: I am Pete.\nAnna: Nice to meet you."},{"id":"p2","text":"Anna: Let''s try that again. I''m Anna. Nice to meet you.\nPete: I''m Pete. \"Anna\" Is that A-N-A?\nAnna: No. A-N-N-A"},{"id":"p3","text":"Pete: Well, Anna with two \"n''s\" ... Welcome to ... 1400 Irving Street!\nAnna: My new apartment! Yes!"}],"groups":[{"id":"g-mcq","type":"SINGLE_CHOICE","instructionVi":"Chọn một đáp án đúng nhất theo bài đọc.","instructionEn":"Choose the best answer according to the text.","prompt":"","options":[{"id":"o-mcq-2","text":"Buying food"},{"id":"o-mcq-3","text":"Calling their teacher"},{"id":"o-mcq-1","text":"Meeting each other"}],"slots":[{"id":"q-mcq","prompt":"What are Anna and Pete doing?","skill":"MAIN_IDEA","maxWords":null,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-tf","type":"TRUE_FALSE_NOT_GIVEN","instructionVi":"Chọn Đúng nếu phù hợp, Sai nếu trái với bài, hoặc Không có thông tin nếu bài không cho biết.","instructionEn":"Choose True if the statement agrees, False if it contradicts the text, or Not Given if the text does not establish it.","prompt":"","options":[],"slots":[{"id":"q-tf-2","prompt":"Anna’s new apartment is on King Street.","skill":"DETAIL","maxWords":null,"paragraphId":null},{"id":"q-tf-3","prompt":"Pete has lived in the building for five years.","skill":"DETAIL","maxWords":null,"paragraphId":null},{"id":"q-tf-1","prompt":"Anna spells her name with two letters n.","skill":"DETAIL","maxWords":null,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-gap","type":"GAP_FILL","instructionVi":"Điền một từ hoặc số theo bài đọc.","instructionEn":"Complete the sentence with one word or a number from the text.","prompt":"Anna’s new apartment is on {{blank:q-gap}} Street.","options":[],"slots":[{"id":"q-gap","prompt":"","skill":"DETAIL","maxWords":1,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-short","type":"SHORT_ANSWER","instructionVi":"Trả lời bằng từ và/hoặc số trong bài, tối đa năm từ. Từ có dấu gạch nối được tính là một từ.","instructionEn":"Answer using words and/or numbers from the text, in no more than five words. A hyphenated word counts as one word.","prompt":"","options":[],"slots":[{"id":"q-short","prompt":"What is the number of Anna’s new building?","skill":"DETAIL","maxWords":5,"paragraphId":null}],"allowReuse":false,"wordBank":[]}]}',N'[{"slotId":"q-mcq","optionId":"o-mcq-1","value":null,"acceptedAnswers":[],"explanationVi":"Ý đúng là “Meeting each other”. Đối chiếu đoạn A và mạch nội dung; các lựa chọn còn lại không diễn đạt đúng thông tin trong bài. Căn cứ: “Pete: Hi! Are you Anna?\nAnna: Yes! Hi there! Are you Pete?\nPete: I am Pete.\nAnna: Nice to meet you.”","explanationEn":"The correct interpretation is “Meeting each other”. Compare paragraph A with the overall context; the other options do not match the text. Evidence: “Pete: Hi! Are you Anna?\nAnna: Yes! Hi there! Are you Pete?\nPete: I am Pete.\nAnna: Nice to meet you.”","evidenceParagraphIds":["p1"],"noEvidenceReason":""},{"slotId":"q-tf-1","optionId":null,"value":"TRUE","acceptedAnswers":[],"explanationVi":"Phát biểu này phù hợp với thông tin trong đoạn B. Căn cứ: “Anna: Let''s try that again. I''m Anna. Nice to meet you.\nPete: I''m Pete. \"Anna\" Is that A-N-A?\nAnna: No. A-N-N-A”","explanationEn":"This statement agrees with paragraph B. Evidence: “Anna: Let''s try that again. I''m Anna. Nice to meet you.\nPete: I''m Pete. \"Anna\" Is that A-N-A?\nAnna: No. A-N-N-A”","evidenceParagraphIds":["p2"],"noEvidenceReason":""},{"slotId":"q-tf-2","optionId":null,"value":"FALSE","acceptedAnswers":[],"explanationVi":"Phát biểu này trái với thông tin trong đoạn C. Căn cứ: “Pete: Well, Anna with two \"n''s\" ... Welcome to ... 1400 Irving Street!\nAnna: My new apartment! Yes!”","explanationEn":"This statement contradicts paragraph C. Evidence: “Pete: Well, Anna with two \"n''s\" ... Welcome to ... 1400 Irving Street!\nAnna: My new apartment! Yes!”","evidenceParagraphIds":["p3"],"noEvidenceReason":""},{"slotId":"q-tf-3","optionId":null,"value":"NOT_GIVEN","acceptedAnswers":[],"explanationVi":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “Pete has lived in the building for five years.”.","explanationEn":"The text does not provide enough information to confirm or contradict this detail.","evidenceParagraphIds":[],"noEvidenceReason":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “Pete has lived in the building for five years.”."},{"slotId":"q-gap","optionId":null,"value":null,"acceptedAnswers":["Irving"],"explanationVi":"Từ/số cần điền là “Irving”, theo thông tin ở đoạn C. Căn cứ: “Pete: Well, Anna with two \"n''s\" ... Welcome to ... 1400 Irving Street!\nAnna: My new apartment! Yes!”","explanationEn":"The missing word or number is “Irving”, as stated in paragraph C. Evidence: “Pete: Well, Anna with two \"n''s\" ... Welcome to ... 1400 Irving Street!\nAnna: My new apartment! Yes!”","evidenceParagraphIds":["p3"],"noEvidenceReason":""},{"slotId":"q-short","optionId":null,"value":null,"acceptedAnswers":["1400"],"explanationVi":"Câu trả lời là “1400”. Đoạn C cung cấp trực tiếp chi tiết này. Căn cứ: “Pete: Well, Anna with two \"n''s\" ... Welcome to ... 1400 Irving Street!\nAnna: My new apartment! Yes!”","explanationEn":"The answer is “1400”. Paragraph C directly supplies this detail. Evidence: “Pete: Well, Anna with two \"n''s\" ... Welcome to ... 1400 Irving Street!\nAnna: My new apartment! Yes!”","evidenceParagraphIds":["p3"],"noEvidenceReason":""}]',60,6,1,N'EXACT_NORMALIZED_V1',0,N'2026-11-28T10:49:30.3715396');
INSERT [reading].[reading_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[category_id],[metadata_json],[public_content_json],[private_key_json],[word_count],[slot_count],[schema_version],[normalizer_version],[row_revision],[published_at]) VALUES(N'9ead0001-2026-4028-8000-000000000002',N'9ead0000-2026-4028-8000-000000000002',1,N'PUBLISHED',N'Hello, I’m Anna!',N'A1',1,N'{"title":"Hello, I’m Anna!","summaryVi":"Tìm thông tin về hàng xóm, số căn hộ và bạn cùng phòng trong hội thoại.","summaryEn":"Find neighbours, apartment numbers and a roommate in a conversation.","level":"A1","categoryId":1,"format":"DIALOGUE","suggestedMinutes":8,"provenance":{"sourceName":"VOA Learning English","author":"VOA Learning English","sourceUrl":"https://learningenglish.voanews.com/a/lets-learn-english-lesson-2-hello/3113733.html","rightsUrl":"https://learningenglish.voanews.com/p/6861.html","license":"VOA original educational text: public domain with attribution under its published reuse policy; no third-party media included.","attribution":"Source: VOA Learning English (learningenglish.voanews.com). Original conversation text; Professor Bot teaching asides and multimedia are omitted. Paragraph grouping and comprehension questions by TNEnglish.","rightsConfirmed":true,"levelBasis":"TNEnglish editorial assessment: A1. Short familiar exchanges; names, places and explicit detail. Not an official VOA CEFR rating.","questionAuthor":"TNEnglish editorial preparation, 2026-11-28"}}',N'{"paragraphs":[{"id":"p1","text":"Jonathan: Hey, Pete! Who’s your friend?\nPete: She is Anna. She is new to D.C.\nJonathan: Where are you from?\nAnna: I am from a small town.\nJonathan: Well, welcome to D.C.\nAnna: Thank you."},{"id":"p2","text":"Jonathan: I am Jonathan. I am in apartment B4.\nAnna: I am in apartment C2. Marsha is my roommate.\nJonathan: I know Marsha. She is nice.\nPete: And I am in Apartment D7. I have to go now.\nAnna: Oh!"},{"id":"p3","text":"Pete: Remember to call Marsha at work. Tell her you’re here.\nAnna: Right, thanks, Pete. Nice to meet you!\nJonathan: You too, Bye.\nAnna: Apartment C2, here I come!"}],"groups":[{"id":"g-mcq","type":"SINGLE_CHOICE","instructionVi":"Chọn một đáp án đúng nhất theo bài đọc.","instructionEn":"Choose the best answer according to the text.","prompt":"","options":[{"id":"o-mcq-3","text":"Looking for a new job"},{"id":"o-mcq-1","text":"Meeting a new neighbour"},{"id":"o-mcq-2","text":"Planning a holiday"}],"slots":[{"id":"q-mcq","prompt":"What is the conversation mainly about?","skill":"MAIN_IDEA","maxWords":null,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-tf","type":"TRUE_FALSE_NOT_GIVEN","instructionVi":"Chọn Đúng nếu phù hợp, Sai nếu trái với bài, hoặc Không có thông tin nếu bài không cho biết.","instructionEn":"Choose True if the statement agrees, False if it contradicts the text, or Not Given if the text does not establish it.","prompt":"","options":[],"slots":[{"id":"q-tf-3","prompt":"Marsha works in a hospital.","skill":"DETAIL","maxWords":null,"paragraphId":null},{"id":"q-tf-1","prompt":"Anna comes from a small town.","skill":"DETAIL","maxWords":null,"paragraphId":null},{"id":"q-tf-2","prompt":"Jonathan lives in apartment C2.","skill":"DETAIL","maxWords":null,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-gap","type":"GAP_FILL","instructionVi":"Điền một từ hoặc số theo bài đọc.","instructionEn":"Complete the sentence with one word or a number from the text.","prompt":"Marsha is Anna’s {{blank:q-gap}}.","options":[],"slots":[{"id":"q-gap","prompt":"","skill":"DETAIL","maxWords":1,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-short","type":"SHORT_ANSWER","instructionVi":"Trả lời bằng từ và/hoặc số trong bài, tối đa năm từ. Từ có dấu gạch nối được tính là một từ.","instructionEn":"Answer using words and/or numbers from the text, in no more than five words. A hyphenated word counts as one word.","prompt":"","options":[],"slots":[{"id":"q-short","prompt":"Which apartment does Pete live in?","skill":"DETAIL","maxWords":5,"paragraphId":null}],"allowReuse":false,"wordBank":[]}]}',N'[{"slotId":"q-mcq","optionId":"o-mcq-1","value":null,"acceptedAnswers":[],"explanationVi":"Ý đúng là “Meeting a new neighbour”. Đối chiếu đoạn A và mạch nội dung; các lựa chọn còn lại không diễn đạt đúng thông tin trong bài. Căn cứ: “Jonathan: Hey, Pete! Who’s your friend?\nPete: She is Anna. She is new to D.C.\nJonathan: Where are you from?\nAnna: I am from a small town.\nJonathan: Well, welcome to D.C.\nAnna: Thank you.”","explanationEn":"The correct interpretation is “Meeting a new neighbour”. Compare paragraph A with the overall context; the other options do not match the text. Evidence: “Jonathan: Hey, Pete! Who’s your friend?\nPete: She is Anna. She is new to D.C.\nJonathan: Where are you from?\nAnna: I am from a small town.\nJonathan: Well, welcome to D.C.\nAnna: Thank you.”","evidenceParagraphIds":["p1"],"noEvidenceReason":""},{"slotId":"q-tf-1","optionId":null,"value":"TRUE","acceptedAnswers":[],"explanationVi":"Anna nói rõ mình đến từ một thị trấn nhỏ; D.C. là nơi cô vừa chuyển tới. Căn cứ: “Jonathan: Hey, Pete! Who’s your friend?\nPete: She is Anna. She is new to D.C.\nJonathan: Where are you from?\nAnna: I am from a small town.\nJonathan: Well, welcome to D.C.\nAnna: Thank you.”","explanationEn":"Anna explicitly says she is from a small town; D.C. is where she has just arrived. Evidence: “Jonathan: Hey, Pete! Who’s your friend?\nPete: She is Anna. She is new to D.C.\nJonathan: Where are you from?\nAnna: I am from a small town.\nJonathan: Well, welcome to D.C.\nAnna: Thank you.”","evidenceParagraphIds":["p1"],"noEvidenceReason":""},{"slotId":"q-tf-2","optionId":null,"value":"FALSE","acceptedAnswers":[],"explanationVi":"Jonathan ở B4; C2 là căn hộ của Anna, không phải Jonathan. Căn cứ: “Jonathan: I am Jonathan. I am in apartment B4.\nAnna: I am in apartment C2. Marsha is my roommate.\nJonathan: I know Marsha. She is nice.\nPete: And I am in Apartment D7. I have to go now.\nAnna: Oh!”","explanationEn":"Jonathan lives in B4; C2 belongs to Anna, not Jonathan. Evidence: “Jonathan: I am Jonathan. I am in apartment B4.\nAnna: I am in apartment C2. Marsha is my roommate.\nJonathan: I know Marsha. She is nice.\nPete: And I am in Apartment D7. I have to go now.\nAnna: Oh!”","evidenceParagraphIds":["p2"],"noEvidenceReason":""},{"slotId":"q-tf-3","optionId":null,"value":"NOT_GIVEN","acceptedAnswers":[],"explanationVi":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “Marsha works in a hospital.”.","explanationEn":"The text does not provide enough information to confirm or contradict this detail.","evidenceParagraphIds":[],"noEvidenceReason":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “Marsha works in a hospital.”."},{"slotId":"q-gap","optionId":null,"value":null,"acceptedAnswers":["roommate"],"explanationVi":"Từ/số cần điền là “roommate”, theo thông tin ở đoạn B. Căn cứ: “Jonathan: I am Jonathan. I am in apartment B4.\nAnna: I am in apartment C2. Marsha is my roommate.\nJonathan: I know Marsha. She is nice.\nPete: And I am in Apartment D7. I have to go now.\nAnna: Oh!”","explanationEn":"The missing word or number is “roommate”, as stated in paragraph B. Evidence: “Jonathan: I am Jonathan. I am in apartment B4.\nAnna: I am in apartment C2. Marsha is my roommate.\nJonathan: I know Marsha. She is nice.\nPete: And I am in Apartment D7. I have to go now.\nAnna: Oh!”","evidenceParagraphIds":["p2"],"noEvidenceReason":""},{"slotId":"q-short","optionId":null,"value":null,"acceptedAnswers":["D7","Apartment D7"],"explanationVi":"Câu trả lời là “D7”. Đoạn B cung cấp trực tiếp chi tiết này. Căn cứ: “Jonathan: I am Jonathan. I am in apartment B4.\nAnna: I am in apartment C2. Marsha is my roommate.\nJonathan: I know Marsha. She is nice.\nPete: And I am in Apartment D7. I have to go now.\nAnna: Oh!”","explanationEn":"The answer is “D7”. Paragraph B directly supplies this detail. Evidence: “Jonathan: I am Jonathan. I am in apartment B4.\nAnna: I am in apartment C2. Marsha is my roommate.\nJonathan: I know Marsha. She is nice.\nPete: And I am in Apartment D7. I have to go now.\nAnna: Oh!”","evidenceParagraphIds":["p2"],"noEvidenceReason":""}]',104,6,1,N'EXACT_NORMALIZED_V1',0,N'2026-11-28T10:49:41.2551282');
INSERT [reading].[reading_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[category_id],[metadata_json],[public_content_json],[private_key_json],[word_count],[slot_count],[schema_version],[normalizer_version],[row_revision],[published_at]) VALUES(N'9ead0001-2026-4028-8000-000000000003',N'9ead0000-2026-4028-8000-000000000003',1,N'PUBLISHED',N'A Phone Call for Dinner',N'A1',1,N'{"title":"A Phone Call for Dinner","summaryVi":"Theo dõi một cuộc gọi nhầm và tìm địa chỉ siêu thị từ hội thoại gốc.","summaryEn":"Follow a wrong number and find a supermarket address in the original dialogue.","level":"A1","categoryId":1,"format":"DIALOGUE","suggestedMinutes":8,"provenance":{"sourceName":"VOA Learning English","author":"VOA Learning English","sourceUrl":"https://learningenglish.voanews.com/a/lets-learn-english-lesson-3-i-am-here/3126527.html","rightsUrl":"https://learningenglish.voanews.com/p/6861.html","license":"VOA original educational text: public domain with attribution under its published reuse policy; no third-party media included.","attribution":"Source: VOA Learning English (learningenglish.voanews.com). Original conversation text; Professor Bot teaching asides and multimedia are omitted. Paragraph grouping and comprehension questions by TNEnglish.","rightsConfirmed":true,"levelBasis":"TNEnglish editorial assessment: A1. Short familiar exchanges; names, places and explicit detail. Not an official VOA CEFR rating.","questionAuthor":"TNEnglish editorial preparation, 2026-11-28"}}',N'{"paragraphs":[{"id":"p1","text":"Anna: I am in my new apartment! Great!\nI live with Marsha. We’re roommates.\nI want to cook dinner. Oh! Hmmm. Is there a supermarket near here?\nMarsha knows. Marsha''s work number is 555-8986."},{"id":"p2","text":"Man: Hello.\nAnna: Hello. Is this Marsha? It is Anna.\nMan: I am sorry. You have the wrong number.\nAnna: Oh. Is this 555-8986?\nMan: No. This is 555-8689.\nAnna: Oh. Excuse me!\nMan: Okay. ''Bye."},{"id":"p3","text":"Anna: One more time. 555-8986. Please be Marsha.\nMarsha: Hello. This is Marsha.\nAnna: Yes, Marsha. I want to cook dinner.\nMarsha: Excuse me? Anna? Is that you?\nAnna: Oh, yes. I am here!\nMarsha: Good. You are there.\nAnna: I want to find a supermarket.\nMarsha: Oh, okay. The supermarket is at 1500 Irving Street. It is near the apartment.\nAnna: Great! Goodbye!\nMarsha: Goodbye, Anna."},{"id":"p4","text":"(Later)\nAnna: There is a big supermarket on our street. And Marsha says I am a good cook! Until next time! Bye!"}],"groups":[{"id":"g-mcq","type":"SINGLE_CHOICE","instructionVi":"Chọn một đáp án đúng nhất theo bài đọc.","instructionEn":"Choose the best answer according to the text.","prompt":"","options":[{"id":"o-mcq-1","text":"To find a supermarket"},{"id":"o-mcq-2","text":"To rent an apartment"},{"id":"o-mcq-3","text":"To invite Pete to work"}],"slots":[{"id":"q-mcq","prompt":"Why does Anna want to speak to Marsha?","skill":"DETAIL","maxWords":null,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-tf","type":"TRUE_FALSE_NOT_GIVEN","instructionVi":"Chọn Đúng nếu phù hợp, Sai nếu trái với bài, hoặc Không có thông tin nếu bài không cho biết.","instructionEn":"Choose True if the statement agrees, False if it contradicts the text, or Not Given if the text does not establish it.","prompt":"","options":[],"slots":[{"id":"q-tf-1","prompt":"Anna and Marsha are roommates.","skill":"DETAIL","maxWords":null,"paragraphId":null},{"id":"q-tf-2","prompt":"The man’s number is 555-8986.","skill":"DETAIL","maxWords":null,"paragraphId":null},{"id":"q-tf-3","prompt":"The supermarket closes at nine.","skill":"DETAIL","maxWords":null,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-gap","type":"GAP_FILL","instructionVi":"Điền một từ hoặc số theo bài đọc.","instructionEn":"Complete the sentence with one word or a number from the text.","prompt":"The supermarket is at 1500 {{blank:q-gap}} Street.","options":[],"slots":[{"id":"q-gap","prompt":"","skill":"DETAIL","maxWords":1,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-short","type":"SHORT_ANSWER","instructionVi":"Trả lời bằng từ và/hoặc số trong bài, tối đa năm từ. Từ có dấu gạch nối được tính là một từ.","instructionEn":"Answer using words and/or numbers from the text, in no more than five words. A hyphenated word counts as one word.","prompt":"","options":[],"slots":[{"id":"q-short","prompt":"What does Anna want to cook?","skill":"DETAIL","maxWords":5,"paragraphId":null}],"allowReuse":false,"wordBank":[]}]}',N'[{"slotId":"q-mcq","optionId":"o-mcq-1","value":null,"acceptedAnswers":[],"explanationVi":"Anna muốn nấu bữa tối nhưng không biết siêu thị ở đâu, nên cô gọi Marsha để hỏi. Căn cứ: “Anna: I am in my new apartment! Great!\nI live with Marsha. We’re roommates.\nI want to cook dinner. Oh! Hmmm. Is there a supermarket near here?\nMarsha knows. Marsha''s work number is 555-8986.”","explanationEn":"Anna wants to cook dinner but does not know where the supermarket is, so she calls Marsha. Evidence: “Anna: I am in my new apartment! Great!\nI live with Marsha. We’re roommates.\nI want to cook dinner. Oh! Hmmm. Is there a supermarket near here?\nMarsha knows. Marsha''s work number is 555-8986.”","evidenceParagraphIds":["p1"],"noEvidenceReason":""},{"slotId":"q-tf-1","optionId":null,"value":"TRUE","acceptedAnswers":[],"explanationVi":"Phát biểu này phù hợp với thông tin trong đoạn A. Căn cứ: “Anna: I am in my new apartment! Great!\nI live with Marsha. We’re roommates.\nI want to cook dinner. Oh! Hmmm. Is there a supermarket near here?\nMarsha knows. Marsha''s work number is 555-8986.”","explanationEn":"This statement agrees with paragraph A. Evidence: “Anna: I am in my new apartment! Great!\nI live with Marsha. We’re roommates.\nI want to cook dinner. Oh! Hmmm. Is there a supermarket near here?\nMarsha knows. Marsha''s work number is 555-8986.”","evidenceParagraphIds":["p1"],"noEvidenceReason":""},{"slotId":"q-tf-2","optionId":null,"value":"FALSE","acceptedAnswers":[],"explanationVi":"Người đàn ông nói số của ông là 555-8689; 555-8986 là số làm việc của Marsha. Căn cứ: “Man: Hello.\nAnna: Hello. Is this Marsha? It is Anna.\nMan: I am sorry. You have the wrong number.\nAnna: Oh. Is this 555-8986?\nMan: No. This is 555-8689.\nAnna: Oh. Excuse me!\nMan: Okay. ''Bye.”","explanationEn":"The man gives 555-8689 as his number; 555-8986 is Marsha’s work number. Evidence: “Man: Hello.\nAnna: Hello. Is this Marsha? It is Anna.\nMan: I am sorry. You have the wrong number.\nAnna: Oh. Is this 555-8986?\nMan: No. This is 555-8689.\nAnna: Oh. Excuse me!\nMan: Okay. ''Bye.”","evidenceParagraphIds":["p2"],"noEvidenceReason":""},{"slotId":"q-tf-3","optionId":null,"value":"NOT_GIVEN","acceptedAnswers":[],"explanationVi":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “The supermarket closes at nine.”.","explanationEn":"The text does not provide enough information to confirm or contradict this detail.","evidenceParagraphIds":[],"noEvidenceReason":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “The supermarket closes at nine.”."},{"slotId":"q-gap","optionId":null,"value":null,"acceptedAnswers":["Irving"],"explanationVi":"Từ/số cần điền là “Irving”, theo thông tin ở đoạn C. Căn cứ: “Anna: One more time. 555-8986. Please be Marsha.\nMarsha: Hello. This is Marsha.\nAnna: Yes, Marsha. I want to cook dinner.\nMarsha: Excuse me? Anna? Is that you?\nAnna: Oh, yes. I am here!\nMarsha: Good. You are there.\nAnna: I want to find a supermarket.\nMarsha: Oh, okay. The supermarket is at 1500 Irving Street. It is near the apartment.\nAnna: Great! Goodbye!\nMarsha: Goodbye, Anna.”","explanationEn":"The missing word or number is “Irving”, as stated in paragraph C. Evidence: “Anna: One more time. 555-8986. Please be Marsha.\nMarsha: Hello. This is Marsha.\nAnna: Yes, Marsha. I want to cook dinner.\nMarsha: Excuse me? Anna? Is that you?\nAnna: Oh, yes. I am here!\nMarsha: Good. You are there.\nAnna: I want to find a supermarket.\nMarsha: Oh, okay. The supermarket is at 1500 Irving Street. It is near the apartment.\nAnna: Great! Goodbye!\nMarsha: Goodbye, Anna.”","evidenceParagraphIds":["p3"],"noEvidenceReason":""},{"slotId":"q-short","optionId":null,"value":null,"acceptedAnswers":["dinner"],"explanationVi":"Câu trả lời là “dinner”. Đoạn A cung cấp trực tiếp chi tiết này. Căn cứ: “Anna: I am in my new apartment! Great!\nI live with Marsha. We’re roommates.\nI want to cook dinner. Oh! Hmmm. Is there a supermarket near here?\nMarsha knows. Marsha''s work number is 555-8986.”","explanationEn":"The answer is “dinner”. Paragraph A directly supplies this detail. Evidence: “Anna: I am in my new apartment! Great!\nI live with Marsha. We’re roommates.\nI want to cook dinner. Oh! Hmmm. Is there a supermarket near here?\nMarsha knows. Marsha''s work number is 555-8986.”","evidenceParagraphIds":["p1"],"noEvidenceReason":""}]',159,6,1,N'EXACT_NORMALIZED_V1',0,N'2026-11-28T10:49:52.2188246');
INSERT [reading].[reading_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[category_id],[metadata_json],[public_content_json],[private_key_json],[word_count],[slot_count],[schema_version],[normalizer_version],[row_revision],[published_at]) VALUES(N'9ead0001-2026-4028-8000-000000000004',N'9ead0000-2026-4028-8000-000000000004',1,N'PUBLISHED',N'Rooms in a Friend’s House',N'A2',1,N'{"title":"Rooms in a Friend’s House","summaryVi":"Đọc về các phòng và hoạt động tương ứng trong chuyến thăm một ngôi nhà.","summaryEn":"Read about rooms and what people do in them during a house visit.","level":"A2","categoryId":1,"format":"DIALOGUE","suggestedMinutes":12,"provenance":{"sourceName":"VOA Learning English","author":"VOA Learning English","sourceUrl":"https://learningenglish.voanews.com/a/lets-learn-english-lesson-5-where-are-you/3168971.html","rightsUrl":"https://learningenglish.voanews.com/p/6861.html","license":"VOA original educational text: public domain with attribution under its published reuse policy; no third-party media included.","attribution":"Source: VOA Learning English (learningenglish.voanews.com). Original conversation text; Professor Bot teaching asides and multimedia are omitted. Paragraph grouping and comprehension questions by TNEnglish.","rightsConfirmed":true,"levelBasis":"TNEnglish editorial assessment: A2. Everyday/workplace sequences with directions and simple inference. Not an official VOA CEFR rating.","questionAuthor":"TNEnglish editorial preparation, 2026-11-28"}}',N'{"paragraphs":[{"id":"p1","text":"Anna: Hello, everyone! Today my friend Marsha is at her friend''s house. She says it is beautiful. I want to see this house! Here we are!  "},{"id":"p2","text":"Anna: Marsha, I am in the kitchen! It is a beautiful kitchen!  \nMarsha: It is beautiful. We cook in the kitchen.  \nAnna: I eat in the kitchen.  "},{"id":"p3","text":"Marsha: We relax in the living room.  \nAnna: I relax in the living room. Marsha, let’s go upstairs!  "},{"id":"p4","text":"Marsha: Anna? Where are you?  \nAnna: Marsha, I am in the bathroom! I wash in the bathroom.  \nMarsha: I am in the bedroom. We sleep in the bedroom.  \nAnna: I sleep in the bedroom!"}],"groups":[{"id":"g-mcq","type":"SINGLE_CHOICE","instructionVi":"Chọn một đáp án đúng nhất theo bài đọc.","instructionEn":"Choose the best answer according to the text.","prompt":"","options":[{"id":"o-mcq-2","text":"To sell kitchen equipment"},{"id":"o-mcq-3","text":"To arrange a business meeting"},{"id":"o-mcq-1","text":"To show rooms and their uses"}],"slots":[{"id":"q-mcq","prompt":"What is the main purpose of the conversation?","skill":"AUTHOR_PURPOSE","maxWords":null,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-tf","type":"TRUE_FALSE_NOT_GIVEN","instructionVi":"Chọn Đúng nếu phù hợp, Sai nếu trái với bài, hoặc Không có thông tin nếu bài không cho biết.","instructionEn":"Choose True if the statement agrees, False if it contradicts the text, or Not Given if the text does not establish it.","prompt":"","options":[],"slots":[{"id":"q-tf-2","prompt":"Marsha says they sleep in the living room.","skill":"DETAIL","maxWords":null,"paragraphId":null},{"id":"q-tf-3","prompt":"The house has three bedrooms.","skill":"DETAIL","maxWords":null,"paragraphId":null},{"id":"q-tf-1","prompt":"Marsha is visiting a friend’s house.","skill":"DETAIL","maxWords":null,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-gap","type":"GAP_FILL","instructionVi":"Điền một từ hoặc số theo bài đọc.","instructionEn":"Complete the sentence with one word or a number from the text.","prompt":"Marsha says they cook in the {{blank:q-gap}}.","options":[],"slots":[{"id":"q-gap","prompt":"","skill":"DETAIL","maxWords":1,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-short","type":"SHORT_ANSWER","instructionVi":"Trả lời bằng từ và/hoặc số trong bài, tối đa năm từ. Từ có dấu gạch nối được tính là một từ.","instructionEn":"Answer using words and/or numbers from the text, in no more than five words. A hyphenated word counts as one word.","prompt":"","options":[],"slots":[{"id":"q-short","prompt":"Which room does Anna wash in?","skill":"DETAIL","maxWords":5,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-headings","type":"MATCHING_HEADINGS","instructionVi":"Chọn tiêu đề phù hợp nhất cho từng đoạn. Có tiêu đề không dùng; mỗi tiêu đề chỉ dùng một lần.","instructionEn":"Choose the best heading for each paragraph. There are extra headings. Use each heading only once.","prompt":"","options":[{"id":"o-head-5","text":"Working at the office"},{"id":"o-head-4","text":"Upstairs rooms"},{"id":"o-head-3","text":"A place to relax"},{"id":"o-head-2","text":"Cooking and eating"},{"id":"o-head-1","text":"Arriving at the house"}],"slots":[{"id":"q-heading-1","prompt":"","skill":"MAIN_IDEA","maxWords":null,"paragraphId":"p1"},{"id":"q-heading-3","prompt":"","skill":"MAIN_IDEA","maxWords":null,"paragraphId":"p3"}],"allowReuse":false,"wordBank":[]}]}',N'[{"slotId":"q-mcq","optionId":"o-mcq-1","value":null,"acceptedAnswers":[],"explanationVi":"Ý đúng là “To show rooms and their uses”. Đối chiếu đoạn A và mạch nội dung; các lựa chọn còn lại không diễn đạt đúng thông tin trong bài. Căn cứ: “Anna: Hello, everyone! Today my friend Marsha is at her friend''s house. She says it is beautiful. I want to see this house! Here we are!  ”","explanationEn":"The correct interpretation is “To show rooms and their uses”. Compare paragraph A with the overall context; the other options do not match the text. Evidence: “Anna: Hello, everyone! Today my friend Marsha is at her friend''s house. She says it is beautiful. I want to see this house! Here we are!  ”","evidenceParagraphIds":["p1"],"noEvidenceReason":""},{"slotId":"q-tf-1","optionId":null,"value":"TRUE","acceptedAnswers":[],"explanationVi":"Phát biểu này phù hợp với thông tin trong đoạn A. Căn cứ: “Anna: Hello, everyone! Today my friend Marsha is at her friend''s house. She says it is beautiful. I want to see this house! Here we are!  ”","explanationEn":"This statement agrees with paragraph A. Evidence: “Anna: Hello, everyone! Today my friend Marsha is at her friend''s house. She says it is beautiful. I want to see this house! Here we are!  ”","evidenceParagraphIds":["p1"],"noEvidenceReason":""},{"slotId":"q-tf-2","optionId":null,"value":"FALSE","acceptedAnswers":[],"explanationVi":"Marsha nói họ ngủ trong phòng ngủ. Phòng khách dùng để nghỉ ngơi. Căn cứ: “Marsha: Anna? Where are you?  \nAnna: Marsha, I am in the bathroom! I wash in the bathroom.  \nMarsha: I am in the bedroom. We sleep in the bedroom.  \nAnna: I sleep in the bedroom!”","explanationEn":"Marsha says they sleep in the bedroom; they relax in the living room. Evidence: “Marsha: Anna? Where are you?  \nAnna: Marsha, I am in the bathroom! I wash in the bathroom.  \nMarsha: I am in the bedroom. We sleep in the bedroom.  \nAnna: I sleep in the bedroom!”","evidenceParagraphIds":["p4"],"noEvidenceReason":""},{"slotId":"q-tf-3","optionId":null,"value":"NOT_GIVEN","acceptedAnswers":[],"explanationVi":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “The house has three bedrooms.”.","explanationEn":"The text does not provide enough information to confirm or contradict this detail.","evidenceParagraphIds":[],"noEvidenceReason":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “The house has three bedrooms.”."},{"slotId":"q-gap","optionId":null,"value":null,"acceptedAnswers":["kitchen"],"explanationVi":"Từ/số cần điền là “kitchen”, theo thông tin ở đoạn B. Căn cứ: “Anna: Marsha, I am in the kitchen! It is a beautiful kitchen!  \nMarsha: It is beautiful. We cook in the kitchen.  \nAnna: I eat in the kitchen.  ”","explanationEn":"The missing word or number is “kitchen”, as stated in paragraph B. Evidence: “Anna: Marsha, I am in the kitchen! It is a beautiful kitchen!  \nMarsha: It is beautiful. We cook in the kitchen.  \nAnna: I eat in the kitchen.  ”","evidenceParagraphIds":["p2"],"noEvidenceReason":""},{"slotId":"q-short","optionId":null,"value":null,"acceptedAnswers":["the bathroom","bathroom"],"explanationVi":"Câu trả lời là “the bathroom”. Đoạn D cung cấp trực tiếp chi tiết này. Căn cứ: “Marsha: Anna? Where are you?  \nAnna: Marsha, I am in the bathroom! I wash in the bathroom.  \nMarsha: I am in the bedroom. We sleep in the bedroom.  \nAnna: I sleep in the bedroom!”","explanationEn":"The answer is “the bathroom”. Paragraph D directly supplies this detail. Evidence: “Marsha: Anna? Where are you?  \nAnna: Marsha, I am in the bathroom! I wash in the bathroom.  \nMarsha: I am in the bedroom. We sleep in the bedroom.  \nAnna: I sleep in the bedroom!”","evidenceParagraphIds":["p4"],"noEvidenceReason":""},{"slotId":"q-heading-1","optionId":"o-head-1","value":null,"acceptedAnswers":[],"explanationVi":"“Arriving at the house” tóm tắt mục đích chính của đoạn A, thay vì chỉ nêu một chi tiết nhỏ. Căn cứ: “Anna: Hello, everyone! Today my friend Marsha is at her friend''s house. She says it is beautiful. I want to see this house! Here we are!  ”","explanationEn":"“Arriving at the house” summarises the main purpose of paragraph A, rather than a minor detail. Evidence: “Anna: Hello, everyone! Today my friend Marsha is at her friend''s house. She says it is beautiful. I want to see this house! Here we are!  ”","evidenceParagraphIds":["p1"],"noEvidenceReason":""},{"slotId":"q-heading-3","optionId":"o-head-3","value":null,"acceptedAnswers":[],"explanationVi":"“A place to relax” tóm tắt mục đích chính của đoạn C, thay vì chỉ nêu một chi tiết nhỏ. Căn cứ: “Marsha: We relax in the living room.  \nAnna: I relax in the living room. Marsha, let’s go upstairs!  ”","explanationEn":"“A place to relax” summarises the main purpose of paragraph C, rather than a minor detail. Evidence: “Marsha: We relax in the living room.  \nAnna: I relax in the living room. Marsha, let’s go upstairs!  ”","evidenceParagraphIds":["p3"],"noEvidenceReason":""}]',105,8,1,N'EXACT_NORMALIZED_V1',0,N'2026-11-28T10:50:31.4025957');
INSERT [reading].[reading_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[category_id],[metadata_json],[public_content_json],[private_key_json],[word_count],[slot_count],[schema_version],[normalizer_version],[row_revision],[published_at]) VALUES(N'9ead0001-2026-4028-8000-000000000005',N'9ead0000-2026-4028-8000-000000000005',1,N'PUBLISHED',N'Finding the Gym',N'A2',1,N'{"title":"Finding the Gym","summaryVi":"Theo dõi chỉ đường và phân biệt các vị trí Anna đi qua khi tìm phòng tập.","summaryEn":"Follow directions and distinguish the places Anna visits while looking for the gym.","level":"A2","categoryId":1,"format":"DIALOGUE","suggestedMinutes":12,"provenance":{"sourceName":"VOA Learning English","author":"VOA Learning English","sourceUrl":"https://learningenglish.voanews.com/a/lets-learn-english-lesson-6-where-is-the-gym/3225958.html","rightsUrl":"https://learningenglish.voanews.com/p/6861.html","license":"VOA original educational text: public domain with attribution under its published reuse policy; no third-party media included.","attribution":"Source: VOA Learning English (learningenglish.voanews.com). Original conversation text; Professor Bot teaching asides and multimedia are omitted. Paragraph grouping and comprehension questions by TNEnglish.","rightsConfirmed":true,"levelBasis":"TNEnglish editorial assessment: A2. Everyday/workplace sequences with directions and simple inference. Not an official VOA CEFR rating.","questionAuthor":"TNEnglish editorial preparation, 2026-11-28"}}',N'{"paragraphs":[{"id":"p1","text":"Anna: Hi there! I’m Anna and I live in Washington, D.C. Every day I learn more about this great city. People in Washington like to work out! Oh, hi, Pete. How’s it going?\nPete: Hi, Anna. It’s going great. How’s it going with you?\nAnna: Things are awesome! Pete, I want to work out. Where is the gym?\nPete: The gym is across from the lounge. It’s next to the mailroom. Go that way.\nAnna: Thanks, Pete!\n(Anna walks away)\nPete: No, Anna! Not that way! Go that way!"},{"id":"p2","text":"(In the mailroom)\nAnna: Oh, Pete. This is not the gym.\nPete: That’s right, Anna. This is the mailroom.\nAnna: The gym is across from … what?\nPete: The gym is across from the lounge.\nAnna: Across from the lounge. Right. Thanks!"},{"id":"p3","text":"(In the lounge)\nAnna: Pete! This is not the gym!\nPete: The gym is across from the lounge. It is behind the lobby.\nAnna: Right. Right. See you.\nPete: See you, Anna!\nAnna: See you.\nPete: See you, Anna."},{"id":"p4","text":"(In the garage)\nAnna: This is not the gym. This is a parking garage.\nAnna: Hello? Pete?"},{"id":"p5","text":"(On the rooftop)\nAnna: This is not a gym. This is a rooftop."},{"id":"p6","text":"(In the gym)\nAnna: Pete! Pete?\nPete: I want to work out too! Join me!\nAnna: I’m good."}],"groups":[{"id":"g-mcq","type":"SINGLE_CHOICE","instructionVi":"Chọn một đáp án đúng nhất theo bài đọc.","instructionEn":"Choose the best answer according to the text.","prompt":"","options":[{"id":"o-mcq-3","text":"She wants to park her car"},{"id":"o-mcq-1","text":"She wants to work out"},{"id":"o-mcq-2","text":"She wants to collect a parcel"}],"slots":[{"id":"q-mcq","prompt":"Why does Anna ask Pete for directions?","skill":"DETAIL","maxWords":null,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-tf","type":"TRUE_FALSE_NOT_GIVEN","instructionVi":"Chọn Đúng nếu phù hợp, Sai nếu trái với bài, hoặc Không có thông tin nếu bài không cho biết.","instructionEn":"Choose True if the statement agrees, False if it contradicts the text, or Not Given if the text does not establish it.","prompt":"","options":[],"slots":[{"id":"q-tf-3","prompt":"Anna pays a monthly gym fee.","skill":"DETAIL","maxWords":null,"paragraphId":null},{"id":"q-tf-1","prompt":"The gym is next to the mailroom.","skill":"DETAIL","maxWords":null,"paragraphId":null},{"id":"q-tf-2","prompt":"The parking garage is the gym.","skill":"DETAIL","maxWords":null,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-gap","type":"GAP_FILL","instructionVi":"Điền một từ hoặc số theo bài đọc.","instructionEn":"Complete the sentence with one word or a number from the text.","prompt":"The gym is across from the {{blank:q-gap}}.","options":[],"slots":[{"id":"q-gap","prompt":"","skill":"DETAIL","maxWords":1,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-short","type":"SHORT_ANSWER","instructionVi":"Trả lời bằng từ và/hoặc số trong bài, tối đa năm từ. Từ có dấu gạch nối được tính là một từ.","instructionEn":"Answer using words and/or numbers from the text, in no more than five words. A hyphenated word counts as one word.","prompt":"","options":[],"slots":[{"id":"q-short","prompt":"What is the gym behind?","skill":"DETAIL","maxWords":5,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-headings","type":"MATCHING_HEADINGS","instructionVi":"Chọn tiêu đề phù hợp nhất cho từng đoạn. Có tiêu đề không dùng; mỗi tiêu đề chỉ dùng một lần.","instructionEn":"Choose the best heading for each paragraph. There are extra headings. Use each heading only once.","prompt":"","options":[{"id":"o-head-7","text":"A trip to the supermarket"},{"id":"o-head-6","text":"An invitation to exercise"},{"id":"o-head-5","text":"At the top of the building"},{"id":"o-head-4","text":"A parking area"},{"id":"o-head-3","text":"Directions from the lounge"},{"id":"o-head-2","text":"A wrong turn into the mailroom"},{"id":"o-head-1","text":"Asking for directions"}],"slots":[{"id":"q-heading-1","prompt":"","skill":"MAIN_IDEA","maxWords":null,"paragraphId":"p1"},{"id":"q-heading-3","prompt":"","skill":"MAIN_IDEA","maxWords":null,"paragraphId":"p3"}],"allowReuse":false,"wordBank":[]}]}',N'[{"slotId":"q-mcq","optionId":"o-mcq-1","value":null,"acceptedAnswers":[],"explanationVi":"Ý đúng là “She wants to work out”. Đối chiếu đoạn A và mạch nội dung; các lựa chọn còn lại không diễn đạt đúng thông tin trong bài. Căn cứ: “Anna: Hi there! I’m Anna and I live in Washington, D.C. Every day I learn more about this great city. People in Washington like to work out! Oh, hi, Pete. How’s it going?\nPete: Hi, Anna. It’s going great. How’s it going with you?\nAnna: Things are awesome! Pete, I want to work out. Where is the gym?\nPete: The gym is across from the lounge. It’s next to the mailroom. Go that way.\nAnna: Thanks, Pete!\n(Anna walks away)\nPete: No, Anna! Not that way! Go that way!”","explanationEn":"The correct interpretation is “She wants to work out”. Compare paragraph A with the overall context; the other options do not match the text. Evidence: “Anna: Hi there! I’m Anna and I live in Washington, D.C. Every day I learn more about this great city. People in Washington like to work out! Oh, hi, Pete. How’s it going?\nPete: Hi, Anna. It’s going great. How’s it going with you?\nAnna: Things are awesome! Pete, I want to work out. Where is the gym?\nPete: The gym is across from the lounge. It’s next to the mailroom. Go that way.\nAnna: Thanks, Pete!\n(Anna walks away)\nPete: No, Anna! Not that way! Go that way!”","evidenceParagraphIds":["p1"],"noEvidenceReason":""},{"slotId":"q-tf-1","optionId":null,"value":"TRUE","acceptedAnswers":[],"explanationVi":"Pete xác nhận phòng tập nằm cạnh phòng thư và đối diện phòng sinh hoạt chung. Căn cứ: “Anna: Hi there! I’m Anna and I live in Washington, D.C. Every day I learn more about this great city. People in Washington like to work out! Oh, hi, Pete. How’s it going?\nPete: Hi, Anna. It’s going great. How’s it going with you?\nAnna: Things are awesome! Pete, I want to work out. Where is the gym?\nPete: The gym is across from the lounge. It’s next to the mailroom. Go that way.\nAnna: Thanks, Pete!\n(Anna walks away)\nPete: No, Anna! Not that way! Go that way!”","explanationEn":"Pete confirms the gym is next to the mailroom and across from the lounge. Evidence: “Anna: Hi there! I’m Anna and I live in Washington, D.C. Every day I learn more about this great city. People in Washington like to work out! Oh, hi, Pete. How’s it going?\nPete: Hi, Anna. It’s going great. How’s it going with you?\nAnna: Things are awesome! Pete, I want to work out. Where is the gym?\nPete: The gym is across from the lounge. It’s next to the mailroom. Go that way.\nAnna: Thanks, Pete!\n(Anna walks away)\nPete: No, Anna! Not that way! Go that way!”","evidenceParagraphIds":["p1"],"noEvidenceReason":""},{"slotId":"q-tf-2","optionId":null,"value":"FALSE","acceptedAnswers":[],"explanationVi":"Anna nhận ra đây là bãi đỗ xe, không phải phòng tập. Căn cứ: “(In the garage)\nAnna: This is not the gym. This is a parking garage.\nAnna: Hello? Pete?”","explanationEn":"Anna identifies the place as a parking garage, not the gym. Evidence: “(In the garage)\nAnna: This is not the gym. This is a parking garage.\nAnna: Hello? Pete?”","evidenceParagraphIds":["p4"],"noEvidenceReason":""},{"slotId":"q-tf-3","optionId":null,"value":"NOT_GIVEN","acceptedAnswers":[],"explanationVi":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “Anna pays a monthly gym fee.”.","explanationEn":"The text does not provide enough information to confirm or contradict this detail.","evidenceParagraphIds":[],"noEvidenceReason":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “Anna pays a monthly gym fee.”."},{"slotId":"q-gap","optionId":null,"value":null,"acceptedAnswers":["lounge"],"explanationVi":"Từ/số cần điền là “lounge”, theo thông tin ở đoạn B. Căn cứ: “(In the mailroom)\nAnna: Oh, Pete. This is not the gym.\nPete: That’s right, Anna. This is the mailroom.\nAnna: The gym is across from … what?\nPete: The gym is across from the lounge.\nAnna: Across from the lounge. Right. Thanks!”","explanationEn":"The missing word or number is “lounge”, as stated in paragraph B. Evidence: “(In the mailroom)\nAnna: Oh, Pete. This is not the gym.\nPete: That’s right, Anna. This is the mailroom.\nAnna: The gym is across from … what?\nPete: The gym is across from the lounge.\nAnna: Across from the lounge. Right. Thanks!”","evidenceParagraphIds":["p2"],"noEvidenceReason":""},{"slotId":"q-short","optionId":null,"value":null,"acceptedAnswers":["the lobby","lobby"],"explanationVi":"Câu trả lời là “the lobby”. Đoạn C cung cấp trực tiếp chi tiết này. Căn cứ: “(In the lounge)\nAnna: Pete! This is not the gym!\nPete: The gym is across from the lounge. It is behind the lobby.\nAnna: Right. Right. See you.\nPete: See you, Anna!\nAnna: See you.\nPete: See you, Anna.”","explanationEn":"The answer is “the lobby”. Paragraph C directly supplies this detail. Evidence: “(In the lounge)\nAnna: Pete! This is not the gym!\nPete: The gym is across from the lounge. It is behind the lobby.\nAnna: Right. Right. See you.\nPete: See you, Anna!\nAnna: See you.\nPete: See you, Anna.”","evidenceParagraphIds":["p3"],"noEvidenceReason":""},{"slotId":"q-heading-1","optionId":"o-head-1","value":null,"acceptedAnswers":[],"explanationVi":"“Asking for directions” tóm tắt mục đích chính của đoạn A, thay vì chỉ nêu một chi tiết nhỏ. Căn cứ: “Anna: Hi there! I’m Anna and I live in Washington, D.C. Every day I learn more about this great city. People in Washington like to work out! Oh, hi, Pete. How’s it going?\nPete: Hi, Anna. It’s going great. How’s it going with you?\nAnna: Things are awesome! Pete, I want to work out. Where is the gym?\nPete: The gym is across from the lounge. It’s next to the mailroom. Go that way.\nAnna: Thanks, Pete!\n(Anna walks away)\nPete: No, Anna! Not that way! Go that way!”","explanationEn":"“Asking for directions” summarises the main purpose of paragraph A, rather than a minor detail. Evidence: “Anna: Hi there! I’m Anna and I live in Washington, D.C. Every day I learn more about this great city. People in Washington like to work out! Oh, hi, Pete. How’s it going?\nPete: Hi, Anna. It’s going great. How’s it going with you?\nAnna: Things are awesome! Pete, I want to work out. Where is the gym?\nPete: The gym is across from the lounge. It’s next to the mailroom. Go that way.\nAnna: Thanks, Pete!\n(Anna walks away)\nPete: No, Anna! Not that way! Go that way!”","evidenceParagraphIds":["p1"],"noEvidenceReason":""},{"slotId":"q-heading-3","optionId":"o-head-3","value":null,"acceptedAnswers":[],"explanationVi":"“Directions from the lounge” tóm tắt mục đích chính của đoạn C, thay vì chỉ nêu một chi tiết nhỏ. Căn cứ: “(In the lounge)\nAnna: Pete! This is not the gym!\nPete: The gym is across from the lounge. It is behind the lobby.\nAnna: Right. Right. See you.\nPete: See you, Anna!\nAnna: See you.\nPete: See you, Anna.”","explanationEn":"“Directions from the lounge” summarises the main purpose of paragraph C, rather than a minor detail. Evidence: “(In the lounge)\nAnna: Pete! This is not the gym!\nPete: The gym is across from the lounge. It is behind the lobby.\nAnna: Right. Right. See you.\nPete: See you, Anna!\nAnna: See you.\nPete: See you, Anna.”","evidenceParagraphIds":["p3"],"noEvidenceReason":""}]',218,8,1,N'EXACT_NORMALIZED_V1',0,N'2026-11-28T10:50:45.4831715');
INSERT [reading].[reading_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[category_id],[metadata_json],[public_content_json],[private_key_json],[word_count],[slot_count],[schema_version],[normalizer_version],[row_revision],[published_at]) VALUES(N'9ead0001-2026-4028-8000-000000000006',N'9ead0000-2026-4028-8000-000000000006',1,N'PUBLISHED',N'A Busy First Day',N'A2',2,N'{"title":"A Busy First Day","summaryVi":"Tìm công việc từng người đang làm và suy ra vì sao ngày đầu của Anna chưa suôn sẻ.","summaryEn":"Identify what colleagues are doing and infer why Anna’s first day is not going well.","level":"A2","categoryId":2,"format":"DIALOGUE","suggestedMinutes":12,"provenance":{"sourceName":"VOA Learning English","author":"VOA Learning English","sourceUrl":"https://learningenglish.voanews.com/a/lets-learn-english-lesson-7-what-are-you-doing/3240468.html","rightsUrl":"https://learningenglish.voanews.com/p/6861.html","license":"VOA original educational text: public domain with attribution under its published reuse policy; no third-party media included.","attribution":"Source: VOA Learning English (learningenglish.voanews.com). Original conversation text; Professor Bot teaching asides and multimedia are omitted. Paragraph grouping and comprehension questions by TNEnglish.","rightsConfirmed":true,"levelBasis":"TNEnglish editorial assessment: A2. Everyday/workplace sequences with directions and simple inference. Not an official VOA CEFR rating.","questionAuthor":"TNEnglish editorial preparation, 2026-11-28"}}',N'{"paragraphs":[{"id":"p1","text":"Caty: Come in.\nCaty: Well, Anna, welcome.\nAnna: Thank you.\nCaty: I am your boss, Caty Weaver. But, please call me Caty.\nAnna: Thank you, Ms. Weaver.\nCaty: Just Caty.\nAnna: Sure thing, Ms. Weaver.\nCaty: Okay then. Are you excited?\nAnna: Yes, I am excited!\nCaty: So sorry, but I am busy. Please meet your co-workers. But remember, they are busy working.\nAnna: Sure. Thanks, Ms. Weaver."},{"id":"p2","text":"Anna: Hi there! I’m Anna.\nAnne: Hi, Anna. I’m Anne.\nAnna: Nice to meet you. What are you doing?\nAnne: Um, I’m writing.\nAnna: You are writing! You are writing a lot!\nAnna: (Spills papers) Oh! Oh dear.\nAnne: No! No! That''s okay.\nAnna: I am sorry!\nAnne: That’s okay. Really.\nAnna: I am sorry!\nAnne: Please. Please. Please stop. Please.\nAnna: Sorry. Sorry."},{"id":"p3","text":"Jonathan: (in the studio) “and people all around the world are waiting to hear news about the next president…”\nAnna: Jonathan, hi! Remember me? I live in your building.\nJonathan: Oh. Uh. Hi, Anna.\nAnna: What are you doing?\nJonathan: I am doing my show!\nAnna: Oh, sorry. Are you recording?\nJonathan: Yes! And, now I have to record again!\nAnna: Sorry. Have a good show.\nJonathan: Thank you.\nAnna: Sorry."},{"id":"p4","text":"Amelia: The word of the day is social. Social -\nAnna: Oh! Hi!\nAmelia: - is an adjective.\nAnna: Hi! I’m Anna!\nAmelia: Hi. I’m Amelia.\nAnna: Nice to meet you!\nAnna: What are you doing?\nAmelia: I’m reading.\nAnna: Are you reading the news? Hi!\nAmelia: No, I’m reading for my show.\nAmelia: (to camera person) Can I read again?\nAnna: Sorry."},{"id":"p5","text":"Anna: This day is not going well.\nCaty: Anna! Hi! What’re you doing?\nAnna: I am bothering people, Ms. Weaver.\nCaty: Let’s go to my office and talk.\nAnna: I like to talk with you, Ms. Weaver.\nCaty: It’s Caty.\nAnna: Right. Thanks ... Ms. Weaver"}],"groups":[{"id":"g-mcq","type":"SINGLE_CHOICE","instructionVi":"Chọn một đáp án đúng nhất theo bài đọc.","instructionEn":"Choose the best answer according to the text.","prompt":"","options":[{"id":"o-mcq-1","text":"She keeps interrupting busy colleagues"},{"id":"o-mcq-2","text":"She has lost her apartment key"},{"id":"o-mcq-3","text":"She cannot find any co-workers"}],"slots":[{"id":"q-mcq","prompt":"Why does Anna say her day is not going well?","skill":"INFERENCE","maxWords":null,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-tf","type":"TRUE_FALSE_NOT_GIVEN","instructionVi":"Chọn Đúng nếu phù hợp, Sai nếu trái với bài, hoặc Không có thông tin nếu bài không cho biết.","instructionEn":"Choose True if the statement agrees, False if it contradicts the text, or Not Given if the text does not establish it.","prompt":"","options":[],"slots":[{"id":"q-tf-1","prompt":"Caty asks Anna to call her Caty.","skill":"DETAIL","maxWords":null,"paragraphId":null},{"id":"q-tf-2","prompt":"Amelia is reading the news.","skill":"DETAIL","maxWords":null,"paragraphId":null},{"id":"q-tf-3","prompt":"Anne has worked at the office for ten years.","skill":"DETAIL","maxWords":null,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-gap","type":"GAP_FILL","instructionVi":"Điền một từ hoặc số theo bài đọc.","instructionEn":"Complete the sentence with one word or a number from the text.","prompt":"Anne tells Anna that she is {{blank:q-gap}}.","options":[],"slots":[{"id":"q-gap","prompt":"","skill":"DETAIL","maxWords":1,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-short","type":"SHORT_ANSWER","instructionVi":"Trả lời bằng từ và/hoặc số trong bài, tối đa năm từ. Từ có dấu gạch nối được tính là một từ.","instructionEn":"Answer using words and/or numbers from the text, in no more than five words. A hyphenated word counts as one word.","prompt":"","options":[],"slots":[{"id":"q-short","prompt":"What does Jonathan have to do again?","skill":"DETAIL","maxWords":5,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-headings","type":"MATCHING_HEADINGS","instructionVi":"Chọn tiêu đề phù hợp nhất cho từng đoạn. Có tiêu đề không dùng; mỗi tiêu đề chỉ dùng một lần.","instructionEn":"Choose the best heading for each paragraph. There are extra headings. Use each heading only once.","prompt":"","options":[{"id":"o-head-6","text":"Taking a holiday"},{"id":"o-head-5","text":"Time to talk with Caty"},{"id":"o-head-4","text":"Reading for a show"},{"id":"o-head-3","text":"A recording interrupted"},{"id":"o-head-2","text":"Interrupting a writer"},{"id":"o-head-1","text":"Advice from the boss"}],"slots":[{"id":"q-heading-1","prompt":"","skill":"MAIN_IDEA","maxWords":null,"paragraphId":"p1"},{"id":"q-heading-3","prompt":"","skill":"MAIN_IDEA","maxWords":null,"paragraphId":"p3"}],"allowReuse":false,"wordBank":[]}]}',N'[{"slotId":"q-mcq","optionId":"o-mcq-1","value":null,"acceptedAnswers":[],"explanationVi":"Anna liên tục làm gián đoạn đồng nghiệp đang viết, ghi hình và đọc; cuối bài cô thừa nhận đang làm phiền mọi người. Căn cứ: “Anna: This day is not going well.\nCaty: Anna! Hi! What’re you doing?\nAnna: I am bothering people, Ms. Weaver.\nCaty: Let’s go to my office and talk.\nAnna: I like to talk with you, Ms. Weaver.\nCaty: It’s Caty.\nAnna: Right. Thanks ... Ms. Weaver”","explanationEn":"Anna interrupts colleagues who are writing, recording and reading; at the end she admits she is bothering people. Evidence: “Anna: This day is not going well.\nCaty: Anna! Hi! What’re you doing?\nAnna: I am bothering people, Ms. Weaver.\nCaty: Let’s go to my office and talk.\nAnna: I like to talk with you, Ms. Weaver.\nCaty: It’s Caty.\nAnna: Right. Thanks ... Ms. Weaver”","evidenceParagraphIds":["p5"],"noEvidenceReason":""},{"slotId":"q-tf-1","optionId":null,"value":"TRUE","acceptedAnswers":[],"explanationVi":"Phát biểu này phù hợp với thông tin trong đoạn A. Căn cứ: “Caty: Come in.\nCaty: Well, Anna, welcome.\nAnna: Thank you.\nCaty: I am your boss, Caty Weaver. But, please call me Caty.\nAnna: Thank you, Ms. Weaver.\nCaty: Just Caty.\nAnna: Sure thing, Ms. Weaver.\nCaty: Okay then. Are you excited?\nAnna: Yes, I am excited!\nCaty: So sorry, but I am busy. Please meet your co-workers. But remember, they are busy working.\nAnna: Sure. Thanks, Ms. Weaver.”","explanationEn":"This statement agrees with paragraph A. Evidence: “Caty: Come in.\nCaty: Well, Anna, welcome.\nAnna: Thank you.\nCaty: I am your boss, Caty Weaver. But, please call me Caty.\nAnna: Thank you, Ms. Weaver.\nCaty: Just Caty.\nAnna: Sure thing, Ms. Weaver.\nCaty: Okay then. Are you excited?\nAnna: Yes, I am excited!\nCaty: So sorry, but I am busy. Please meet your co-workers. But remember, they are busy working.\nAnna: Sure. Thanks, Ms. Weaver.”","evidenceParagraphIds":["p1"],"noEvidenceReason":""},{"slotId":"q-tf-2","optionId":null,"value":"FALSE","acceptedAnswers":[],"explanationVi":"Amelia phủ nhận đang đọc tin tức và giải thích rằng cô đọc cho chương trình của mình. Căn cứ: “Amelia: The word of the day is social. Social -\nAnna: Oh! Hi!\nAmelia: - is an adjective.\nAnna: Hi! I’m Anna!\nAmelia: Hi. I’m Amelia.\nAnna: Nice to meet you!\nAnna: What are you doing?\nAmelia: I’m reading.\nAnna: Are you reading the news? Hi!\nAmelia: No, I’m reading for my show.\nAmelia: (to camera person) Can I read again?\nAnna: Sorry.”","explanationEn":"Amelia denies reading the news and explains that she is reading for her show. Evidence: “Amelia: The word of the day is social. Social -\nAnna: Oh! Hi!\nAmelia: - is an adjective.\nAnna: Hi! I’m Anna!\nAmelia: Hi. I’m Amelia.\nAnna: Nice to meet you!\nAnna: What are you doing?\nAmelia: I’m reading.\nAnna: Are you reading the news? Hi!\nAmelia: No, I’m reading for my show.\nAmelia: (to camera person) Can I read again?\nAnna: Sorry.”","evidenceParagraphIds":["p4"],"noEvidenceReason":""},{"slotId":"q-tf-3","optionId":null,"value":"NOT_GIVEN","acceptedAnswers":[],"explanationVi":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “Anne has worked at the office for ten years.”.","explanationEn":"The text does not provide enough information to confirm or contradict this detail.","evidenceParagraphIds":[],"noEvidenceReason":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “Anne has worked at the office for ten years.”."},{"slotId":"q-gap","optionId":null,"value":null,"acceptedAnswers":["writing"],"explanationVi":"Từ/số cần điền là “writing”, theo thông tin ở đoạn B. Căn cứ: “Anna: Hi there! I’m Anna.\nAnne: Hi, Anna. I’m Anne.\nAnna: Nice to meet you. What are you doing?\nAnne: Um, I’m writing.\nAnna: You are writing! You are writing a lot!\nAnna: (Spills papers) Oh! Oh dear.\nAnne: No! No! That''s okay.\nAnna: I am sorry!\nAnne: That’s okay. Really.\nAnna: I am sorry!\nAnne: Please. Please. Please stop. Please.\nAnna: Sorry. Sorry.”","explanationEn":"The missing word or number is “writing”, as stated in paragraph B. Evidence: “Anna: Hi there! I’m Anna.\nAnne: Hi, Anna. I’m Anne.\nAnna: Nice to meet you. What are you doing?\nAnne: Um, I’m writing.\nAnna: You are writing! You are writing a lot!\nAnna: (Spills papers) Oh! Oh dear.\nAnne: No! No! That''s okay.\nAnna: I am sorry!\nAnne: That’s okay. Really.\nAnna: I am sorry!\nAnne: Please. Please. Please stop. Please.\nAnna: Sorry. Sorry.”","evidenceParagraphIds":["p2"],"noEvidenceReason":""},{"slotId":"q-short","optionId":null,"value":null,"acceptedAnswers":["record","record again"],"explanationVi":"Câu trả lời là “record”. Đoạn C cung cấp trực tiếp chi tiết này. Căn cứ: “Jonathan: (in the studio) “and people all around the world are waiting to hear news about the next president…”\nAnna: Jonathan, hi! Remember me? I live in your building.\nJonathan: Oh. Uh. Hi, Anna.\nAnna: What are you doing?\nJonathan: I am doing my show!\nAnna: Oh, sorry. Are you recording?\nJonathan: Yes! And, now I have to record again!\nAnna: Sorry. Have a good show.\nJonathan: Thank you.\nAnna: Sorry.”","explanationEn":"The answer is “record”. Paragraph C directly supplies this detail. Evidence: “Jonathan: (in the studio) “and people all around the world are waiting to hear news about the next president…”\nAnna: Jonathan, hi! Remember me? I live in your building.\nJonathan: Oh. Uh. Hi, Anna.\nAnna: What are you doing?\nJonathan: I am doing my show!\nAnna: Oh, sorry. Are you recording?\nJonathan: Yes! And, now I have to record again!\nAnna: Sorry. Have a good show.\nJonathan: Thank you.\nAnna: Sorry.”","evidenceParagraphIds":["p3"],"noEvidenceReason":""},{"slotId":"q-heading-1","optionId":"o-head-1","value":null,"acceptedAnswers":[],"explanationVi":"“Advice from the boss” tóm tắt mục đích chính của đoạn A, thay vì chỉ nêu một chi tiết nhỏ. Căn cứ: “Caty: Come in.\nCaty: Well, Anna, welcome.\nAnna: Thank you.\nCaty: I am your boss, Caty Weaver. But, please call me Caty.\nAnna: Thank you, Ms. Weaver.\nCaty: Just Caty.\nAnna: Sure thing, Ms. Weaver.\nCaty: Okay then. Are you excited?\nAnna: Yes, I am excited!\nCaty: So sorry, but I am busy. Please meet your co-workers. But remember, they are busy working.\nAnna: Sure. Thanks, Ms. Weaver.”","explanationEn":"“Advice from the boss” summarises the main purpose of paragraph A, rather than a minor detail. Evidence: “Caty: Come in.\nCaty: Well, Anna, welcome.\nAnna: Thank you.\nCaty: I am your boss, Caty Weaver. But, please call me Caty.\nAnna: Thank you, Ms. Weaver.\nCaty: Just Caty.\nAnna: Sure thing, Ms. Weaver.\nCaty: Okay then. Are you excited?\nAnna: Yes, I am excited!\nCaty: So sorry, but I am busy. Please meet your co-workers. But remember, they are busy working.\nAnna: Sure. Thanks, Ms. Weaver.”","evidenceParagraphIds":["p1"],"noEvidenceReason":""},{"slotId":"q-heading-3","optionId":"o-head-3","value":null,"acceptedAnswers":[],"explanationVi":"“A recording interrupted” tóm tắt mục đích chính của đoạn C, thay vì chỉ nêu một chi tiết nhỏ. Căn cứ: “Jonathan: (in the studio) “and people all around the world are waiting to hear news about the next president…”\nAnna: Jonathan, hi! Remember me? I live in your building.\nJonathan: Oh. Uh. Hi, Anna.\nAnna: What are you doing?\nJonathan: I am doing my show!\nAnna: Oh, sorry. Are you recording?\nJonathan: Yes! And, now I have to record again!\nAnna: Sorry. Have a good show.\nJonathan: Thank you.\nAnna: Sorry.”","explanationEn":"“A recording interrupted” summarises the main purpose of paragraph C, rather than a minor detail. Evidence: “Jonathan: (in the studio) “and people all around the world are waiting to hear news about the next president…”\nAnna: Jonathan, hi! Remember me? I live in your building.\nJonathan: Oh. Uh. Hi, Anna.\nAnna: What are you doing?\nJonathan: I am doing my show!\nAnna: Oh, sorry. Are you recording?\nJonathan: Yes! And, now I have to record again!\nAnna: Sorry. Have a good show.\nJonathan: Thank you.\nAnna: Sorry.”","evidenceParagraphIds":["p3"],"noEvidenceReason":""}]',312,8,1,N'EXACT_NORMALIZED_V1',0,N'2026-11-28T10:51:07.1827531');
INSERT [reading].[reading_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[category_id],[metadata_json],[public_content_json],[private_key_json],[word_count],[slot_count],[schema_version],[normalizer_version],[row_revision],[published_at]) VALUES(N'9ead0001-2026-4028-8000-000000000007',N'9ead0000-2026-4028-8000-000000000007',1,N'PUBLISHED',N'Budget Cuts and Office Rumours',N'B1',2,N'{"title":"Budget Cuts and Office Rumours","summaryVi":"Phân biệt tin đồn và thông tin đã được xác nhận trong một cuộc họp ở The Studio.","summaryEn":"Distinguish office rumours from confirmed information at The Studio.","level":"B1","categoryId":2,"format":"DIALOGUE","suggestedMinutes":18,"provenance":{"sourceName":"VOA Learning English","author":"VOA Learning English","sourceUrl":"https://learningenglish.voanews.com/a/lets-learn-english-level-2-lesson1/3960391.html","rightsUrl":"https://learningenglish.voanews.com/p/6861.html","license":"VOA original educational text: public domain with attribution under its published reuse policy; no third-party media included.","attribution":"Source: VOA Learning English (learningenglish.voanews.com). Original conversation text; Professor Bot teaching asides and multimedia are omitted. Paragraph grouping and comprehension questions by TNEnglish.","rightsConfirmed":true,"levelBasis":"TNEnglish editorial assessment: B1. Connected dialogue with contrasting viewpoints, reasons and implied meaning. Not an official VOA CEFR rating.","questionAuthor":"TNEnglish editorial preparation, 2026-11-28"}}',N'{"paragraphs":[{"id":"p1","text":"Anna: Hum. Oh! “Important meeting. Everyone must come.” Well, back to work! And my boss has called a meeting. I wonder what it''s about. Maybe we''re all getting raises! Ooo, there''s Jonathan! Maybe he knows."},{"id":"p2","text":"Anna: So, Jonathan, what do you think today''s meeting is about? The email sounded important.\nJonathan: Well, I have heard people in the building talking about budget cuts.\nAnna: Oh! Budget cuts? Wait, who has been talking about budget cuts?\nJonathan: Mark in Accounting.\nAnna: Mark in Accounting? That''s one person. That''s not “people.”\nJonathan: I know, but Mark knows everything that goes on at The Studio.\nAnna: That is true. But wait, look at us. We shouldn''t gossip. That''s how rumors start. We''ll just go to the meeting and see what happens.\nJonathan: You''re right. No more talk about budget cuts."},{"id":"p3","text":"Amelia: Budget cuts? Oh no!\nAmelia: I just heard Anna and Jonathan talking about budget cuts.\nKaveh: That must be what the meeting is about. When there are budget cuts, people lose their jobs.\nAmelia: Not you. You''re a good reporter.\nKaveh: And it''s not you. You''ve done a great job as a videographer.\nAmelia: I can''t go back to being a detective. Criminals scare me!\nKaveh: And I can''t go back to being a teacher! High school kids scare me!"},{"id":"p4","text":"Kaveh: Penelope, have you heard the news? Today''s meeting is about budget cuts.\nPenelope: That''s awful! What should I do?\nKaveh: Update your résumé. I’ve already updated mine. I’ll see you at the meeting."},{"id":"p5","text":"Ms. Weaver: Hello everyone! Quiet, please. Quiet, please!\nMs. Weaver: This meeting won’t take long. Then you can all leave.\nMs. Weaver: What is wrong with everyone? You look like I''m going to fire you. Ha-ha-ha-ha-ha! Seriously, what is wrong with everyone?\nAnna: Excuse me, Ms. Weaver?\nMs. Weaver: Yes, Anna.\nAnna: Well, everyone has been worrying about, you know … We’ve been worrying that you are going to fire us!\nMs. Weaver: I’m not going to fire any of you! No! The reason for this meeting is to tell you what a good job you’ve been doing and give out new assignments. Budget cuts have been happening. But only one person has lost their job -- Mark in Accounting? Now, let’s talk about those new assignments."}],"groups":[{"id":"g-mcq","type":"SINGLE_CHOICE","instructionVi":"Chọn một đáp án đúng nhất theo bài đọc.","instructionEn":"Choose the best answer according to the text.","prompt":"","options":[{"id":"o-mcq-2","text":"Every meeting announces job losses"},{"id":"o-mcq-3","text":"Only managers need to update their résumés"},{"id":"o-mcq-1","text":"A rumour can spread before its meaning is checked"}],"slots":[{"id":"q-mcq","prompt":"What is the main lesson of the story?","skill":"INFERENCE","maxWords":null,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-tf","type":"TRUE_FALSE_NOT_GIVEN","instructionVi":"Chọn Đúng nếu phù hợp, Sai nếu trái với bài, hoặc Không có thông tin nếu bài không cho biết.","instructionEn":"Choose True if the statement agrees, False if it contradicts the text, or Not Given if the text does not establish it.","prompt":"","options":[],"slots":[{"id":"q-tf-2","prompt":"Ms. Weaver plans to dismiss Anna and her team.","skill":"DETAIL","maxWords":null,"paragraphId":null},{"id":"q-tf-3","prompt":"The new assignments include a foreign trip.","skill":"DETAIL","maxWords":null,"paragraphId":null},{"id":"q-tf-1","prompt":"Jonathan’s information came from Mark in Accounting.","skill":"DETAIL","maxWords":null,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-gap","type":"GAP_FILL","instructionVi":"Điền một từ hoặc số theo bài đọc.","instructionEn":"Complete the sentence with one word or a number from the text.","prompt":"Kaveh has already updated his {{blank:q-gap}}.","options":[],"slots":[{"id":"q-gap","prompt":"","skill":"DETAIL","maxWords":1,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-short","type":"SHORT_ANSWER","instructionVi":"Trả lời bằng từ và/hoặc số trong bài, tối đa năm từ. Từ có dấu gạch nối được tính là một từ.","instructionEn":"Answer using words and/or numbers from the text, in no more than five words. A hyphenated word counts as one word.","prompt":"","options":[],"slots":[{"id":"q-short","prompt":"Who has actually lost a job?","skill":"DETAIL","maxWords":5,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-headings","type":"MATCHING_HEADINGS","instructionVi":"Chọn tiêu đề phù hợp nhất cho từng đoạn. Có tiêu đề không dùng; mỗi tiêu đề chỉ dùng một lần.","instructionEn":"Choose the best heading for each paragraph. There are extra headings. Use each heading only once.","prompt":"","options":[{"id":"o-head-6","text":"A new office location"},{"id":"o-head-5","text":"What the meeting is really about"},{"id":"o-head-4","text":"Preparing for possible job loss"},{"id":"o-head-3","text":"Worry spreads among colleagues"},{"id":"o-head-2","text":"Checking a rumour’s source"},{"id":"o-head-1","text":"A meeting announcement"}],"slots":[{"id":"q-heading-1","prompt":"","skill":"MAIN_IDEA","maxWords":null,"paragraphId":"p1"},{"id":"q-heading-3","prompt":"","skill":"MAIN_IDEA","maxWords":null,"paragraphId":"p3"}],"allowReuse":false,"wordBank":[]}]}',N'[{"slotId":"q-mcq","optionId":"o-mcq-1","value":null,"acceptedAnswers":[],"explanationVi":"Tin từ một người bị truyền thành lo ngại sa thải cả nhóm; Ms. Weaver phải giải thích cuộc họp là để giao việc mới. Căn cứ: “Ms. Weaver: Hello everyone! Quiet, please. Quiet, please!\nMs. Weaver: This meeting won’t take long. Then you can all leave.\nMs. Weaver: What is wrong with everyone? You look like I''m going to fire you. Ha-ha-ha-ha-ha! Seriously, what is wrong with everyone?\nAnna: Excuse me, Ms. Weaver?\nMs. Weaver: Yes, Anna.\nAnna: Well, everyone has been worrying about, you know … We’ve been worrying that you are going to fire us!\nMs. Weaver: I’m not going to fire any of you! No! The reason for this meeting is to tell you what a good job you’ve been doing and give out new assignments. Budget cuts have been happening. But only one person has lost their job -- Mark in Accounting? Now, let’s talk about those new assignments.”","explanationEn":"Information from one person spreads into fear of team-wide dismissal; Ms. Weaver explains that the meeting is for new assignments. Evidence: “Ms. Weaver: Hello everyone! Quiet, please. Quiet, please!\nMs. Weaver: This meeting won’t take long. Then you can all leave.\nMs. Weaver: What is wrong with everyone? You look like I''m going to fire you. Ha-ha-ha-ha-ha! Seriously, what is wrong with everyone?\nAnna: Excuse me, Ms. Weaver?\nMs. Weaver: Yes, Anna.\nAnna: Well, everyone has been worrying about, you know … We’ve been worrying that you are going to fire us!\nMs. Weaver: I’m not going to fire any of you! No! The reason for this meeting is to tell you what a good job you’ve been doing and give out new assignments. Budget cuts have been happening. But only one person has lost their job -- Mark in Accounting? Now, let’s talk about those new assignments.”","evidenceParagraphIds":["p5"],"noEvidenceReason":""},{"slotId":"q-tf-1","optionId":null,"value":"TRUE","acceptedAnswers":[],"explanationVi":"Phát biểu này phù hợp với thông tin trong đoạn B. Căn cứ: “Anna: So, Jonathan, what do you think today''s meeting is about? The email sounded important.\nJonathan: Well, I have heard people in the building talking about budget cuts.\nAnna: Oh! Budget cuts? Wait, who has been talking about budget cuts?\nJonathan: Mark in Accounting.\nAnna: Mark in Accounting? That''s one person. That''s not “people.”\nJonathan: I know, but Mark knows everything that goes on at The Studio.\nAnna: That is true. But wait, look at us. We shouldn''t gossip. That''s how rumors start. We''ll just go to the meeting and see what happens.\nJonathan: You''re right. No more talk about budget cuts.”","explanationEn":"This statement agrees with paragraph B. Evidence: “Anna: So, Jonathan, what do you think today''s meeting is about? The email sounded important.\nJonathan: Well, I have heard people in the building talking about budget cuts.\nAnna: Oh! Budget cuts? Wait, who has been talking about budget cuts?\nJonathan: Mark in Accounting.\nAnna: Mark in Accounting? That''s one person. That''s not “people.”\nJonathan: I know, but Mark knows everything that goes on at The Studio.\nAnna: That is true. But wait, look at us. We shouldn''t gossip. That''s how rumors start. We''ll just go to the meeting and see what happens.\nJonathan: You''re right. No more talk about budget cuts.”","evidenceParagraphIds":["p2"],"noEvidenceReason":""},{"slotId":"q-tf-2","optionId":null,"value":"FALSE","acceptedAnswers":[],"explanationVi":"Ms. Weaver khẳng định không sa thải ai trong nhóm. Mark ở bộ phận kế toán là người đã mất việc. Căn cứ: “Ms. Weaver: Hello everyone! Quiet, please. Quiet, please!\nMs. Weaver: This meeting won’t take long. Then you can all leave.\nMs. Weaver: What is wrong with everyone? You look like I''m going to fire you. Ha-ha-ha-ha-ha! Seriously, what is wrong with everyone?\nAnna: Excuse me, Ms. Weaver?\nMs. Weaver: Yes, Anna.\nAnna: Well, everyone has been worrying about, you know … We’ve been worrying that you are going to fire us!\nMs. Weaver: I’m not going to fire any of you! No! The reason for this meeting is to tell you what a good job you’ve been doing and give out new assignments. Budget cuts have been happening. But only one person has lost their job -- Mark in Accounting? Now, let’s talk about those new assignments.”","explanationEn":"Ms. Weaver explicitly says she will not fire any of the team. Mark in Accounting is the person who lost his job. Evidence: “Ms. Weaver: Hello everyone! Quiet, please. Quiet, please!\nMs. Weaver: This meeting won’t take long. Then you can all leave.\nMs. Weaver: What is wrong with everyone? You look like I''m going to fire you. Ha-ha-ha-ha-ha! Seriously, what is wrong with everyone?\nAnna: Excuse me, Ms. Weaver?\nMs. Weaver: Yes, Anna.\nAnna: Well, everyone has been worrying about, you know … We’ve been worrying that you are going to fire us!\nMs. Weaver: I’m not going to fire any of you! No! The reason for this meeting is to tell you what a good job you’ve been doing and give out new assignments. Budget cuts have been happening. But only one person has lost their job -- Mark in Accounting? Now, let’s talk about those new assignments.”","evidenceParagraphIds":["p5"],"noEvidenceReason":""},{"slotId":"q-tf-3","optionId":null,"value":"NOT_GIVEN","acceptedAnswers":[],"explanationVi":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “The new assignments include a foreign trip.”.","explanationEn":"The text does not provide enough information to confirm or contradict this detail.","evidenceParagraphIds":[],"noEvidenceReason":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “The new assignments include a foreign trip.”."},{"slotId":"q-gap","optionId":null,"value":null,"acceptedAnswers":["résumé","resume"],"explanationVi":"Từ/số cần điền là “résumé”, theo thông tin ở đoạn D. Căn cứ: “Kaveh: Penelope, have you heard the news? Today''s meeting is about budget cuts.\nPenelope: That''s awful! What should I do?\nKaveh: Update your résumé. I’ve already updated mine. I’ll see you at the meeting.”","explanationEn":"The missing word or number is “résumé”, as stated in paragraph D. Evidence: “Kaveh: Penelope, have you heard the news? Today''s meeting is about budget cuts.\nPenelope: That''s awful! What should I do?\nKaveh: Update your résumé. I’ve already updated mine. I’ll see you at the meeting.”","evidenceParagraphIds":["p4"],"noEvidenceReason":""},{"slotId":"q-short","optionId":null,"value":null,"acceptedAnswers":["Mark","Mark in Accounting"],"explanationVi":"Câu trả lời là “Mark”. Đoạn E cung cấp trực tiếp chi tiết này. Căn cứ: “Ms. Weaver: Hello everyone! Quiet, please. Quiet, please!\nMs. Weaver: This meeting won’t take long. Then you can all leave.\nMs. Weaver: What is wrong with everyone? You look like I''m going to fire you. Ha-ha-ha-ha-ha! Seriously, what is wrong with everyone?\nAnna: Excuse me, Ms. Weaver?\nMs. Weaver: Yes, Anna.\nAnna: Well, everyone has been worrying about, you know … We’ve been worrying that you are going to fire us!\nMs. Weaver: I’m not going to fire any of you! No! The reason for this meeting is to tell you what a good job you’ve been doing and give out new assignments. Budget cuts have been happening. But only one person has lost their job -- Mark in Accounting? Now, let’s talk about those new assignments.”","explanationEn":"The answer is “Mark”. Paragraph E directly supplies this detail. Evidence: “Ms. Weaver: Hello everyone! Quiet, please. Quiet, please!\nMs. Weaver: This meeting won’t take long. Then you can all leave.\nMs. Weaver: What is wrong with everyone? You look like I''m going to fire you. Ha-ha-ha-ha-ha! Seriously, what is wrong with everyone?\nAnna: Excuse me, Ms. Weaver?\nMs. Weaver: Yes, Anna.\nAnna: Well, everyone has been worrying about, you know … We’ve been worrying that you are going to fire us!\nMs. Weaver: I’m not going to fire any of you! No! The reason for this meeting is to tell you what a good job you’ve been doing and give out new assignments. Budget cuts have been happening. But only one person has lost their job -- Mark in Accounting? Now, let’s talk about those new assignments.”","evidenceParagraphIds":["p5"],"noEvidenceReason":""},{"slotId":"q-heading-1","optionId":"o-head-1","value":null,"acceptedAnswers":[],"explanationVi":"“A meeting announcement” tóm tắt mục đích chính của đoạn A, thay vì chỉ nêu một chi tiết nhỏ. Căn cứ: “Anna: Hum. Oh! “Important meeting. Everyone must come.” Well, back to work! And my boss has called a meeting. I wonder what it''s about. Maybe we''re all getting raises! Ooo, there''s Jonathan! Maybe he knows.”","explanationEn":"“A meeting announcement” summarises the main purpose of paragraph A, rather than a minor detail. Evidence: “Anna: Hum. Oh! “Important meeting. Everyone must come.” Well, back to work! And my boss has called a meeting. I wonder what it''s about. Maybe we''re all getting raises! Ooo, there''s Jonathan! Maybe he knows.”","evidenceParagraphIds":["p1"],"noEvidenceReason":""},{"slotId":"q-heading-3","optionId":"o-head-3","value":null,"acceptedAnswers":[],"explanationVi":"“Worry spreads among colleagues” tóm tắt mục đích chính của đoạn C, thay vì chỉ nêu một chi tiết nhỏ. Căn cứ: “Amelia: Budget cuts? Oh no!\nAmelia: I just heard Anna and Jonathan talking about budget cuts.\nKaveh: That must be what the meeting is about. When there are budget cuts, people lose their jobs.\nAmelia: Not you. You''re a good reporter.\nKaveh: And it''s not you. You''ve done a great job as a videographer.\nAmelia: I can''t go back to being a detective. Criminals scare me!\nKaveh: And I can''t go back to being a teacher! High school kids scare me!”","explanationEn":"“Worry spreads among colleagues” summarises the main purpose of paragraph C, rather than a minor detail. Evidence: “Amelia: Budget cuts? Oh no!\nAmelia: I just heard Anna and Jonathan talking about budget cuts.\nKaveh: That must be what the meeting is about. When there are budget cuts, people lose their jobs.\nAmelia: Not you. You''re a good reporter.\nKaveh: And it''s not you. You''ve done a great job as a videographer.\nAmelia: I can''t go back to being a detective. Criminals scare me!\nKaveh: And I can''t go back to being a teacher! High school kids scare me!”","evidenceParagraphIds":["p3"],"noEvidenceReason":""}]',379,8,1,N'EXACT_NORMALIZED_V1',0,N'2026-11-28T10:51:26.8507586');
INSERT [reading].[reading_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[category_id],[metadata_json],[public_content_json],[private_key_json],[word_count],[slot_count],[schema_version],[normalizer_version],[row_revision],[published_at]) VALUES(N'9ead0001-2026-4028-8000-000000000008',N'9ead0000-2026-4028-8000-000000000008',1,N'PUBLISHED',N'The Interview',N'B1',2,N'{"title":"The Interview","summaryVi":"Đọc yêu cầu tuyển cộng sự, lời phỏng vấn và lý do sự khác biệt có thể hữu ích.","summaryEn":"Read a partner brief, a job interview and why contrasting personalities can help.","level":"B1","categoryId":2,"format":"DIALOGUE","suggestedMinutes":18,"provenance":{"sourceName":"VOA Learning English","author":"VOA Learning English","sourceUrl":"https://learningenglish.voanews.com/a/lets-learn-english-level-2-lesson-2/3960471.html","rightsUrl":"https://learningenglish.voanews.com/p/6861.html","license":"VOA original educational text: public domain with attribution under its published reuse policy; no third-party media included.","attribution":"Source: VOA Learning English (learningenglish.voanews.com). Original conversation text; Professor Bot teaching asides and multimedia are omitted. Paragraph grouping and comprehension questions by TNEnglish.","rightsConfirmed":true,"levelBasis":"TNEnglish editorial assessment: B1. Connected dialogue with contrasting viewpoints, reasons and implied meaning. Not an official VOA CEFR rating.","questionAuthor":"TNEnglish editorial preparation, 2026-11-28"}}',N'{"paragraphs":[{"id":"p1","text":"Anna: Ms. Weaver is giving new assignments out. I am ready to take on anything she gives me. Well, except reporting traffic from a helicopter. Wish me luck."},{"id":"p2","text":"Ms. Weaver: So, as I said at the meeting last week, I have new assignments for everyone at The Studio. Anna, you''re good at asking questions. So, I want you to go back to hosting and reporting.\nAnna: That sounds great.\nMs. Weaver: You''re also a team player. So, I want you team up with someone ...\nAnna: That sounds even better!\nMs. Weaver: ... someone who is very \"different\" from you.\nAnna: That sounds ... what do you mean \"different\"?\nMs. Weaver: Well, you are very cheerful, you''re a people person. I want you to team up with someone who ... isn''t.\nAnna: Ms. Weaver, I will find that person."},{"id":"p3","text":"Mimi: Excuse me. Are you using this chair?\nPete: Yes.\nAnna: Pete, hi! Thanks for meeting me.\nPete: Sure. But I don’t have lots of time, Anna. I’m busy looking for work.\nAnna: Pete, you can tear these want ads up and throw them away! I have good news!\nPete: Anna, I was working on that crossword puzzle.\nAnna: Oh. Sorry. Sorry. Pete, forget about the crossword puzzle. I have a job offer for you!\nPete: I''m listening.\nAnna: My boss wants me to team up with someone to host a talk show. But the person must be different from me. So, I thought of you.\nPete: Different from you? What do you mean?\nAnna: I''m sorry, Pete, I don''t have time right now. Here''s my boss''s address. Your interview is tomorrow morning at 10 am.\nPete: But what do you mean “different”?\nAnna: Just be yourself, Pete. Just be yourself."},{"id":"p4","text":"Ms. Weaver: Thanks for coming in, Pete.\nPete: Thanks for the opportunity, Ms. Weaver.\nMs. Weaver: I need to find out if you have the skills for this job. And I want you to be completely honest.\nPete: Okay.\nMs. Weaver: First, let''s talk about your personal skills. Pete, are you a people person?\nPete: Well, okay, sometimes I think people talk too much.\nMs. Weaver: Pete, what work of yours are you most proud of?\nPete: Last year, I locked myself in a cabin and wrote a book. I didn''t speak to anybody the entire time! It was the best two months of my life.\nMs. Weaver: Okay. I think I’ve heard enough."},{"id":"p5","text":"Anna: Hey! Hey, Pete, how was the interview with Ms. Weaver?\nPete: Well, she said I was grumpy and not good with people.\nAnna: And … ?\nPete: And, I got the job!\nAnna: I knew it! Congratulations! Let''s go celebrate.\nPete: Okay!"}],"groups":[{"id":"g-mcq","type":"SINGLE_CHOICE","instructionVi":"Chọn một đáp án đúng nhất theo bài đọc.","instructionEn":"Choose the best answer according to the text.","prompt":"","options":[{"id":"o-mcq-3","text":"He has already hosted the show for years"},{"id":"o-mcq-1","text":"His personality contrasts with Anna’s"},{"id":"o-mcq-2","text":"He has the same personality as Anna"}],"slots":[{"id":"q-mcq","prompt":"Why is Pete a suitable partner for Anna?","skill":"INFERENCE","maxWords":null,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-tf","type":"TRUE_FALSE_NOT_GIVEN","instructionVi":"Chọn Đúng nếu phù hợp, Sai nếu trái với bài, hoặc Không có thông tin nếu bài không cho biết.","instructionEn":"Choose True if the statement agrees, False if it contradicts the text, or Not Given if the text does not establish it.","prompt":"","options":[],"slots":[{"id":"q-tf-3","prompt":"Pete’s book became a bestseller.","skill":"DETAIL","maxWords":null,"paragraphId":null},{"id":"q-tf-1","prompt":"Anna’s new work includes hosting and reporting.","skill":"DETAIL","maxWords":null,"paragraphId":null},{"id":"q-tf-2","prompt":"Pete says he loves talking to people all day.","skill":"DETAIL","maxWords":null,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-gap","type":"GAP_FILL","instructionVi":"Điền một từ hoặc số theo bài đọc.","instructionEn":"Complete the sentence with one word or a number from the text.","prompt":"Pete wrote a book while staying in a {{blank:q-gap}}.","options":[],"slots":[{"id":"q-gap","prompt":"","skill":"DETAIL","maxWords":1,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-short","type":"SHORT_ANSWER","instructionVi":"Trả lời bằng từ và/hoặc số trong bài, tối đa năm từ. Từ có dấu gạch nối được tính là một từ.","instructionEn":"Answer using words and/or numbers from the text, in no more than five words. A hyphenated word counts as one word.","prompt":"","options":[],"slots":[{"id":"q-short","prompt":"What time is Pete’s interview?","skill":"DETAIL","maxWords":5,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-headings","type":"MATCHING_HEADINGS","instructionVi":"Chọn tiêu đề phù hợp nhất cho từng đoạn. Có tiêu đề không dùng; mỗi tiêu đề chỉ dùng một lần.","instructionEn":"Choose the best heading for each paragraph. There are extra headings. Use each heading only once.","prompt":"","options":[{"id":"o-head-6","text":"Applying for a helicopter licence"},{"id":"o-head-5","text":"An unexpected success"},{"id":"o-head-4","text":"Pete describes his personal skills"},{"id":"o-head-3","text":"Anna offers Pete an interview"},{"id":"o-head-2","text":"A very different partner"},{"id":"o-head-1","text":"Ready for a new assignment"}],"slots":[{"id":"q-heading-1","prompt":"","skill":"MAIN_IDEA","maxWords":null,"paragraphId":"p1"},{"id":"q-heading-3","prompt":"","skill":"MAIN_IDEA","maxWords":null,"paragraphId":"p3"}],"allowReuse":false,"wordBank":[]}]}',N'[{"slotId":"q-mcq","optionId":"o-mcq-1","value":null,"acceptedAnswers":[],"explanationVi":"Ms. Weaver muốn một người không vui vẻ, hướng ngoại như Anna. Sự cộc cằn và ít giao tiếp của Pete phù hợp yêu cầu tương phản này. Căn cứ: “Ms. Weaver: So, as I said at the meeting last week, I have new assignments for everyone at The Studio. Anna, you''re good at asking questions. So, I want you to go back to hosting and reporting.\nAnna: That sounds great.\nMs. Weaver: You''re also a team player. So, I want you team up with someone ...\nAnna: That sounds even better!\nMs. Weaver: ... someone who is very \"different\" from you.\nAnna: That sounds ... what do you mean \"different\"?\nMs. Weaver: Well, you are very cheerful, you''re a people person. I want you to team up with someone who ... isn''t.\nAnna: Ms. Weaver, I will find that person.”","explanationEn":"Ms. Weaver wants someone unlike cheerful, sociable Anna. Pete’s grumpy, less sociable personality meets that contrasting brief. Evidence: “Ms. Weaver: So, as I said at the meeting last week, I have new assignments for everyone at The Studio. Anna, you''re good at asking questions. So, I want you to go back to hosting and reporting.\nAnna: That sounds great.\nMs. Weaver: You''re also a team player. So, I want you team up with someone ...\nAnna: That sounds even better!\nMs. Weaver: ... someone who is very \"different\" from you.\nAnna: That sounds ... what do you mean \"different\"?\nMs. Weaver: Well, you are very cheerful, you''re a people person. I want you to team up with someone who ... isn''t.\nAnna: Ms. Weaver, I will find that person.”","evidenceParagraphIds":["p2"],"noEvidenceReason":""},{"slotId":"q-tf-1","optionId":null,"value":"TRUE","acceptedAnswers":[],"explanationVi":"Phát biểu này phù hợp với thông tin trong đoạn B. Căn cứ: “Ms. Weaver: So, as I said at the meeting last week, I have new assignments for everyone at The Studio. Anna, you''re good at asking questions. So, I want you to go back to hosting and reporting.\nAnna: That sounds great.\nMs. Weaver: You''re also a team player. So, I want you team up with someone ...\nAnna: That sounds even better!\nMs. Weaver: ... someone who is very \"different\" from you.\nAnna: That sounds ... what do you mean \"different\"?\nMs. Weaver: Well, you are very cheerful, you''re a people person. I want you to team up with someone who ... isn''t.\nAnna: Ms. Weaver, I will find that person.”","explanationEn":"This statement agrees with paragraph B. Evidence: “Ms. Weaver: So, as I said at the meeting last week, I have new assignments for everyone at The Studio. Anna, you''re good at asking questions. So, I want you to go back to hosting and reporting.\nAnna: That sounds great.\nMs. Weaver: You''re also a team player. So, I want you team up with someone ...\nAnna: That sounds even better!\nMs. Weaver: ... someone who is very \"different\" from you.\nAnna: That sounds ... what do you mean \"different\"?\nMs. Weaver: Well, you are very cheerful, you''re a people person. I want you to team up with someone who ... isn''t.\nAnna: Ms. Weaver, I will find that person.”","evidenceParagraphIds":["p2"],"noEvidenceReason":""},{"slotId":"q-tf-2","optionId":null,"value":"FALSE","acceptedAnswers":[],"explanationVi":"Pete nghĩ mọi người nói quá nhiều và coi hai tháng không nói chuyện với ai là thời gian tuyệt nhất. Căn cứ: “Ms. Weaver: Thanks for coming in, Pete.\nPete: Thanks for the opportunity, Ms. Weaver.\nMs. Weaver: I need to find out if you have the skills for this job. And I want you to be completely honest.\nPete: Okay.\nMs. Weaver: First, let''s talk about your personal skills. Pete, are you a people person?\nPete: Well, okay, sometimes I think people talk too much.\nMs. Weaver: Pete, what work of yours are you most proud of?\nPete: Last year, I locked myself in a cabin and wrote a book. I didn''t speak to anybody the entire time! It was the best two months of my life.\nMs. Weaver: Okay. I think I’ve heard enough.”","explanationEn":"Pete thinks people talk too much and describes two months without speaking to anyone as his best time. Evidence: “Ms. Weaver: Thanks for coming in, Pete.\nPete: Thanks for the opportunity, Ms. Weaver.\nMs. Weaver: I need to find out if you have the skills for this job. And I want you to be completely honest.\nPete: Okay.\nMs. Weaver: First, let''s talk about your personal skills. Pete, are you a people person?\nPete: Well, okay, sometimes I think people talk too much.\nMs. Weaver: Pete, what work of yours are you most proud of?\nPete: Last year, I locked myself in a cabin and wrote a book. I didn''t speak to anybody the entire time! It was the best two months of my life.\nMs. Weaver: Okay. I think I’ve heard enough.”","evidenceParagraphIds":["p4"],"noEvidenceReason":""},{"slotId":"q-tf-3","optionId":null,"value":"NOT_GIVEN","acceptedAnswers":[],"explanationVi":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “Pete’s book became a bestseller.”.","explanationEn":"The text does not provide enough information to confirm or contradict this detail.","evidenceParagraphIds":[],"noEvidenceReason":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “Pete’s book became a bestseller.”."},{"slotId":"q-gap","optionId":null,"value":null,"acceptedAnswers":["cabin"],"explanationVi":"Từ/số cần điền là “cabin”, theo thông tin ở đoạn D. Căn cứ: “Ms. Weaver: Thanks for coming in, Pete.\nPete: Thanks for the opportunity, Ms. Weaver.\nMs. Weaver: I need to find out if you have the skills for this job. And I want you to be completely honest.\nPete: Okay.\nMs. Weaver: First, let''s talk about your personal skills. Pete, are you a people person?\nPete: Well, okay, sometimes I think people talk too much.\nMs. Weaver: Pete, what work of yours are you most proud of?\nPete: Last year, I locked myself in a cabin and wrote a book. I didn''t speak to anybody the entire time! It was the best two months of my life.\nMs. Weaver: Okay. I think I’ve heard enough.”","explanationEn":"The missing word or number is “cabin”, as stated in paragraph D. Evidence: “Ms. Weaver: Thanks for coming in, Pete.\nPete: Thanks for the opportunity, Ms. Weaver.\nMs. Weaver: I need to find out if you have the skills for this job. And I want you to be completely honest.\nPete: Okay.\nMs. Weaver: First, let''s talk about your personal skills. Pete, are you a people person?\nPete: Well, okay, sometimes I think people talk too much.\nMs. Weaver: Pete, what work of yours are you most proud of?\nPete: Last year, I locked myself in a cabin and wrote a book. I didn''t speak to anybody the entire time! It was the best two months of my life.\nMs. Weaver: Okay. I think I’ve heard enough.”","evidenceParagraphIds":["p4"],"noEvidenceReason":""},{"slotId":"q-short","optionId":null,"value":null,"acceptedAnswers":["10 am","10 a.m.","10am","10:00 am","10:00 a.m.","ten am","ten a.m."],"explanationVi":"Câu trả lời là “10 am”. Đoạn C cung cấp trực tiếp chi tiết này. Căn cứ: “Mimi: Excuse me. Are you using this chair?\nPete: Yes.\nAnna: Pete, hi! Thanks for meeting me.\nPete: Sure. But I don’t have lots of time, Anna. I’m busy looking for work.\nAnna: Pete, you can tear these want ads up and throw them away! I have good news!\nPete: Anna, I was working on that crossword puzzle.\nAnna: Oh. Sorry. Sorry. Pete, forget about the crossword puzzle. I have a job offer for you!\nPete: I''m listening.\nAnna: My boss wants me to team up with someone to host a talk show. But the person must be different from me. So, I thought of you.\nPete: Different from you? What do you mean?\nAnna: I''m sorry, Pete, I don''t have time right now. Here''s my boss''s address. Your interview is tomorrow morning at 10 am.\nPete: But what do you mean “different”?\nAnna: Just be yourself, Pete. Just be yourself.”","explanationEn":"The answer is “10 am”. Paragraph C directly supplies this detail. Evidence: “Mimi: Excuse me. Are you using this chair?\nPete: Yes.\nAnna: Pete, hi! Thanks for meeting me.\nPete: Sure. But I don’t have lots of time, Anna. I’m busy looking for work.\nAnna: Pete, you can tear these want ads up and throw them away! I have good news!\nPete: Anna, I was working on that crossword puzzle.\nAnna: Oh. Sorry. Sorry. Pete, forget about the crossword puzzle. I have a job offer for you!\nPete: I''m listening.\nAnna: My boss wants me to team up with someone to host a talk show. But the person must be different from me. So, I thought of you.\nPete: Different from you? What do you mean?\nAnna: I''m sorry, Pete, I don''t have time right now. Here''s my boss''s address. Your interview is tomorrow morning at 10 am.\nPete: But what do you mean “different”?\nAnna: Just be yourself, Pete. Just be yourself.”","evidenceParagraphIds":["p3"],"noEvidenceReason":""},{"slotId":"q-heading-1","optionId":"o-head-1","value":null,"acceptedAnswers":[],"explanationVi":"“Ready for a new assignment” tóm tắt mục đích chính của đoạn A, thay vì chỉ nêu một chi tiết nhỏ. Căn cứ: “Anna: Ms. Weaver is giving new assignments out. I am ready to take on anything she gives me. Well, except reporting traffic from a helicopter. Wish me luck.”","explanationEn":"“Ready for a new assignment” summarises the main purpose of paragraph A, rather than a minor detail. Evidence: “Anna: Ms. Weaver is giving new assignments out. I am ready to take on anything she gives me. Well, except reporting traffic from a helicopter. Wish me luck.”","evidenceParagraphIds":["p1"],"noEvidenceReason":""},{"slotId":"q-heading-3","optionId":"o-head-3","value":null,"acceptedAnswers":[],"explanationVi":"“Anna offers Pete an interview” tóm tắt mục đích chính của đoạn C, thay vì chỉ nêu một chi tiết nhỏ. Căn cứ: “Mimi: Excuse me. Are you using this chair?\nPete: Yes.\nAnna: Pete, hi! Thanks for meeting me.\nPete: Sure. But I don’t have lots of time, Anna. I’m busy looking for work.\nAnna: Pete, you can tear these want ads up and throw them away! I have good news!\nPete: Anna, I was working on that crossword puzzle.\nAnna: Oh. Sorry. Sorry. Pete, forget about the crossword puzzle. I have a job offer for you!\nPete: I''m listening.\nAnna: My boss wants me to team up with someone to host a talk show. But the person must be different from me. So, I thought of you.\nPete: Different from you? What do you mean?\nAnna: I''m sorry, Pete, I don''t have time right now. Here''s my boss''s address. Your interview is tomorrow morning at 10 am.\nPete: But what do you mean “different”?\nAnna: Just be yourself, Pete. Just be yourself.”","explanationEn":"“Anna offers Pete an interview” summarises the main purpose of paragraph C, rather than a minor detail. Evidence: “Mimi: Excuse me. Are you using this chair?\nPete: Yes.\nAnna: Pete, hi! Thanks for meeting me.\nPete: Sure. But I don’t have lots of time, Anna. I’m busy looking for work.\nAnna: Pete, you can tear these want ads up and throw them away! I have good news!\nPete: Anna, I was working on that crossword puzzle.\nAnna: Oh. Sorry. Sorry. Pete, forget about the crossword puzzle. I have a job offer for you!\nPete: I''m listening.\nAnna: My boss wants me to team up with someone to host a talk show. But the person must be different from me. So, I thought of you.\nPete: Different from you? What do you mean?\nAnna: I''m sorry, Pete, I don''t have time right now. Here''s my boss''s address. Your interview is tomorrow morning at 10 am.\nPete: But what do you mean “different”?\nAnna: Just be yourself, Pete. Just be yourself.”","evidenceParagraphIds":["p3"],"noEvidenceReason":""}]',447,8,1,N'EXACT_NORMALIZED_V1',0,N'2026-11-28T10:51:46.6446002');
INSERT [reading].[reading_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[category_id],[metadata_json],[public_content_json],[private_key_json],[word_count],[slot_count],[schema_version],[normalizer_version],[row_revision],[published_at]) VALUES(N'9ead0001-2026-4028-8000-000000000009',N'9ead0000-2026-4028-8000-000000000009',1,N'PUBLISHED',N'Two Sides of the Same Morning',N'B1',2,N'{"title":"Two Sides of the Same Morning","summaryVi":"So sánh hai lời kể và nhận ra góc nhìn khác nhau về cùng một sự kiện.","summaryEn":"Compare two accounts and recognise different perspectives on the same event.","level":"B1","categoryId":2,"format":"DIALOGUE","suggestedMinutes":18,"provenance":{"sourceName":"VOA Learning English","author":"VOA Learning English","sourceUrl":"https://learningenglish.voanews.com/a/lets-learn-english-level-2-lesson-3/4027340.html","rightsUrl":"https://learningenglish.voanews.com/p/6861.html","license":"VOA original educational text: public domain with attribution under its published reuse policy; no third-party media included.","attribution":"Source: VOA Learning English (learningenglish.voanews.com). Original conversation text; Professor Bot teaching asides and multimedia are omitted. Paragraph grouping and comprehension questions by TNEnglish.","rightsConfirmed":true,"levelBasis":"TNEnglish editorial assessment: B1. Connected dialogue with contrasting viewpoints, reasons and implied meaning. Not an official VOA CEFR rating.","questionAuthor":"TNEnglish editorial preparation, 2026-11-28"}}',N'{"paragraphs":[{"id":"p1","text":"Anna: Today, Pete and I are meeting with a consultant who will help us with our new show. Yesterday, Pete had promised to meet me here at 8:00 am. but he did not come on time."},{"id":"p2","text":"Kelly: You two are late -- exactly 43 minutes late! What happened?\nAnna: He had to get his \"special\" coffee -- SPECIAL coffee!\nPete: She had to feed her birds -- HER birds!\nKelly: Okay, I can see already that you need my help. You can’t both talk at the same time. You have to take turns. Alright, Anna, you go first.\nAnna: Sure. Kelly, see, Pete and I live in the same building. So, we decided to meet at 8:00 a.m. - 8:00 a.m. to come to work together. I had waited 15 minutes when Pete arrived!\nAnna: After Pete had wasted time waiting for coffee, we were late. I left you a message.\nKelly: Hum. I didn’t get that message.\nAnna: Oh. Sorry.\nKelly: Pete?"},{"id":"p3","text":"Pete: Yeah, that’s not why we’re late. This is why we’re late: I had arrived on time at 8:00 a.m. but didn’t see Anna. She was standing behind a tree. I think she was hugging it. I always walk to work. But she said that would take too long and that a scooter would be much faster. It was awful. I hated it. And it added too much time to our commute!\nThen Anna stopped by a pond to feed the birds. She had named them after characters from books and yelled the names out loud … Romeo! Juliet! Sherlock!\nBy the time she had fed all the birds, we were late."},{"id":"p4","text":"Kelly: This is what I think. You two see the same event very differently. Does this happen often with you two?\nPete: Yes.\nAnna: No.\nPete: No.\nAnna: Yes.\nKelly: Okay. This is good. This is good! It’s good to see things differently. I have an idea: we will call the show \"He Said, She Said.\" For every story, you tell a different point of view.\nAnna: That is a great idea, Kelly! Pete, we are different. That’s why I thought of you for this job!\nKelly: I think you two understand perfectly.\nAnna: Let’s get to work!\nKelly: She named the birds? Really?\nPete: Yeah…\n Business people in the U.S. think you should come to a meeting at the exact time. If you are late to a business appointment, you should call and explain why."}],"groups":[{"id":"g-mcq","type":"SINGLE_CHOICE","instructionVi":"Chọn một đáp án đúng nhất theo bài đọc.","instructionEn":"Choose the best answer according to the text.","prompt":"","options":[{"id":"o-mcq-1","text":"Their different perspectives can become the show’s format"},{"id":"o-mcq-2","text":"They always agree about what happened"},{"id":"o-mcq-3","text":"They are never late for meetings"}],"slots":[{"id":"q-mcq","prompt":"Why does Kelly think Anna and Pete can work together?","skill":"INFERENCE","maxWords":null,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-tf","type":"TRUE_FALSE_NOT_GIVEN","instructionVi":"Chọn Đúng nếu phù hợp, Sai nếu trái với bài, hoặc Không có thông tin nếu bài không cho biết.","instructionEn":"Choose True if the statement agrees, False if it contradicts the text, or Not Given if the text does not establish it.","prompt":"","options":[],"slots":[{"id":"q-tf-1","prompt":"Kelly says they are 43 minutes late.","skill":"DETAIL","maxWords":null,"paragraphId":null},{"id":"q-tf-2","prompt":"Pete says the scooter made their commute shorter.","skill":"DETAIL","maxWords":null,"paragraphId":null},{"id":"q-tf-3","prompt":"Kelly travelled to work by train.","skill":"DETAIL","maxWords":null,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-gap","type":"GAP_FILL","instructionVi":"Điền một từ hoặc số theo bài đọc.","instructionEn":"Complete the sentence with one word or a number from the text.","prompt":"Anna stopped by a {{blank:q-gap}} to feed birds.","options":[],"slots":[{"id":"q-gap","prompt":"","skill":"DETAIL","maxWords":1,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-short","type":"SHORT_ANSWER","instructionVi":"Trả lời bằng từ và/hoặc số trong bài, tối đa năm từ. Từ có dấu gạch nối được tính là một từ.","instructionEn":"Answer using words and/or numbers from the text, in no more than five words. A hyphenated word counts as one word.","prompt":"","options":[],"slots":[{"id":"q-short","prompt":"At what time had they agreed to meet?","skill":"DETAIL","maxWords":5,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-headings","type":"MATCHING_HEADINGS","instructionVi":"Chọn tiêu đề phù hợp nhất cho từng đoạn. Có tiêu đề không dùng; mỗi tiêu đề chỉ dùng một lần.","instructionEn":"Choose the best heading for each paragraph. There are extra headings. Use each heading only once.","prompt":"","options":[{"id":"o-head-5","text":"Cancelling a television programme"},{"id":"o-head-4","text":"Turning disagreement into a show"},{"id":"o-head-3","text":"Pete’s account of the journey"},{"id":"o-head-2","text":"Anna’s account of the delay"},{"id":"o-head-1","text":"A plan to meet"}],"slots":[{"id":"q-heading-1","prompt":"","skill":"MAIN_IDEA","maxWords":null,"paragraphId":"p1"},{"id":"q-heading-3","prompt":"","skill":"MAIN_IDEA","maxWords":null,"paragraphId":"p3"}],"allowReuse":false,"wordBank":[]}]}',N'[{"slotId":"q-mcq","optionId":"o-mcq-1","value":null,"acceptedAnswers":[],"explanationVi":"Kelly biến sự khác biệt trong lời kể thành định dạng chương trình: mỗi người trình bày một góc nhìn, chứ không bắt họ luôn đồng ý. Căn cứ: “Kelly: This is what I think. You two see the same event very differently. Does this happen often with you two?\nPete: Yes.\nAnna: No.\nPete: No.\nAnna: Yes.\nKelly: Okay. This is good. This is good! It’s good to see things differently. I have an idea: we will call the show \"He Said, She Said.\" For every story, you tell a different point of view.\nAnna: That is a great idea, Kelly! Pete, we are different. That’s why I thought of you for this job!\nKelly: I think you two understand perfectly.\nAnna: Let’s get to work!\nKelly: She named the birds? Really?\nPete: Yeah…\n Business people in the U.S. think you should come to a meeting at the exact time. If you are late to a business appointment, you should call and explain why.”","explanationEn":"Kelly turns their different accounts into a show format: each presents a different point of view rather than always agreeing. Evidence: “Kelly: This is what I think. You two see the same event very differently. Does this happen often with you two?\nPete: Yes.\nAnna: No.\nPete: No.\nAnna: Yes.\nKelly: Okay. This is good. This is good! It’s good to see things differently. I have an idea: we will call the show \"He Said, She Said.\" For every story, you tell a different point of view.\nAnna: That is a great idea, Kelly! Pete, we are different. That’s why I thought of you for this job!\nKelly: I think you two understand perfectly.\nAnna: Let’s get to work!\nKelly: She named the birds? Really?\nPete: Yeah…\n Business people in the U.S. think you should come to a meeting at the exact time. If you are late to a business appointment, you should call and explain why.”","evidenceParagraphIds":["p4"],"noEvidenceReason":""},{"slotId":"q-tf-1","optionId":null,"value":"TRUE","acceptedAnswers":[],"explanationVi":"Phát biểu này phù hợp với thông tin trong đoạn B. Căn cứ: “Kelly: You two are late -- exactly 43 minutes late! What happened?\nAnna: He had to get his \"special\" coffee -- SPECIAL coffee!\nPete: She had to feed her birds -- HER birds!\nKelly: Okay, I can see already that you need my help. You can’t both talk at the same time. You have to take turns. Alright, Anna, you go first.\nAnna: Sure. Kelly, see, Pete and I live in the same building. So, we decided to meet at 8:00 a.m. - 8:00 a.m. to come to work together. I had waited 15 minutes when Pete arrived!\nAnna: After Pete had wasted time waiting for coffee, we were late. I left you a message.\nKelly: Hum. I didn’t get that message.\nAnna: Oh. Sorry.\nKelly: Pete?”","explanationEn":"This statement agrees with paragraph B. Evidence: “Kelly: You two are late -- exactly 43 minutes late! What happened?\nAnna: He had to get his \"special\" coffee -- SPECIAL coffee!\nPete: She had to feed her birds -- HER birds!\nKelly: Okay, I can see already that you need my help. You can’t both talk at the same time. You have to take turns. Alright, Anna, you go first.\nAnna: Sure. Kelly, see, Pete and I live in the same building. So, we decided to meet at 8:00 a.m. - 8:00 a.m. to come to work together. I had waited 15 minutes when Pete arrived!\nAnna: After Pete had wasted time waiting for coffee, we were late. I left you a message.\nKelly: Hum. I didn’t get that message.\nAnna: Oh. Sorry.\nKelly: Pete?”","evidenceParagraphIds":["p2"],"noEvidenceReason":""},{"slotId":"q-tf-2","optionId":null,"value":"FALSE","acceptedAnswers":[],"explanationVi":"Theo Pete, xe scooter làm hành trình mất thêm thời gian. Câu nói về rút ngắn hành trình trái với lời kể của anh. Căn cứ: “Pete: Yeah, that’s not why we’re late. This is why we’re late: I had arrived on time at 8:00 a.m. but didn’t see Anna. She was standing behind a tree. I think she was hugging it. I always walk to work. But she said that would take too long and that a scooter would be much faster. It was awful. I hated it. And it added too much time to our commute!\nThen Anna stopped by a pond to feed the birds. She had named them after characters from books and yelled the names out loud … Romeo! Juliet! Sherlock!\nBy the time she had fed all the birds, we were late.”","explanationEn":"According to Pete, the scooter added time to the commute; the statement about a shorter journey contradicts his account. Evidence: “Pete: Yeah, that’s not why we’re late. This is why we’re late: I had arrived on time at 8:00 a.m. but didn’t see Anna. She was standing behind a tree. I think she was hugging it. I always walk to work. But she said that would take too long and that a scooter would be much faster. It was awful. I hated it. And it added too much time to our commute!\nThen Anna stopped by a pond to feed the birds. She had named them after characters from books and yelled the names out loud … Romeo! Juliet! Sherlock!\nBy the time she had fed all the birds, we were late.”","evidenceParagraphIds":["p3"],"noEvidenceReason":""},{"slotId":"q-tf-3","optionId":null,"value":"NOT_GIVEN","acceptedAnswers":[],"explanationVi":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “Kelly travelled to work by train.”.","explanationEn":"The text does not provide enough information to confirm or contradict this detail.","evidenceParagraphIds":[],"noEvidenceReason":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “Kelly travelled to work by train.”."},{"slotId":"q-gap","optionId":null,"value":null,"acceptedAnswers":["pond"],"explanationVi":"Từ/số cần điền là “pond”, theo thông tin ở đoạn C. Căn cứ: “Pete: Yeah, that’s not why we’re late. This is why we’re late: I had arrived on time at 8:00 a.m. but didn’t see Anna. She was standing behind a tree. I think she was hugging it. I always walk to work. But she said that would take too long and that a scooter would be much faster. It was awful. I hated it. And it added too much time to our commute!\nThen Anna stopped by a pond to feed the birds. She had named them after characters from books and yelled the names out loud … Romeo! Juliet! Sherlock!\nBy the time she had fed all the birds, we were late.”","explanationEn":"The missing word or number is “pond”, as stated in paragraph C. Evidence: “Pete: Yeah, that’s not why we’re late. This is why we’re late: I had arrived on time at 8:00 a.m. but didn’t see Anna. She was standing behind a tree. I think she was hugging it. I always walk to work. But she said that would take too long and that a scooter would be much faster. It was awful. I hated it. And it added too much time to our commute!\nThen Anna stopped by a pond to feed the birds. She had named them after characters from books and yelled the names out loud … Romeo! Juliet! Sherlock!\nBy the time she had fed all the birds, we were late.”","evidenceParagraphIds":["p3"],"noEvidenceReason":""},{"slotId":"q-short","optionId":null,"value":null,"acceptedAnswers":["8 am","8 a.m.","8am","8:00 am","8:00 a.m.","eight am","eight a.m."],"explanationVi":"Câu trả lời là “8 am”. Đoạn A cung cấp trực tiếp chi tiết này. Căn cứ: “Anna: Today, Pete and I are meeting with a consultant who will help us with our new show. Yesterday, Pete had promised to meet me here at 8:00 am. but he did not come on time.”","explanationEn":"The answer is “8 am”. Paragraph A directly supplies this detail. Evidence: “Anna: Today, Pete and I are meeting with a consultant who will help us with our new show. Yesterday, Pete had promised to meet me here at 8:00 am. but he did not come on time.”","evidenceParagraphIds":["p1"],"noEvidenceReason":""},{"slotId":"q-heading-1","optionId":"o-head-1","value":null,"acceptedAnswers":[],"explanationVi":"“A plan to meet” tóm tắt mục đích chính của đoạn A, thay vì chỉ nêu một chi tiết nhỏ. Căn cứ: “Anna: Today, Pete and I are meeting with a consultant who will help us with our new show. Yesterday, Pete had promised to meet me here at 8:00 am. but he did not come on time.”","explanationEn":"“A plan to meet” summarises the main purpose of paragraph A, rather than a minor detail. Evidence: “Anna: Today, Pete and I are meeting with a consultant who will help us with our new show. Yesterday, Pete had promised to meet me here at 8:00 am. but he did not come on time.”","evidenceParagraphIds":["p1"],"noEvidenceReason":""},{"slotId":"q-heading-3","optionId":"o-head-3","value":null,"acceptedAnswers":[],"explanationVi":"“Pete’s account of the journey” tóm tắt mục đích chính của đoạn C, thay vì chỉ nêu một chi tiết nhỏ. Căn cứ: “Pete: Yeah, that’s not why we’re late. This is why we’re late: I had arrived on time at 8:00 a.m. but didn’t see Anna. She was standing behind a tree. I think she was hugging it. I always walk to work. But she said that would take too long and that a scooter would be much faster. It was awful. I hated it. And it added too much time to our commute!\nThen Anna stopped by a pond to feed the birds. She had named them after characters from books and yelled the names out loud … Romeo! Juliet! Sherlock!\nBy the time she had fed all the birds, we were late.”","explanationEn":"“Pete’s account of the journey” summarises the main purpose of paragraph C, rather than a minor detail. Evidence: “Pete: Yeah, that’s not why we’re late. This is why we’re late: I had arrived on time at 8:00 a.m. but didn’t see Anna. She was standing behind a tree. I think she was hugging it. I always walk to work. But she said that would take too long and that a scooter would be much faster. It was awful. I hated it. And it added too much time to our commute!\nThen Anna stopped by a pond to feed the birds. She had named them after characters from books and yelled the names out loud … Romeo! Juliet! Sherlock!\nBy the time she had fed all the birds, we were late.”","evidenceParagraphIds":["p3"],"noEvidenceReason":""}]',411,8,1,N'EXACT_NORMALIZED_V1',0,N'2026-11-28T10:51:57.8331665');
INSERT [reading].[reading_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[category_id],[metadata_json],[public_content_json],[private_key_json],[word_count],[slot_count],[schema_version],[normalizer_version],[row_revision],[published_at]) VALUES(N'9ead0001-2026-4028-8000-000000000010',N'9ead0000-2026-4028-8000-000000000010',1,N'PUBLISHED',N'Are Circus Performers Artists?',N'B1',3,N'{"title":"Are Circus Performers Artists?","summaryVi":"Theo dõi lập luận, phản biện và sự thay đổi quan điểm trong một cuộc tranh luận về xiếc.","summaryEn":"Follow reasons, counterarguments and a changing opinion in a debate about circus.","level":"B1","categoryId":3,"format":"DIALOGUE","suggestedMinutes":18,"provenance":{"sourceName":"VOA Learning English","author":"VOA Learning English","sourceUrl":"https://learningenglish.voanews.com/a/lets-learn-english-level-2-lesson-4-run-away-with-the-circus/4034187.html","rightsUrl":"https://learningenglish.voanews.com/p/6861.html","license":"VOA original educational text: public domain with attribution under its published reuse policy; no third-party media included.","attribution":"Source: VOA Learning English (learningenglish.voanews.com). Original conversation text; Professor Bot teaching asides and multimedia are omitted. Paragraph grouping and comprehension questions by TNEnglish.","rightsConfirmed":true,"levelBasis":"TNEnglish editorial assessment: B1. Connected dialogue with contrasting viewpoints, reasons and implied meaning. Not an official VOA CEFR rating.","questionAuthor":"TNEnglish editorial preparation, 2026-11-28"}}',N'{"paragraphs":[{"id":"p1","text":"Anna: Hello, I’m Anna …\nPete: … and I’m Pete. Welcome to “He Said,\nAnna: … She Said”!\nPete: Because there are always two sides …\nAnna: to every story!\nAnna: Today’s show is about Circus Arts!\nPete: Circus? That’s not an art form.\nAnna: Yes, it is.\nPete: No, it isn''t.\nAnna: Yes, it is.\nPete: No, it isn''t.\nAnna: Yes, it is!\nPete: No, it isn''t.\nAnna: Yes, it is!\nPete: No, it isn''t.\nAnna: Yes, it is!"},{"id":"p2","text":"Anna: Today, let’s run away with the circus!\nRecently, I went to a circus festival. There was a huge circus tent. And many different circus performers. It was a celebration of circus arts!\nPete: That looks fun, Anna. But I don’t think circus performers are artists. I think they’re athletes with interesting skills … and costumes.\nAnna: Hmm, that is a very interesting point of view, Pete. And I completely disagree.\nPete: Anna, Michelangelo was an artist. Rembrandt was an artist. People who swing from ropes are not artists. I know it’s not easy to swing from a bar and catch someone by the hands. You have to be very athletic to do that.\nAnna: That’s a good point, Pete. They are athletic. But they are called trapeze artists. Trapeze … ARTISTS.\nPete: I hear what you’re saying, Anna. I do. But where is the art? Look at these guys. They’re jugglers.\nAnna: Yes, they are skilled in the art of juggling.\nPete: They have a special skill. But are they artists?\nAnna: Yes!\nPete: No!\nPete: They''re just throwing things back and forth.\nAnna: Kind of like you and me, Pete. We’re going back and forth on this issue.\nPete: I don’t think we’ll ever agree on this one.\nAnna: No, but we can agree that these young people are amazing.\nPete: Okay, yeah. We can agree on that. But, still, they are very athletic – flipping and throwing each other around.\nAnna: Yes, I agree with you on that point."},{"id":"p3","text":"Pete: Anna? Anna!!\nAnna: Sorry! Sorry! But he’s an artist too. He is telling a story with his sticks and his costume.\nPete: What story? What costume?\nAnna: I see your point, Pete. I really do. But circus performers do more than physical tricks. Look! Look at these amazing performers!\nPete: I will admit -- I like their costumes.\nAnna: You know, Pete. Let’s let the performers speak for themselves."},{"id":"p4","text":"Anna: Kate and Piper tell stories while hanging upside down on a ring!\nPete: Was it hard to interview them upside down?\nAnna: I interviewed them right side up, Pete. Kate says circus performing may be athletic but it’s not competitive. With most sports, you compete.\nKate: It’s an art form because like, other sports are competing. This is simply performing and having fun.\nPete: Okay, Kate made a really good point. In athletics, there is a lot of competition. But still …\nAnna: Here’s Piper, Pete. Please pay attention, Pete.\nPete: But, I -\nAnna: Shh."},{"id":"p5","text":"Piper: Well, when you’re up in the air doing circus you have to perform. And so, we learn to embody characters, and to move fluidly and gracefully … in artistic ways.\nAnna: And that …is why they are artists!\nPete: You’re right, Anna. Oh, you’re right. It’s just so beautiful.\nAnna: I know. I know, Pete."}],"groups":[{"id":"g-mcq","type":"SINGLE_CHOICE","instructionVi":"Chọn một đáp án đúng nhất theo bài đọc.","instructionEn":"Choose the best answer according to the text.","prompt":"","options":[{"id":"o-mcq-2","text":"Anna refuses to let him watch"},{"id":"o-mcq-3","text":"He learns that all performers compete for medals"},{"id":"o-mcq-1","text":"The performers explain its expressive qualities"}],"slots":[{"id":"q-mcq","prompt":"What finally helps Pete accept circus as an art form?","skill":"INFERENCE","maxWords":null,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-tf","type":"TRUE_FALSE_NOT_GIVEN","instructionVi":"Chọn Đúng nếu phù hợp, Sai nếu trái với bài, hoặc Không có thông tin nếu bài không cho biết.","instructionEn":"Choose True if the statement agrees, False if it contradicts the text, or Not Given if the text does not establish it.","prompt":"","options":[],"slots":[{"id":"q-tf-2","prompt":"Kate says circus is mainly about competing.","skill":"DETAIL","maxWords":null,"paragraphId":null},{"id":"q-tf-3","prompt":"Piper has won an international competition.","skill":"DETAIL","maxWords":null,"paragraphId":null},{"id":"q-tf-1","prompt":"Anna agrees that circus performers are athletic.","skill":"DETAIL","maxWords":null,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-gap","type":"GAP_FILL","instructionVi":"Điền một từ hoặc số theo bài đọc.","instructionEn":"Complete the sentence with one word or a number from the text.","prompt":"Kate says circus is performing and having {{blank:q-gap}}.","options":[],"slots":[{"id":"q-gap","prompt":"","skill":"DETAIL","maxWords":1,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-short","type":"SHORT_ANSWER","instructionVi":"Trả lời bằng từ và/hoặc số trong bài, tối đa năm từ. Từ có dấu gạch nối được tính là một từ.","instructionEn":"Answer using words and/or numbers from the text, in no more than five words. A hyphenated word counts as one word.","prompt":"","options":[],"slots":[{"id":"q-short","prompt":"What do performers learn to embody, according to Piper?","skill":"DETAIL","maxWords":5,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-headings","type":"MATCHING_HEADINGS","instructionVi":"Chọn tiêu đề phù hợp nhất cho từng đoạn. Có tiêu đề không dùng; mỗi tiêu đề chỉ dùng một lần.","instructionEn":"Choose the best heading for each paragraph. There are extra headings. Use each heading only once.","prompt":"","options":[{"id":"o-head-6","text":"Planning a sports competition"},{"id":"o-head-5","text":"Movement that expresses a character"},{"id":"o-head-4","text":"Why performance differs from sport"},{"id":"o-head-3","text":"Letting performers speak"},{"id":"o-head-2","text":"Athletic skill or artistic expression?"},{"id":"o-head-1","text":"Opening disagreement"}],"slots":[{"id":"q-heading-1","prompt":"","skill":"MAIN_IDEA","maxWords":null,"paragraphId":"p1"},{"id":"q-heading-3","prompt":"","skill":"MAIN_IDEA","maxWords":null,"paragraphId":"p3"}],"allowReuse":false,"wordBank":[]}]}',N'[{"slotId":"q-mcq","optionId":"o-mcq-1","value":null,"acceptedAnswers":[],"explanationVi":"Kate phân biệt biểu diễn với thi đấu; Piper bổ sung việc hóa thân nhân vật và chuyển động nghệ thuật. Sau đó Pete đồng ý đây là nghệ thuật. Căn cứ: “Piper: Well, when you’re up in the air doing circus you have to perform. And so, we learn to embody characters, and to move fluidly and gracefully … in artistic ways.\nAnna: And that …is why they are artists!\nPete: You’re right, Anna. Oh, you’re right. It’s just so beautiful.\nAnna: I know. I know, Pete.”","explanationEn":"Kate distinguishes performance from competition; Piper adds character and artistic movement. Pete then agrees it is art. Evidence: “Piper: Well, when you’re up in the air doing circus you have to perform. And so, we learn to embody characters, and to move fluidly and gracefully … in artistic ways.\nAnna: And that …is why they are artists!\nPete: You’re right, Anna. Oh, you’re right. It’s just so beautiful.\nAnna: I know. I know, Pete.”","evidenceParagraphIds":["p5"],"noEvidenceReason":""},{"slotId":"q-tf-1","optionId":null,"value":"TRUE","acceptedAnswers":[],"explanationVi":"Phát biểu này phù hợp với thông tin trong đoạn B. Căn cứ: “Anna: Today, let’s run away with the circus!\nRecently, I went to a circus festival. There was a huge circus tent. And many different circus performers. It was a celebration of circus arts!\nPete: That looks fun, Anna. But I don’t think circus performers are artists. I think they’re athletes with interesting skills … and costumes.\nAnna: Hmm, that is a very interesting point of view, Pete. And I completely disagree.\nPete: Anna, Michelangelo was an artist. Rembrandt was an artist. People who swing from ropes are not artists. I know it’s not easy to swing from a bar and catch someone by the hands. You have to be very athletic to do that.\nAnna: That’s a good point, Pete. They are athletic. But they are called trapeze artists. Trapeze … ARTISTS.\nPete: I hear what you’re saying, Anna. I do. But where is the art? Look at these guys. They’re jugglers.\nAnna: Yes, they are skilled in the art of juggling.\nPete: They have a special skill. But are they artists?\nAnna: Yes!\nPete: No!\nPete: They''re just throwing things back and forth.\nAnna: Kind of like you and me, Pete. We’re going back and forth on this issue.\nPete: I don’t think we’ll ever agree on this one.\nAnna: No, but we can agree that these young people are amazing.\nPete: Okay, yeah. We can agree on that. But, still, they are very athletic – flipping and throwing each other around.\nAnna: Yes, I agree with you on that point.”","explanationEn":"This statement agrees with paragraph B. Evidence: “Anna: Today, let’s run away with the circus!\nRecently, I went to a circus festival. There was a huge circus tent. And many different circus performers. It was a celebration of circus arts!\nPete: That looks fun, Anna. But I don’t think circus performers are artists. I think they’re athletes with interesting skills … and costumes.\nAnna: Hmm, that is a very interesting point of view, Pete. And I completely disagree.\nPete: Anna, Michelangelo was an artist. Rembrandt was an artist. People who swing from ropes are not artists. I know it’s not easy to swing from a bar and catch someone by the hands. You have to be very athletic to do that.\nAnna: That’s a good point, Pete. They are athletic. But they are called trapeze artists. Trapeze … ARTISTS.\nPete: I hear what you’re saying, Anna. I do. But where is the art? Look at these guys. They’re jugglers.\nAnna: Yes, they are skilled in the art of juggling.\nPete: They have a special skill. But are they artists?\nAnna: Yes!\nPete: No!\nPete: They''re just throwing things back and forth.\nAnna: Kind of like you and me, Pete. We’re going back and forth on this issue.\nPete: I don’t think we’ll ever agree on this one.\nAnna: No, but we can agree that these young people are amazing.\nPete: Okay, yeah. We can agree on that. But, still, they are very athletic – flipping and throwing each other around.\nAnna: Yes, I agree with you on that point.”","evidenceParagraphIds":["p2"],"noEvidenceReason":""},{"slotId":"q-tf-2","optionId":null,"value":"FALSE","acceptedAnswers":[],"explanationVi":"Kate nói đây chỉ là biểu diễn và vui chơi, khác các môn thể thao có tính thi đấu. Căn cứ: “Anna: Kate and Piper tell stories while hanging upside down on a ring!\nPete: Was it hard to interview them upside down?\nAnna: I interviewed them right side up, Pete. Kate says circus performing may be athletic but it’s not competitive. With most sports, you compete.\nKate: It’s an art form because like, other sports are competing. This is simply performing and having fun.\nPete: Okay, Kate made a really good point. In athletics, there is a lot of competition. But still …\nAnna: Here’s Piper, Pete. Please pay attention, Pete.\nPete: But, I -\nAnna: Shh.”","explanationEn":"Kate says it is performing and having fun, unlike competitive sports. Evidence: “Anna: Kate and Piper tell stories while hanging upside down on a ring!\nPete: Was it hard to interview them upside down?\nAnna: I interviewed them right side up, Pete. Kate says circus performing may be athletic but it’s not competitive. With most sports, you compete.\nKate: It’s an art form because like, other sports are competing. This is simply performing and having fun.\nPete: Okay, Kate made a really good point. In athletics, there is a lot of competition. But still …\nAnna: Here’s Piper, Pete. Please pay attention, Pete.\nPete: But, I -\nAnna: Shh.”","evidenceParagraphIds":["p4"],"noEvidenceReason":""},{"slotId":"q-tf-3","optionId":null,"value":"NOT_GIVEN","acceptedAnswers":[],"explanationVi":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “Piper has won an international competition.”.","explanationEn":"The text does not provide enough information to confirm or contradict this detail.","evidenceParagraphIds":[],"noEvidenceReason":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “Piper has won an international competition.”."},{"slotId":"q-gap","optionId":null,"value":null,"acceptedAnswers":["fun"],"explanationVi":"Từ/số cần điền là “fun”, theo thông tin ở đoạn D. Căn cứ: “Anna: Kate and Piper tell stories while hanging upside down on a ring!\nPete: Was it hard to interview them upside down?\nAnna: I interviewed them right side up, Pete. Kate says circus performing may be athletic but it’s not competitive. With most sports, you compete.\nKate: It’s an art form because like, other sports are competing. This is simply performing and having fun.\nPete: Okay, Kate made a really good point. In athletics, there is a lot of competition. But still …\nAnna: Here’s Piper, Pete. Please pay attention, Pete.\nPete: But, I -\nAnna: Shh.”","explanationEn":"The missing word or number is “fun”, as stated in paragraph D. Evidence: “Anna: Kate and Piper tell stories while hanging upside down on a ring!\nPete: Was it hard to interview them upside down?\nAnna: I interviewed them right side up, Pete. Kate says circus performing may be athletic but it’s not competitive. With most sports, you compete.\nKate: It’s an art form because like, other sports are competing. This is simply performing and having fun.\nPete: Okay, Kate made a really good point. In athletics, there is a lot of competition. But still …\nAnna: Here’s Piper, Pete. Please pay attention, Pete.\nPete: But, I -\nAnna: Shh.”","evidenceParagraphIds":["p4"],"noEvidenceReason":""},{"slotId":"q-short","optionId":null,"value":null,"acceptedAnswers":["characters"],"explanationVi":"Câu trả lời là “characters”. Đoạn E cung cấp trực tiếp chi tiết này. Căn cứ: “Piper: Well, when you’re up in the air doing circus you have to perform. And so, we learn to embody characters, and to move fluidly and gracefully … in artistic ways.\nAnna: And that …is why they are artists!\nPete: You’re right, Anna. Oh, you’re right. It’s just so beautiful.\nAnna: I know. I know, Pete.”","explanationEn":"The answer is “characters”. Paragraph E directly supplies this detail. Evidence: “Piper: Well, when you’re up in the air doing circus you have to perform. And so, we learn to embody characters, and to move fluidly and gracefully … in artistic ways.\nAnna: And that …is why they are artists!\nPete: You’re right, Anna. Oh, you’re right. It’s just so beautiful.\nAnna: I know. I know, Pete.”","evidenceParagraphIds":["p5"],"noEvidenceReason":""},{"slotId":"q-heading-1","optionId":"o-head-1","value":null,"acceptedAnswers":[],"explanationVi":"“Opening disagreement” tóm tắt mục đích chính của đoạn A, thay vì chỉ nêu một chi tiết nhỏ. Căn cứ: “Anna: Hello, I’m Anna …\nPete: … and I’m Pete. Welcome to “He Said,\nAnna: … She Said”!\nPete: Because there are always two sides …\nAnna: to every story!\nAnna: Today’s show is about Circus Arts!\nPete: Circus? That’s not an art form.\nAnna: Yes, it is.\nPete: No, it isn''t.\nAnna: Yes, it is.\nPete: No, it isn''t.\nAnna: Yes, it is!\nPete: No, it isn''t.\nAnna: Yes, it is!\nPete: No, it isn''t.\nAnna: Yes, it is!”","explanationEn":"“Opening disagreement” summarises the main purpose of paragraph A, rather than a minor detail. Evidence: “Anna: Hello, I’m Anna …\nPete: … and I’m Pete. Welcome to “He Said,\nAnna: … She Said”!\nPete: Because there are always two sides …\nAnna: to every story!\nAnna: Today’s show is about Circus Arts!\nPete: Circus? That’s not an art form.\nAnna: Yes, it is.\nPete: No, it isn''t.\nAnna: Yes, it is.\nPete: No, it isn''t.\nAnna: Yes, it is!\nPete: No, it isn''t.\nAnna: Yes, it is!\nPete: No, it isn''t.\nAnna: Yes, it is!”","evidenceParagraphIds":["p1"],"noEvidenceReason":""},{"slotId":"q-heading-3","optionId":"o-head-3","value":null,"acceptedAnswers":[],"explanationVi":"“Letting performers speak” tóm tắt mục đích chính của đoạn C, thay vì chỉ nêu một chi tiết nhỏ. Căn cứ: “Pete: Anna? Anna!!\nAnna: Sorry! Sorry! But he’s an artist too. He is telling a story with his sticks and his costume.\nPete: What story? What costume?\nAnna: I see your point, Pete. I really do. But circus performers do more than physical tricks. Look! Look at these amazing performers!\nPete: I will admit -- I like their costumes.\nAnna: You know, Pete. Let’s let the performers speak for themselves.”","explanationEn":"“Letting performers speak” summarises the main purpose of paragraph C, rather than a minor detail. Evidence: “Pete: Anna? Anna!!\nAnna: Sorry! Sorry! But he’s an artist too. He is telling a story with his sticks and his costume.\nPete: What story? What costume?\nAnna: I see your point, Pete. I really do. But circus performers do more than physical tricks. Look! Look at these amazing performers!\nPete: I will admit -- I like their costumes.\nAnna: You know, Pete. Let’s let the performers speak for themselves.”","evidenceParagraphIds":["p3"],"noEvidenceReason":""}]',555,8,1,N'EXACT_NORMALIZED_V1',0,N'2026-11-28T10:52:17.5683789');
INSERT [reading].[reading_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[category_id],[metadata_json],[public_content_json],[private_key_json],[word_count],[slot_count],[schema_version],[normalizer_version],[row_revision],[published_at]) VALUES(N'9ead0001-2026-4028-8000-000000000012',N'9ead0000-2026-4028-8000-000000000012',1,N'PUBLISHED',N'National Parks: Protection and Public Enjoyment',N'B2',4,N'{"title":"National Parks: Protection and Public Enjoyment","summaryVi":"Đọc bài phóng sự lưu trữ năm 2009, phân tích hai nhiệm vụ của công viên và các đánh đổi quản lý.","summaryEn":"Read a 2009 archive report and analyse the competing duties of protecting parks and welcoming visitors.","level":"B2","categoryId":4,"format":"ARTICLE","suggestedMinutes":25,"provenance":{"sourceName":"VOA Learning English","author":"Nancy Steinbach; produced by Caty Weaver","sourceUrl":"https://learningenglish.voanews.com/a/a-23-2009-09-27-voa1-83141112/112403.html","rightsUrl":"https://learningenglish.voanews.com/p/6861.html","license":"VOA original educational text: public domain with attribution under its published reuse policy; no third-party media included.","attribution":"Source: VOA Learning English (learningenglish.voanews.com). Archive report (2009); all dates and statistics refer to the original publication, not current conditions. Paragraph grouping and comprehension questions by TNEnglish.","rightsConfirmed":true,"levelBasis":"TNEnglish editorial assessment: B2. Extended authentic report; evaluation of argument, qualifications, cause and supporting evidence. Not an official VOA CEFR rating.","questionAuthor":"TNEnglish editorial preparation, 2026-11-28"}}',N'{"paragraphs":[{"id":"p1","text":"The United States established its first national park in eighteen seventy-two. Yellowstone, in the western state of Wyoming, was not only the first national park in America. It was the first in the world.\n\nSince then, about one hundred nations have followed that example. They have established over one hundred thousand national parks and protected areas, for the enjoyment of people today and for generations to come."},{"id":"p2","text":"Last year, almost two hundred seventy-five million people visited the national park system in the United States. Visitors can hike in the woods. Climb mountains. Photograph animals. Explore Civil War battlefields. Go swimming or river-rafting. Ride horses. Or just enjoy a day outdoors with the beauty of nature.\n\nThe places under the care of the National Park Service are not all refuges of peace and quiet, however. Some are historic sites in the middle of busy cities.\n\nThe National Park Service manages a total of three hundred ninety-one \"units,\" as it calls them. These include national parks, historical sites, monuments, buildings and battlefields. They also include recreation areas, seashores, rivers, trails and parkways. Almost thirty-four million hectares of land in all.\n\nRules differ from place to place. For example, activities like hunting are not permitted in national parks. But they may be permitted in areas established as national preserves, recreation areas, seashores or lakeshores."},{"id":"p3","text":"The National Park Service was created in nineteen sixteen. President Woodrow Wilson signed an act making it part of the Interior Department.\n\nThe act said the purpose was to \"conserve the scenery and the natural and historic objects and the wild life therein and to provide for the enjoyment of the same in such manner and by such means as will leave them unimpaired for the enjoyment of future generations.\"\n\nCongress has the power to establish national parks and other protected areas. But a law called the Antiquities Act gives presidents the power to declare national monuments.\n\nAn early champion of the national parks was Theodore Roosevelt. He was president at the start of the twentieth century. He was also a distant relation of Franklin Roosevelt, who became president later.\n\nTeddy Roosevelt was a hunter and outdoorsman. As president he signed legislation that established five national parks. And in nineteen hundred and six he signed the Antiquities Act.\n\nIt gave presidents the power to declare federally owned landmarks, structures and \"other objects of historic or scientific interest\" as national monuments. Teddy Roosevelt himself declared eighteen national monuments. Many of the monuments declared by presidents have been named national parks or given other titles by Congress."},{"id":"p4","text":"The National Park Service has two main jobs. One is to protect the national parks. The other is to help visitors enjoy them. Sometimes these two jobs may seem to conflict. For example, large numbers of visitors can mean large numbers of vehicles that cause pollution and road damage.\n\nSpokesman Jeffrey Olson says the Park Service is taking steps to reduce environmental damage. He points out that some parks operate bus systems so visitors do not drive through protected areas.\n\nThis also results in a better visitor experience, he says. People do not have to worry about their vehicles. And those who would have been driving can look at the scenery instead of the road.\n\nBut the Park Service does not have control over everything. Jeffrey Olson says climate change is changing the landscape. For example, he says glaciers are melting in Alaska as a result of higher temperatures. And animals that normally live in some national parks have had to search elsewhere for food.\n\nPlants, too, are affected. Some areas of Joshua Tree National Park in California, for example, can no longer support the trees that the park is named for.\n\nJeffrey Olson says experts do not know what will take the place of the plants and animals that are lost, or how wildlife will survive in a changed environment."},{"id":"p5","text":"For the Park Service, another problem has been money. But Congress has put more into the budget of the national park system in the past three years. That has made it possible for the Park Service to hire three thousand seasonal workers. And Jeffrey Olson says federal stimulus money this year has made it possible to fix roads and complete maintenance projects.\n\nMoney also comes from the National Park Foundation. Congress established the foundation in nineteen sixty-seven to raise private support for the park system.\n\nSome national parks charge visitors a small entrance fee, from five dollars to twenty-five dollars a car. Each entrance fee is good for seven days. Eighty percent of the money stays with the park. Twenty percent is put into a shared fund for use throughout the park system.\n\nThe first park to charge a visitor fee was Mount Rainier in the northwestern state of Washington in nineteen hundred and eight. It was also the first park where visitors could enter with their cars."},{"id":"p6","text":"Today the United States has fifty-eight national parks.\n\nCelebrating its one hundredth anniversary this year is Zion National Park, in the western state of Utah. It was established as Mukuntuweap National Monument by President William Taft.\n\nZion National Park has desert canyons and huge freestanding arches of red, pink and white rock. It also has a river, forests and other environments.\n\nZion is the eighth most visited national park. Almost three million people visited the park last year. Buses take visitors to areas where they can go on paths into the wilderness.\n\nOne easy hike takes visitors two kilometers to a clear pool of water and waterfalls. A more difficult hike is eight kilometers long and not for those afraid of heights. It ends at the top of a rock high above Zion Canyon.\n\nOne of the largest mountains in the park is called the Sentinel. Three mountains standing next to each other are called the Three Patriarchs -- Abraham, Isaac and Jacob. A visiting Christian minister gave the mountains these biblical names in nineteen sixteen."},{"id":"p7","text":"The Great Smoky Mountains National Park is celebrating its seventy-fifth anniversary this year. The park is located in areas of two southeastern states, Tennessee and North Carolina. The Great Smoky Mountains National Park is America''s most visited national park. More than nine million people went there last year.\n\nThe Great Smoky Mountains are part of the Blue Ridge and southern Appalachian mountains. A blue-gray haze from natural and now manmade sources hangs over them like smoke.\n\nThe park has more than one thousand kilometers of trails. Visitors can camp, fish, ride bicycles or drive through the park. There are more than one thousand six hundred kinds of flowering plants. The Park Service says the park has more kinds of flowering plants than any other national park in North America.\n\nIt also has animals including deer, elk and more than one thousand five hundred bears.\n\nThe Great Smoky Mountains National Park was created by local citizens who wanted to protect the area. But they needed money to buy the land from farmers and other owners. The money came from the legislatures of Tennessee and North Carolina. It also came from individuals and groups including the Laura Spellman Rockefeller Foundation.\n\nIn nineteen thirty-four, Tennessee and North Carolina gave the federal government more than three hundred thousand hectares of land for the park.\n\nThe official dedication did not take place until nineteen forty, when President Franklin Roosevelt spoke at a ceremony in the park. The ceremony took place at the Rockefeller Monument, on the borderline between the two states that provided the land.\n\nEarlier this month, officials rededicated the park at a ceremony held on that same spot. One of the guests was Dolly Parton. The country singer grew up in the Great Smoky Mountains, and wrote a fund-raising CD for the seventy-fifth anniversary. We leave you with Dolly Parton and a song called \"My Mountains, My Home.\""}],"groups":[{"id":"g-mcq","type":"SINGLE_CHOICE","instructionVi":"Chọn một đáp án đúng nhất theo bài đọc.","instructionEn":"Choose the best answer according to the text.","prompt":"","options":[{"id":"o-mcq-1","text":"Allowing public enjoyment without damaging protected places"},{"id":"o-mcq-2","text":"Replacing every natural park with a city monument"},{"id":"o-mcq-3","text":"Making all protected areas follow identical hunting rules"}],"slots":[{"id":"q-mcq","prompt":"Which statement best captures the management challenge described?","skill":"MAIN_IDEA","maxWords":null,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-tf","type":"TRUE_FALSE_NOT_GIVEN","instructionVi":"Chọn Đúng nếu phù hợp, Sai nếu trái với bài, hoặc Không có thông tin nếu bài không cho biết.","instructionEn":"Choose True if the statement agrees, False if it contradicts the text, or Not Given if the text does not establish it.","prompt":"","options":[],"slots":[{"id":"q-tf-1","prompt":"The article says some parks use buses to reduce environmental damage.","skill":"DETAIL","maxWords":null,"paragraphId":null},{"id":"q-tf-2","prompt":"Hunting is permitted in all national parks.","skill":"DETAIL","maxWords":null,"paragraphId":null},{"id":"q-tf-3","prompt":"The new buses are powered only by electricity.","skill":"DETAIL","maxWords":null,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-gap","type":"GAP_FILL","instructionVi":"Điền một từ hoặc số theo bài đọc.","instructionEn":"Complete the sentence with one word or a number from the text.","prompt":"The article says {{blank:q-gap}} percent of entrance-fee money stays with the park.","options":[],"slots":[{"id":"q-gap","prompt":"","skill":"DETAIL","maxWords":1,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-short","type":"SHORT_ANSWER","instructionVi":"Trả lời bằng từ và/hoặc số trong bài, tối đa năm từ. Từ có dấu gạch nối được tính là một từ.","instructionEn":"Answer using words and/or numbers from the text, in no more than five words. A hyphenated word counts as one word.","prompt":"","options":[],"slots":[{"id":"q-short","prompt":"Which law gives presidents the power to declare national monuments?","skill":"DETAIL","maxWords":5,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-headings","type":"MATCHING_HEADINGS","instructionVi":"Chọn tiêu đề phù hợp nhất cho từng đoạn. Có tiêu đề không dùng; mỗi tiêu đề chỉ dùng một lần.","instructionEn":"Choose the best heading for each paragraph. There are extra headings. Use each heading only once.","prompt":"","options":[{"id":"o-head-8","text":"A guide to city transport"},{"id":"o-head-7","text":"Protecting the Great Smoky Mountains"},{"id":"o-head-6","text":"The natural features of Zion"},{"id":"o-head-5","text":"Paying for the national park system"},{"id":"o-head-4","text":"Two duties and environmental pressures"},{"id":"o-head-3","text":"Legal authority and an early champion"},{"id":"o-head-2","text":"Opportunities and rules for visitors"},{"id":"o-head-1","text":"The first national park and a global model"}],"slots":[{"id":"q-heading-1","prompt":"","skill":"MAIN_IDEA","maxWords":null,"paragraphId":"p1"},{"id":"q-heading-3","prompt":"","skill":"MAIN_IDEA","maxWords":null,"paragraphId":"p3"}],"allowReuse":false,"wordBank":[]}]}',N'[{"slotId":"q-mcq","optionId":"o-mcq-1","value":null,"acceptedAnswers":[],"explanationVi":"Bài nêu hai nhiệm vụ có thể xung đột: bảo tồn và giúp khách tham quan tận hưởng công viên. Xe cộ của khách là một ví dụ về đánh đổi đó. Căn cứ: “The National Park Service has two main jobs. One is to protect the national parks. The other is to help visitors enjoy them. Sometimes these two jobs may seem to conflict. For example, large numbers of visitors can mean large numbers of vehicles that cause pollution and road damage.\n\nSpokesman Jeffrey Olson says the Park Service is taking steps to reduce environmental damage. He points out that some parks operate bus systems so visitors do not drive through protected areas.\n\nThis also results in a better visitor experience, he says. People do not have to worry about their vehicles. And those who would have been driving can look at the scenery instead of the road.\n\nBut the Park Service does not have control over everything. Jeffrey Olson says climate change is changing the landscape. For example, he says glaciers are melting in Alaska as a result of higher temperatures. And animals that normally live in some national parks have had to search elsewhere for food.\n\nPlants, too, are affected. Some areas of Joshua Tree National Park in California, for example, can no longer support the trees that the park is named for.\n\nJeffrey Olson says experts do not know what will take the place of the plants and animals that are lost, or how wildlife will survive in a changed environment.”","explanationEn":"The report identifies potentially conflicting duties: conservation and visitor enjoyment. Visitor traffic illustrates this trade-off. Evidence: “The National Park Service has two main jobs. One is to protect the national parks. The other is to help visitors enjoy them. Sometimes these two jobs may seem to conflict. For example, large numbers of visitors can mean large numbers of vehicles that cause pollution and road damage.\n\nSpokesman Jeffrey Olson says the Park Service is taking steps to reduce environmental damage. He points out that some parks operate bus systems so visitors do not drive through protected areas.\n\nThis also results in a better visitor experience, he says. People do not have to worry about their vehicles. And those who would have been driving can look at the scenery instead of the road.\n\nBut the Park Service does not have control over everything. Jeffrey Olson says climate change is changing the landscape. For example, he says glaciers are melting in Alaska as a result of higher temperatures. And animals that normally live in some national parks have had to search elsewhere for food.\n\nPlants, too, are affected. Some areas of Joshua Tree National Park in California, for example, can no longer support the trees that the park is named for.\n\nJeffrey Olson says experts do not know what will take the place of the plants and animals that are lost, or how wildlife will survive in a changed environment.”","evidenceParagraphIds":["p4"],"noEvidenceReason":""},{"slotId":"q-tf-1","optionId":null,"value":"TRUE","acceptedAnswers":[],"explanationVi":"Phát biểu này phù hợp với thông tin trong đoạn D. Căn cứ: “The National Park Service has two main jobs. One is to protect the national parks. The other is to help visitors enjoy them. Sometimes these two jobs may seem to conflict. For example, large numbers of visitors can mean large numbers of vehicles that cause pollution and road damage.\n\nSpokesman Jeffrey Olson says the Park Service is taking steps to reduce environmental damage. He points out that some parks operate bus systems so visitors do not drive through protected areas.\n\nThis also results in a better visitor experience, he says. People do not have to worry about their vehicles. And those who would have been driving can look at the scenery instead of the road.\n\nBut the Park Service does not have control over everything. Jeffrey Olson says climate change is changing the landscape. For example, he says glaciers are melting in Alaska as a result of higher temperatures. And animals that normally live in some national parks have had to search elsewhere for food.\n\nPlants, too, are affected. Some areas of Joshua Tree National Park in California, for example, can no longer support the trees that the park is named for.\n\nJeffrey Olson says experts do not know what will take the place of the plants and animals that are lost, or how wildlife will survive in a changed environment.”","explanationEn":"This statement agrees with paragraph D. Evidence: “The National Park Service has two main jobs. One is to protect the national parks. The other is to help visitors enjoy them. Sometimes these two jobs may seem to conflict. For example, large numbers of visitors can mean large numbers of vehicles that cause pollution and road damage.\n\nSpokesman Jeffrey Olson says the Park Service is taking steps to reduce environmental damage. He points out that some parks operate bus systems so visitors do not drive through protected areas.\n\nThis also results in a better visitor experience, he says. People do not have to worry about their vehicles. And those who would have been driving can look at the scenery instead of the road.\n\nBut the Park Service does not have control over everything. Jeffrey Olson says climate change is changing the landscape. For example, he says glaciers are melting in Alaska as a result of higher temperatures. And animals that normally live in some national parks have had to search elsewhere for food.\n\nPlants, too, are affected. Some areas of Joshua Tree National Park in California, for example, can no longer support the trees that the park is named for.\n\nJeffrey Olson says experts do not know what will take the place of the plants and animals that are lost, or how wildlife will survive in a changed environment.”","evidenceParagraphIds":["p4"],"noEvidenceReason":""},{"slotId":"q-tf-2","optionId":null,"value":"FALSE","acceptedAnswers":[],"explanationVi":"Bài nói săn bắn bị cấm tại national parks; một số loại khu bảo tồn khác có thể cho phép. Không được đánh đồng các loại khu vực. Căn cứ: “Last year, almost two hundred seventy-five million people visited the national park system in the United States. Visitors can hike in the woods. Climb mountains. Photograph animals. Explore Civil War battlefields. Go swimming or river-rafting. Ride horses. Or just enjoy a day outdoors with the beauty of nature.\n\nThe places under the care of the National Park Service are not all refuges of peace and quiet, however. Some are historic sites in the middle of busy cities.\n\nThe National Park Service manages a total of three hundred ninety-one \"units,\" as it calls them. These include national parks, historical sites, monuments, buildings and battlefields. They also include recreation areas, seashores, rivers, trails and parkways. Almost thirty-four million hectares of land in all.\n\nRules differ from place to place. For example, activities like hunting are not permitted in national parks. But they may be permitted in areas established as national preserves, recreation areas, seashores or lakeshores.”","explanationEn":"Hunting is prohibited in national parks; some other protected-area categories may allow it. The categories cannot be treated as identical. Evidence: “Last year, almost two hundred seventy-five million people visited the national park system in the United States. Visitors can hike in the woods. Climb mountains. Photograph animals. Explore Civil War battlefields. Go swimming or river-rafting. Ride horses. Or just enjoy a day outdoors with the beauty of nature.\n\nThe places under the care of the National Park Service are not all refuges of peace and quiet, however. Some are historic sites in the middle of busy cities.\n\nThe National Park Service manages a total of three hundred ninety-one \"units,\" as it calls them. These include national parks, historical sites, monuments, buildings and battlefields. They also include recreation areas, seashores, rivers, trails and parkways. Almost thirty-four million hectares of land in all.\n\nRules differ from place to place. For example, activities like hunting are not permitted in national parks. But they may be permitted in areas established as national preserves, recreation areas, seashores or lakeshores.”","evidenceParagraphIds":["p2"],"noEvidenceReason":""},{"slotId":"q-tf-3","optionId":null,"value":"NOT_GIVEN","acceptedAnswers":[],"explanationVi":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “The new buses are powered only by electricity.”.","explanationEn":"The text does not provide enough information to confirm or contradict this detail.","evidenceParagraphIds":[],"noEvidenceReason":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “The new buses are powered only by electricity.”."},{"slotId":"q-gap","optionId":null,"value":null,"acceptedAnswers":["eighty","80"],"explanationVi":"Từ/số cần điền là “Eighty”, theo thông tin ở đoạn E. Căn cứ: “For the Park Service, another problem has been money. But Congress has put more into the budget of the national park system in the past three years. That has made it possible for the Park Service to hire three thousand seasonal workers. And Jeffrey Olson says federal stimulus money this year has made it possible to fix roads and complete maintenance projects.\n\nMoney also comes from the National Park Foundation. Congress established the foundation in nineteen sixty-seven to raise private support for the park system.\n\nSome national parks charge visitors a small entrance fee, from five dollars to twenty-five dollars a car. Each entrance fee is good for seven days. Eighty percent of the money stays with the park. Twenty percent is put into a shared fund for use throughout the park system.\n\nThe first park to charge a visitor fee was Mount Rainier in the northwestern state of Washington in nineteen hundred and eight. It was also the first park where visitors could enter with their cars.”","explanationEn":"The missing word or number is “Eighty”, as stated in paragraph E. Evidence: “For the Park Service, another problem has been money. But Congress has put more into the budget of the national park system in the past three years. That has made it possible for the Park Service to hire three thousand seasonal workers. And Jeffrey Olson says federal stimulus money this year has made it possible to fix roads and complete maintenance projects.\n\nMoney also comes from the National Park Foundation. Congress established the foundation in nineteen sixty-seven to raise private support for the park system.\n\nSome national parks charge visitors a small entrance fee, from five dollars to twenty-five dollars a car. Each entrance fee is good for seven days. Eighty percent of the money stays with the park. Twenty percent is put into a shared fund for use throughout the park system.\n\nThe first park to charge a visitor fee was Mount Rainier in the northwestern state of Washington in nineteen hundred and eight. It was also the first park where visitors could enter with their cars.”","evidenceParagraphIds":["p5"],"noEvidenceReason":""},{"slotId":"q-short","optionId":null,"value":null,"acceptedAnswers":["the Antiquities Act","Antiquities Act"],"explanationVi":"Câu trả lời là “the Antiquities Act”. Đoạn C cung cấp trực tiếp chi tiết này. Căn cứ: “The National Park Service was created in nineteen sixteen. President Woodrow Wilson signed an act making it part of the Interior Department.\n\nThe act said the purpose was to \"conserve the scenery and the natural and historic objects and the wild life therein and to provide for the enjoyment of the same in such manner and by such means as will leave them unimpaired for the enjoyment of future generations.\"\n\nCongress has the power to establish national parks and other protected areas. But a law called the Antiquities Act gives presidents the power to declare national monuments.\n\nAn early champion of the national parks was Theodore Roosevelt. He was president at the start of the twentieth century. He was also a distant relation of Franklin Roosevelt, who became president later.\n\nTeddy Roosevelt was a hunter and outdoorsman. As president he signed legislation that established five national parks. And in nineteen hundred and six he signed the Antiquities Act.\n\nIt gave presidents the power to declare federally owned landmarks, structures and \"other objects of historic or scientific interest\" as national monuments. Teddy Roosevelt himself declared eighteen national monuments. Many of the monuments declared by presidents have been named national parks or given other titles by Congress.”","explanationEn":"The answer is “the Antiquities Act”. Paragraph C directly supplies this detail. Evidence: “The National Park Service was created in nineteen sixteen. President Woodrow Wilson signed an act making it part of the Interior Department.\n\nThe act said the purpose was to \"conserve the scenery and the natural and historic objects and the wild life therein and to provide for the enjoyment of the same in such manner and by such means as will leave them unimpaired for the enjoyment of future generations.\"\n\nCongress has the power to establish national parks and other protected areas. But a law called the Antiquities Act gives presidents the power to declare national monuments.\n\nAn early champion of the national parks was Theodore Roosevelt. He was president at the start of the twentieth century. He was also a distant relation of Franklin Roosevelt, who became president later.\n\nTeddy Roosevelt was a hunter and outdoorsman. As president he signed legislation that established five national parks. And in nineteen hundred and six he signed the Antiquities Act.\n\nIt gave presidents the power to declare federally owned landmarks, structures and \"other objects of historic or scientific interest\" as national monuments. Teddy Roosevelt himself declared eighteen national monuments. Many of the monuments declared by presidents have been named national parks or given other titles by Congress.”","evidenceParagraphIds":["p3"],"noEvidenceReason":""},{"slotId":"q-heading-1","optionId":"o-head-1","value":null,"acceptedAnswers":[],"explanationVi":"“The first national park and a global model” tóm tắt mục đích chính của đoạn A, thay vì chỉ nêu một chi tiết nhỏ. Căn cứ: “The United States established its first national park in eighteen seventy-two. Yellowstone, in the western state of Wyoming, was not only the first national park in America. It was the first in the world.\n\nSince then, about one hundred nations have followed that example. They have established over one hundred thousand national parks and protected areas, for the enjoyment of people today and for generations to come.”","explanationEn":"“The first national park and a global model” summarises the main purpose of paragraph A, rather than a minor detail. Evidence: “The United States established its first national park in eighteen seventy-two. Yellowstone, in the western state of Wyoming, was not only the first national park in America. It was the first in the world.\n\nSince then, about one hundred nations have followed that example. They have established over one hundred thousand national parks and protected areas, for the enjoyment of people today and for generations to come.”","evidenceParagraphIds":["p1"],"noEvidenceReason":""},{"slotId":"q-heading-3","optionId":"o-head-3","value":null,"acceptedAnswers":[],"explanationVi":"“Legal authority and an early champion” tóm tắt mục đích chính của đoạn C, thay vì chỉ nêu một chi tiết nhỏ. Căn cứ: “The National Park Service was created in nineteen sixteen. President Woodrow Wilson signed an act making it part of the Interior Department.\n\nThe act said the purpose was to \"conserve the scenery and the natural and historic objects and the wild life therein and to provide for the enjoyment of the same in such manner and by such means as will leave them unimpaired for the enjoyment of future generations.\"\n\nCongress has the power to establish national parks and other protected areas. But a law called the Antiquities Act gives presidents the power to declare national monuments.\n\nAn early champion of the national parks was Theodore Roosevelt. He was president at the start of the twentieth century. He was also a distant relation of Franklin Roosevelt, who became president later.\n\nTeddy Roosevelt was a hunter and outdoorsman. As president he signed legislation that established five national parks. And in nineteen hundred and six he signed the Antiquities Act.\n\nIt gave presidents the power to declare federally owned landmarks, structures and \"other objects of historic or scientific interest\" as national monuments. Teddy Roosevelt himself declared eighteen national monuments. Many of the monuments declared by presidents have been named national parks or given other titles by Congress.”","explanationEn":"“Legal authority and an early champion” summarises the main purpose of paragraph C, rather than a minor detail. Evidence: “The National Park Service was created in nineteen sixteen. President Woodrow Wilson signed an act making it part of the Interior Department.\n\nThe act said the purpose was to \"conserve the scenery and the natural and historic objects and the wild life therein and to provide for the enjoyment of the same in such manner and by such means as will leave them unimpaired for the enjoyment of future generations.\"\n\nCongress has the power to establish national parks and other protected areas. But a law called the Antiquities Act gives presidents the power to declare national monuments.\n\nAn early champion of the national parks was Theodore Roosevelt. He was president at the start of the twentieth century. He was also a distant relation of Franklin Roosevelt, who became president later.\n\nTeddy Roosevelt was a hunter and outdoorsman. As president he signed legislation that established five national parks. And in nineteen hundred and six he signed the Antiquities Act.\n\nIt gave presidents the power to declare federally owned landmarks, structures and \"other objects of historic or scientific interest\" as national monuments. Teddy Roosevelt himself declared eighteen national monuments. Many of the monuments declared by presidents have been named national parks or given other titles by Congress.”","evidenceParagraphIds":["p3"],"noEvidenceReason":""}]',1306,8,1,N'EXACT_NORMALIZED_V1',0,N'2026-11-28T10:52:28.6521196');
INSERT [reading].[reading_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[category_id],[metadata_json],[public_content_json],[private_key_json],[word_count],[slot_count],[schema_version],[normalizer_version],[row_revision],[published_at]) VALUES(N'9ead0001-2026-4028-8000-000000000013',N'9ead0000-2026-4028-8000-000000000013',1,N'PUBLISHED',N'A Book Revolution in Rural Schools',N'B2',5,N'{"title":"A Book Revolution in Rural Schools","summaryVi":"Đọc phóng sự năm 2012 để phân tích tiếp cận sách, chi phí và bằng chứng thay đổi trong lớp học.","summaryEn":"Read a 2012 report to analyse access to books, costs and evidence of change in classrooms.","level":"B2","categoryId":5,"format":"ARTICLE","suggestedMinutes":18,"provenance":{"sourceName":"VOA Learning English","author":"VOA Learning English; reporting credited to Marianne Brown","sourceUrl":"https://learningenglish.voanews.com/a/parent-library-vietnam-books-children/1563820.html","rightsUrl":"https://learningenglish.voanews.com/p/6861.html","license":"VOA original educational text: public domain with attribution under its published reuse policy; no third-party media included.","attribution":"Source: VOA Learning English (learningenglish.voanews.com). Archive report (2012); all dates and statistics refer to the original publication, not current conditions. Paragraph grouping and comprehension questions by TNEnglish.","rightsConfirmed":true,"levelBasis":"TNEnglish editorial assessment: B2. Extended authentic report; evaluation of argument, qualifications, cause and supporting evidence. Not an official VOA CEFR rating.","questionAuthor":"TNEnglish editorial preparation, 2026-11-28"}}',N'{"paragraphs":[{"id":"p1","text":"A Vietnamese man hopes to raise the quality of education in his country by building “parent libraries” in rural schools. Nguyen Quang Thach provides libraries to the schools so books are more available in farming communities. He works with publishers in Hanoi to get the books at reduced rates for teachers and their students.\n\nMr. Thach says most schools have enough textbooks. But he says many poor families have few books at home and do not visit school libraries. He learned this by talking with farmers, workers and students."},{"id":"p2","text":"More than 90 percent of Vietnam’s population can read and write. But academic performance in the schools remains low compared to other Southeast Asian nations. Corruption is a big part of the problem. Vietnamese media often have stories about teachers giving high grades in exchange for money.\n\nSome experts criticize teaching methods that depend heavily on dictation. They say asking students to repeat everything a teacher says to the class harms their ability to think for themselves."},{"id":"p3","text":"Nguyen Quang Thach says he wants people to invest money in books for a better future. To date, almost 1,000 parent libraries have been built in Thai Binh Province. Hundreds of books are in each one. Several other provinces have copied this model.\n\nFor each school, Mr. Thach helps build libraries for up to four classes. Other people then follow his example. Parents of school children pay three dollars each for the first year and one dollar in other years."},{"id":"p4","text":"The head of the AnDuc secondary school, Pham Duc Duong, told reporter Marianne Brown that Mr. Thach’s work has improved the quality of education.\n\n“He says students have been doing better in competitions, especially in social science.”\n\nDuong Le Nga heads the school youth group. She says that after the libraries were built, students started asking teachers more questions. The students also set up debating teams. She thinks Mr. Thach’s example helps student think more creatively -- “outside the box.”\n\nThe deputy head of the school, Uong Minh Thanh, says many students there will work in factories. But after seeing the influence of the new libraries, he hopes the children will set high goals for themselves."}],"groups":[{"id":"g-mcq","type":"SINGLE_CHOICE","instructionVi":"Chọn một đáp án đúng nhất theo bài đọc.","instructionEn":"Choose the best answer according to the text.","prompt":"","options":[{"id":"o-mcq-2","text":"Giving every student the same high grade"},{"id":"o-mcq-3","text":"Replacing all classroom discussion with dictation"},{"id":"o-mcq-1","text":"Access to varied books and opportunities for independent thought"}],"slots":[{"id":"q-mcq","prompt":"What does the article suggest is important beyond having textbooks?","skill":"INFERENCE","maxWords":null,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-tf","type":"TRUE_FALSE_NOT_GIVEN","instructionVi":"Chọn Đúng nếu phù hợp, Sai nếu trái với bài, hoặc Không có thông tin nếu bài không cho biết.","instructionEn":"Choose True if the statement agrees, False if it contradicts the text, or Not Given if the text does not establish it.","prompt":"","options":[],"slots":[{"id":"q-tf-2","prompt":"Parents pay the same library contribution every year.","skill":"DETAIL","maxWords":null,"paragraphId":null},{"id":"q-tf-3","prompt":"Exactly 500 students use the AnDuc school libraries.","skill":"DETAIL","maxWords":null,"paragraphId":null},{"id":"q-tf-1","prompt":"Mr. Thach works with publishers to obtain books at reduced prices.","skill":"DETAIL","maxWords":null,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-gap","type":"GAP_FILL","instructionVi":"Điền một từ hoặc số theo bài đọc.","instructionEn":"Complete the sentence with one word or a number from the text.","prompt":"Students at the school set up {{blank:q-gap}} teams.","options":[],"slots":[{"id":"q-gap","prompt":"","skill":"DETAIL","maxWords":1,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-short","type":"SHORT_ANSWER","instructionVi":"Trả lời bằng từ và/hoặc số trong bài, tối đa năm từ. Từ có dấu gạch nối được tính là một từ.","instructionEn":"Answer using words and/or numbers from the text, in no more than five words. A hyphenated word counts as one word.","prompt":"","options":[],"slots":[{"id":"q-short","prompt":"How much does each parent pay in the first year?","skill":"DETAIL","maxWords":5,"paragraphId":null}],"allowReuse":false,"wordBank":[]},{"id":"g-headings","type":"MATCHING_HEADINGS","instructionVi":"Chọn tiêu đề phù hợp nhất cho từng đoạn. Có tiêu đề không dùng; mỗi tiêu đề chỉ dùng một lần.","instructionEn":"Choose the best heading for each paragraph. There are extra headings. Use each heading only once.","prompt":"","options":[{"id":"o-head-5","text":"Building a new factory"},{"id":"o-head-4","text":"Changes observed at one school"},{"id":"o-head-3","text":"How the parent libraries are funded"},{"id":"o-head-2","text":"Barriers beyond the ability to read"},{"id":"o-head-1","text":"Bringing more books to rural communities"}],"slots":[{"id":"q-heading-1","prompt":"","skill":"MAIN_IDEA","maxWords":null,"paragraphId":"p1"},{"id":"q-heading-3","prompt":"","skill":"MAIN_IDEA","maxWords":null,"paragraphId":"p3"}],"allowReuse":false,"wordBank":[]}]}',N'[{"slotId":"q-mcq","optionId":"o-mcq-1","value":null,"acceptedAnswers":[],"explanationVi":"Bài đối chiếu việc đủ sách giáo khoa với thiếu sách ở nhà và lối dạy chỉ lặp lại lời giáo viên; thư viện và thảo luận mở ra việc tự suy nghĩ. Căn cứ: “More than 90 percent of Vietnam’s population can read and write. But academic performance in the schools remains low compared to other Southeast Asian nations. Corruption is a big part of the problem. Vietnamese media often have stories about teachers giving high grades in exchange for money.\n\nSome experts criticize teaching methods that depend heavily on dictation. They say asking students to repeat everything a teacher says to the class harms their ability to think for themselves.”","explanationEn":"The report contrasts sufficient textbooks with few books at home and teaching based on repetition; libraries and discussion enable independent thinking. Evidence: “More than 90 percent of Vietnam’s population can read and write. But academic performance in the schools remains low compared to other Southeast Asian nations. Corruption is a big part of the problem. Vietnamese media often have stories about teachers giving high grades in exchange for money.\n\nSome experts criticize teaching methods that depend heavily on dictation. They say asking students to repeat everything a teacher says to the class harms their ability to think for themselves.”","evidenceParagraphIds":["p2"],"noEvidenceReason":""},{"slotId":"q-tf-1","optionId":null,"value":"TRUE","acceptedAnswers":[],"explanationVi":"Phát biểu này phù hợp với thông tin trong đoạn A. Căn cứ: “A Vietnamese man hopes to raise the quality of education in his country by building “parent libraries” in rural schools. Nguyen Quang Thach provides libraries to the schools so books are more available in farming communities. He works with publishers in Hanoi to get the books at reduced rates for teachers and their students.\n\nMr. Thach says most schools have enough textbooks. But he says many poor families have few books at home and do not visit school libraries. He learned this by talking with farmers, workers and students.”","explanationEn":"This statement agrees with paragraph A. Evidence: “A Vietnamese man hopes to raise the quality of education in his country by building “parent libraries” in rural schools. Nguyen Quang Thach provides libraries to the schools so books are more available in farming communities. He works with publishers in Hanoi to get the books at reduced rates for teachers and their students.\n\nMr. Thach says most schools have enough textbooks. But he says many poor families have few books at home and do not visit school libraries. He learned this by talking with farmers, workers and students.”","evidenceParagraphIds":["p1"],"noEvidenceReason":""},{"slotId":"q-tf-2","optionId":null,"value":"FALSE","acceptedAnswers":[],"explanationVi":"Đóng góp năm đầu là ba đô la, các năm sau là một đô la; hai mức không bằng nhau. Căn cứ: “Nguyen Quang Thach says he wants people to invest money in books for a better future. To date, almost 1,000 parent libraries have been built in Thai Binh Province. Hundreds of books are in each one. Several other provinces have copied this model.\n\nFor each school, Mr. Thach helps build libraries for up to four classes. Other people then follow his example. Parents of school children pay three dollars each for the first year and one dollar in other years.”","explanationEn":"The first-year contribution is three dollars and later years cost one dollar; the amounts are not the same. Evidence: “Nguyen Quang Thach says he wants people to invest money in books for a better future. To date, almost 1,000 parent libraries have been built in Thai Binh Province. Hundreds of books are in each one. Several other provinces have copied this model.\n\nFor each school, Mr. Thach helps build libraries for up to four classes. Other people then follow his example. Parents of school children pay three dollars each for the first year and one dollar in other years.”","evidenceParagraphIds":["p3"],"noEvidenceReason":""},{"slotId":"q-tf-3","optionId":null,"value":"NOT_GIVEN","acceptedAnswers":[],"explanationVi":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “Exactly 500 students use the AnDuc school libraries.”.","explanationEn":"The text does not provide enough information to confirm or contradict this detail.","evidenceParagraphIds":[],"noEvidenceReason":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “Exactly 500 students use the AnDuc school libraries.”."},{"slotId":"q-gap","optionId":null,"value":null,"acceptedAnswers":["debating"],"explanationVi":"Từ/số cần điền là “debating”, theo thông tin ở đoạn D. Căn cứ: “The head of the AnDuc secondary school, Pham Duc Duong, told reporter Marianne Brown that Mr. Thach’s work has improved the quality of education.\n\n“He says students have been doing better in competitions, especially in social science.”\n\nDuong Le Nga heads the school youth group. She says that after the libraries were built, students started asking teachers more questions. The students also set up debating teams. She thinks Mr. Thach’s example helps student think more creatively -- “outside the box.”\n\nThe deputy head of the school, Uong Minh Thanh, says many students there will work in factories. But after seeing the influence of the new libraries, he hopes the children will set high goals for themselves.”","explanationEn":"The missing word or number is “debating”, as stated in paragraph D. Evidence: “The head of the AnDuc secondary school, Pham Duc Duong, told reporter Marianne Brown that Mr. Thach’s work has improved the quality of education.\n\n“He says students have been doing better in competitions, especially in social science.”\n\nDuong Le Nga heads the school youth group. She says that after the libraries were built, students started asking teachers more questions. The students also set up debating teams. She thinks Mr. Thach’s example helps student think more creatively -- “outside the box.”\n\nThe deputy head of the school, Uong Minh Thanh, says many students there will work in factories. But after seeing the influence of the new libraries, he hopes the children will set high goals for themselves.”","evidenceParagraphIds":["p4"],"noEvidenceReason":""},{"slotId":"q-short","optionId":null,"value":null,"acceptedAnswers":["three dollars","3 dollars","$3"],"explanationVi":"Câu trả lời là “three dollars”. Đoạn C cung cấp trực tiếp chi tiết này. Căn cứ: “Nguyen Quang Thach says he wants people to invest money in books for a better future. To date, almost 1,000 parent libraries have been built in Thai Binh Province. Hundreds of books are in each one. Several other provinces have copied this model.\n\nFor each school, Mr. Thach helps build libraries for up to four classes. Other people then follow his example. Parents of school children pay three dollars each for the first year and one dollar in other years.”","explanationEn":"The answer is “three dollars”. Paragraph C directly supplies this detail. Evidence: “Nguyen Quang Thach says he wants people to invest money in books for a better future. To date, almost 1,000 parent libraries have been built in Thai Binh Province. Hundreds of books are in each one. Several other provinces have copied this model.\n\nFor each school, Mr. Thach helps build libraries for up to four classes. Other people then follow his example. Parents of school children pay three dollars each for the first year and one dollar in other years.”","evidenceParagraphIds":["p3"],"noEvidenceReason":""},{"slotId":"q-heading-1","optionId":"o-head-1","value":null,"acceptedAnswers":[],"explanationVi":"“Bringing more books to rural communities” tóm tắt mục đích chính của đoạn A, thay vì chỉ nêu một chi tiết nhỏ. Căn cứ: “A Vietnamese man hopes to raise the quality of education in his country by building “parent libraries” in rural schools. Nguyen Quang Thach provides libraries to the schools so books are more available in farming communities. He works with publishers in Hanoi to get the books at reduced rates for teachers and their students.\n\nMr. Thach says most schools have enough textbooks. But he says many poor families have few books at home and do not visit school libraries. He learned this by talking with farmers, workers and students.”","explanationEn":"“Bringing more books to rural communities” summarises the main purpose of paragraph A, rather than a minor detail. Evidence: “A Vietnamese man hopes to raise the quality of education in his country by building “parent libraries” in rural schools. Nguyen Quang Thach provides libraries to the schools so books are more available in farming communities. He works with publishers in Hanoi to get the books at reduced rates for teachers and their students.\n\nMr. Thach says most schools have enough textbooks. But he says many poor families have few books at home and do not visit school libraries. He learned this by talking with farmers, workers and students.”","evidenceParagraphIds":["p1"],"noEvidenceReason":""},{"slotId":"q-heading-3","optionId":"o-head-3","value":null,"acceptedAnswers":[],"explanationVi":"“How the parent libraries are funded” tóm tắt mục đích chính của đoạn C, thay vì chỉ nêu một chi tiết nhỏ. Căn cứ: “Nguyen Quang Thach says he wants people to invest money in books for a better future. To date, almost 1,000 parent libraries have been built in Thai Binh Province. Hundreds of books are in each one. Several other provinces have copied this model.\n\nFor each school, Mr. Thach helps build libraries for up to four classes. Other people then follow his example. Parents of school children pay three dollars each for the first year and one dollar in other years.”","explanationEn":"“How the parent libraries are funded” summarises the main purpose of paragraph C, rather than a minor detail. Evidence: “Nguyen Quang Thach says he wants people to invest money in books for a better future. To date, almost 1,000 parent libraries have been built in Thai Binh Province. Hundreds of books are in each one. Several other provinces have copied this model.\n\nFor each school, Mr. Thach helps build libraries for up to four classes. Other people then follow his example. Parents of school children pay three dollars each for the first year and one dollar in other years.”","evidenceParagraphIds":["p3"],"noEvidenceReason":""}]',362,8,1,N'EXACT_NORMALIZED_V1',0,N'2026-11-28T10:48:51.2085722');
INSERT [reading].[reading_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[category_id],[metadata_json],[public_content_json],[private_key_json],[word_count],[slot_count],[schema_version],[normalizer_version],[row_revision],[published_at]) VALUES(N'8b79ff6f-9929-4061-937a-07171b7bd4a1',N'9ead0000-2026-4028-8000-000000000001',3,N'PUBLISHED',N'Welcome to Irving Street',N'A1',3,N'{"title":"Welcome to Irving Street","summaryVi":"Đọc lời chào đầu tiên, cách đánh vần tên và địa chỉ mới của Anna.","summaryEn":"Read a first meeting, a name spelling and Anna’s new address.","level":"A1","categoryId":3,"format":"DIALOGUE","suggestedMinutes":8,"provenance":{"sourceName":"VOA Learning English","author":"VOA Learning English","sourceUrl":"https://learningenglish.voanews.com/a/lets-learn-english-lesson-one/3111026.html","rightsUrl":"https://learningenglish.voanews.com/p/6861.html","license":"VOA original educational text: public domain with attribution under its published reuse policy; no third-party media included.","attribution":"Source: VOA Learning English (learningenglish.voanews.com). Original conversation text; Professor Bot teaching asides and multimedia are omitted. Paragraph grouping and comprehension questions by TNEnglish.","rightsConfirmed":true,"levelBasis":"TNEnglish editorial assessment: A1. Short familiar exchanges; names, places and explicit detail. Not an official VOA CEFR rating.","questionAuthor":"TNEnglish editorial preparation, 2026-11-28"}}',N'{"paragraphs":[{"id":"p1","text":"Pete: Hi! Are you Anna?\nAnna: Yes! Hi there! Are you Pete?\nPete: I am Pete.\nAnna: Nice to meet you."},{"id":"p2","text":"Anna: Let''s try that again. I''m Anna. Nice to meet you.\nPete: I''m Pete. \"Anna\" Is that A-N-A?\nAnna: No. A-N-N-A"},{"id":"p3","text":"Pete: Well, Anna with two \"n''s\" ... Welcome to ... 1400 Irving Street!\nAnna: My new apartment! Yes!"}],"groups":[{"id":"g-mcq","type":"SINGLE_CHOICE","instructionVi":"Chọn một đáp án đúng nhất theo bài đọc.","instructionEn":"Choose the best answer according to the text.","prompt":"","options":[{"id":"o-mcq-2","text":"Buying food"},{"id":"o-mcq-3","text":"Calling their teacher"},{"id":"o-mcq-1","text":"Meeting each other"}],"slots":[{"id":"q-mcq","prompt":"What are Anna and Pete doing?","paragraphId":null,"maxWords":null,"skill":"MAIN_IDEA"}],"allowReuse":false,"wordBank":[]},{"id":"g-tf","type":"TRUE_FALSE_NOT_GIVEN","instructionVi":"Chọn Đúng nếu phù hợp, Sai nếu trái với bài, hoặc Không có thông tin nếu bài không cho biết.","instructionEn":"Choose True if the statement agrees, False if it contradicts the text, or Not Given if the text does not establish it.","prompt":"","options":[],"slots":[{"id":"q-tf-2","prompt":"Anna’s new apartment is on King Street.","paragraphId":null,"maxWords":null,"skill":"DETAIL"},{"id":"q-tf-3","prompt":"Pete has lived in the building for five years.","paragraphId":null,"maxWords":null,"skill":"DETAIL"},{"id":"q-tf-1","prompt":"Anna spells her name with two letters n.","paragraphId":null,"maxWords":null,"skill":"DETAIL"}],"allowReuse":false,"wordBank":[]},{"id":"g-gap","type":"GAP_FILL","instructionVi":"Điền một từ hoặc số theo bài đọc.","instructionEn":"Complete the sentence with one word or a number from the text.","prompt":"Anna’s new apartment is on {{blank:q-gap}} Street.","options":[],"slots":[{"id":"q-gap","prompt":"","paragraphId":null,"maxWords":1,"skill":"DETAIL"}],"allowReuse":false,"wordBank":[]},{"id":"g-short","type":"SHORT_ANSWER","instructionVi":"Trả lời bằng từ và/hoặc số trong bài, tối đa năm từ. Từ có dấu gạch nối được tính là một từ.","instructionEn":"Answer using words and/or numbers from the text, in no more than five words. A hyphenated word counts as one word.","prompt":"","options":[],"slots":[{"id":"q-short","prompt":"What is the number of Anna’s new building?","paragraphId":null,"maxWords":5,"skill":"DETAIL"}],"allowReuse":false,"wordBank":[]}]}',N'[{"slotId":"q-mcq","optionId":"o-mcq-1","value":null,"acceptedAnswers":[],"explanationVi":"Ý đúng là “Meeting each other”. Đối chiếu đoạn A và mạch nội dung; các lựa chọn còn lại không diễn đạt đúng thông tin trong bài. Căn cứ: “Pete: Hi! Are you Anna?\nAnna: Yes! Hi there! Are you Pete?\nPete: I am Pete.\nAnna: Nice to meet you.”","explanationEn":"The correct interpretation is “Meeting each other”. Compare paragraph A with the overall context; the other options do not match the text. Evidence: “Pete: Hi! Are you Anna?\nAnna: Yes! Hi there! Are you Pete?\nPete: I am Pete.\nAnna: Nice to meet you.”","evidenceParagraphIds":["p1"],"noEvidenceReason":""},{"slotId":"q-tf-1","optionId":null,"value":"TRUE","acceptedAnswers":[],"explanationVi":"Phát biểu này phù hợp với thông tin trong đoạn B. Căn cứ: “Anna: Let''s try that again. I''m Anna. Nice to meet you.\nPete: I''m Pete. \"Anna\" Is that A-N-A?\nAnna: No. A-N-N-A”","explanationEn":"This statement agrees with paragraph B. Evidence: “Anna: Let''s try that again. I''m Anna. Nice to meet you.\nPete: I''m Pete. \"Anna\" Is that A-N-A?\nAnna: No. A-N-N-A”","evidenceParagraphIds":["p2"],"noEvidenceReason":""},{"slotId":"q-tf-2","optionId":null,"value":"FALSE","acceptedAnswers":[],"explanationVi":"Phát biểu này trái với thông tin trong đoạn C. Căn cứ: “Pete: Well, Anna with two \"n''s\" ... Welcome to ... 1400 Irving Street!\nAnna: My new apartment! Yes!”","explanationEn":"This statement contradicts paragraph C. Evidence: “Pete: Well, Anna with two \"n''s\" ... Welcome to ... 1400 Irving Street!\nAnna: My new apartment! Yes!”","evidenceParagraphIds":["p3"],"noEvidenceReason":""},{"slotId":"q-tf-3","optionId":null,"value":"NOT_GIVEN","acceptedAnswers":[],"explanationVi":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “Pete has lived in the building for five years.”.","explanationEn":"The text does not provide enough information to confirm or contradict this detail.","evidenceParagraphIds":[],"noEvidenceReason":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “Pete has lived in the building for five years.”."},{"slotId":"q-gap","optionId":null,"value":null,"acceptedAnswers":["Irving"],"explanationVi":"Từ/số cần điền là “Irving”, theo thông tin ở đoạn C. Căn cứ: “Pete: Well, Anna with two \"n''s\" ... Welcome to ... 1400 Irving Street!\nAnna: My new apartment! Yes!”","explanationEn":"The missing word or number is “Irving”, as stated in paragraph C. Evidence: “Pete: Well, Anna with two \"n''s\" ... Welcome to ... 1400 Irving Street!\nAnna: My new apartment! Yes!”","evidenceParagraphIds":["p3"],"noEvidenceReason":""},{"slotId":"q-short","optionId":null,"value":null,"acceptedAnswers":["1400"],"explanationVi":"Câu trả lời là “1400”. Đoạn C cung cấp trực tiếp chi tiết này. Căn cứ: “Pete: Well, Anna with two \"n''s\" ... Welcome to ... 1400 Irving Street!\nAnna: My new apartment! Yes!”","explanationEn":"The answer is “1400”. Paragraph C directly supplies this detail. Evidence: “Pete: Well, Anna with two \"n''s\" ... Welcome to ... 1400 Irving Street!\nAnna: My new apartment! Yes!”","evidenceParagraphIds":["p3"],"noEvidenceReason":""}]',60,6,1,N'EXACT_NORMALIZED_V1',0,N'2026-11-29T17:50:57.4839788');
INSERT [reading].[reading_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[category_id],[metadata_json],[public_content_json],[private_key_json],[word_count],[slot_count],[schema_version],[normalizer_version],[row_revision],[published_at]) VALUES(N'bec661ca-404a-4737-9332-7916fe8d9e05',N'9ead0000-2026-4028-8000-000000000001',2,N'SUPERSEDED',N'Welcome to Irving Street',N'A1',3,N'{"title":"Welcome to Irving Street","summaryVi":"Đọc lời chào đầu tiên, cách đánh vần tên và địa chỉ mới của Anna.","summaryEn":"Read a first meeting, a name spelling and Anna’s new address.","level":"A1","categoryId":3,"format":"DIALOGUE","suggestedMinutes":8,"provenance":{"sourceName":"VOA Learning English","author":"VOA Learning English","sourceUrl":"https://learningenglish.voanews.com/a/lets-learn-english-lesson-one/3111026.html","rightsUrl":"https://learningenglish.voanews.com/p/6861.html","license":"VOA original educational text: public domain with attribution under its published reuse policy; no third-party media included.","attribution":"Source: VOA Learning English (learningenglish.voanews.com). Original conversation text; Professor Bot teaching asides and multimedia are omitted. Paragraph grouping and comprehension questions by TNEnglish.","rightsConfirmed":true,"levelBasis":"TNEnglish editorial assessment: A1. Short familiar exchanges; names, places and explicit detail. Not an official VOA CEFR rating.","questionAuthor":"TNEnglish editorial preparation, 2026-11-28"}}',N'{"paragraphs":[{"id":"p1","text":"Pete: Hi! Are you Anna?\nAnna: Yes! Hi there! Are you Pete?\nPete: I am Pete.\nAnna: Nice to meet you."},{"id":"p2","text":"Anna: Let''s try that again. I''m Anna. Nice to meet you.\nPete: I''m Pete. \"Anna\" Is that A-N-A?\nAnna: No. A-N-N-A"},{"id":"p3","text":"Pete: Well, Anna with two \"n''s\" ... Welcome to ... 1400 Irving Street!\nAnna: My new apartment! Yes!"}],"groups":[{"id":"g-mcq","type":"SINGLE_CHOICE","instructionVi":"Chọn một đáp án đúng nhất theo bài đọc.","instructionEn":"Choose the best answer according to the text.","prompt":"","options":[{"id":"o-mcq-2","text":"Buying food"},{"id":"o-mcq-3","text":"Calling their teacher"},{"id":"o-mcq-1","text":"Meeting each other"}],"slots":[{"id":"q-mcq","prompt":"What are Anna and Pete doing?","paragraphId":null,"maxWords":null,"skill":"MAIN_IDEA"}],"allowReuse":false,"wordBank":[]},{"id":"g-tf","type":"TRUE_FALSE_NOT_GIVEN","instructionVi":"Chọn Đúng nếu phù hợp, Sai nếu trái với bài, hoặc Không có thông tin nếu bài không cho biết.","instructionEn":"Choose True if the statement agrees, False if it contradicts the text, or Not Given if the text does not establish it.","prompt":"","options":[],"slots":[{"id":"q-tf-2","prompt":"Anna’s new apartment is on King Street.","paragraphId":null,"maxWords":null,"skill":"DETAIL"},{"id":"q-tf-3","prompt":"Pete has lived in the building for five years.","paragraphId":null,"maxWords":null,"skill":"DETAIL"},{"id":"q-tf-1","prompt":"Anna spells her name with two letters n.","paragraphId":null,"maxWords":null,"skill":"DETAIL"}],"allowReuse":false,"wordBank":[]},{"id":"g-gap","type":"GAP_FILL","instructionVi":"Điền một từ hoặc số theo bài đọc.","instructionEn":"Complete the sentence with one word or a number from the text.","prompt":"Anna’s new apartment is on {{blank:q-gap}} Street.","options":[],"slots":[{"id":"q-gap","prompt":"","paragraphId":null,"maxWords":1,"skill":"DETAIL"}],"allowReuse":false,"wordBank":[]},{"id":"g-short","type":"SHORT_ANSWER","instructionVi":"Trả lời bằng từ và/hoặc số trong bài, tối đa năm từ. Từ có dấu gạch nối được tính là một từ.","instructionEn":"Answer using words and/or numbers from the text, in no more than five words. A hyphenated word counts as one word.","prompt":"","options":[],"slots":[{"id":"q-short","prompt":"What is the number of Anna’s new building?","paragraphId":null,"maxWords":5,"skill":"DETAIL"}],"allowReuse":false,"wordBank":[]}]}',N'[{"slotId":"q-mcq","optionId":"o-mcq-1","value":null,"acceptedAnswers":[],"explanationVi":"Ý đúng là “Meeting each other”. Đối chiếu đoạn A và mạch nội dung; các lựa chọn còn lại không diễn đạt đúng thông tin trong bài. Căn cứ: “Pete: Hi! Are you Anna?\nAnna: Yes! Hi there! Are you Pete?\nPete: I am Pete.\nAnna: Nice to meet you.”","explanationEn":"The correct interpretation is “Meeting each other”. Compare paragraph A with the overall context; the other options do not match the text. Evidence: “Pete: Hi! Are you Anna?\nAnna: Yes! Hi there! Are you Pete?\nPete: I am Pete.\nAnna: Nice to meet you.”","evidenceParagraphIds":["p1"],"noEvidenceReason":""},{"slotId":"q-tf-1","optionId":null,"value":"TRUE","acceptedAnswers":[],"explanationVi":"Phát biểu này phù hợp với thông tin trong đoạn B. Căn cứ: “Anna: Let''s try that again. I''m Anna. Nice to meet you.\nPete: I''m Pete. \"Anna\" Is that A-N-A?\nAnna: No. A-N-N-A”","explanationEn":"This statement agrees with paragraph B. Evidence: “Anna: Let''s try that again. I''m Anna. Nice to meet you.\nPete: I''m Pete. \"Anna\" Is that A-N-A?\nAnna: No. A-N-N-A”","evidenceParagraphIds":["p2"],"noEvidenceReason":""},{"slotId":"q-tf-2","optionId":null,"value":"FALSE","acceptedAnswers":[],"explanationVi":"Phát biểu này trái với thông tin trong đoạn C. Căn cứ: “Pete: Well, Anna with two \"n''s\" ... Welcome to ... 1400 Irving Street!\nAnna: My new apartment! Yes!”","explanationEn":"This statement contradicts paragraph C. Evidence: “Pete: Well, Anna with two \"n''s\" ... Welcome to ... 1400 Irving Street!\nAnna: My new apartment! Yes!”","evidenceParagraphIds":["p3"],"noEvidenceReason":""},{"slotId":"q-tf-3","optionId":null,"value":"NOT_GIVEN","acceptedAnswers":[],"explanationVi":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “Pete has lived in the building for five years.”.","explanationEn":"The text does not provide enough information to confirm or contradict this detail.","evidenceParagraphIds":[],"noEvidenceReason":"Bài không cung cấp thông tin đủ để xác nhận hoặc phủ định: “Pete has lived in the building for five years.”."},{"slotId":"q-gap","optionId":null,"value":null,"acceptedAnswers":["Irving"],"explanationVi":"Từ/số cần điền là “Irving”, theo thông tin ở đoạn C. Căn cứ: “Pete: Well, Anna with two \"n''s\" ... Welcome to ... 1400 Irving Street!\nAnna: My new apartment! Yes!”","explanationEn":"The missing word or number is “Irving”, as stated in paragraph C. Evidence: “Pete: Well, Anna with two \"n''s\" ... Welcome to ... 1400 Irving Street!\nAnna: My new apartment! Yes!”","evidenceParagraphIds":["p3"],"noEvidenceReason":""},{"slotId":"q-short","optionId":null,"value":null,"acceptedAnswers":["1400"],"explanationVi":"Câu trả lời là “1400”. Đoạn C cung cấp trực tiếp chi tiết này. Căn cứ: “Pete: Well, Anna with two \"n''s\" ... Welcome to ... 1400 Irving Street!\nAnna: My new apartment! Yes!”","explanationEn":"The answer is “1400”. Paragraph C directly supplies this detail. Evidence: “Pete: Well, Anna with two \"n''s\" ... Welcome to ... 1400 Irving Street!\nAnna: My new apartment! Yes!”","evidenceParagraphIds":["p3"],"noEvidenceReason":""}]',60,6,1,N'EXACT_NORMALIZED_V1',11,N'2026-11-29T17:38:07.8291245');
GO
-- Nap [reading].[reading_lessons]: 12 dong CATALOG; khong lay tai khoan, token, payment hay provider secret.
INSERT [reading].[reading_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at],[actor]) VALUES(N'9ead0000-2026-4028-8000-000000000001',N'PUBLISHED',N'8b79ff6f-9929-4061-937a-07171b7bd4a1',0,20,N'2026-11-28T09:27:26.7016915',N'2026-11-29T17:50:57.4859753',N'bootstrap');
INSERT [reading].[reading_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at],[actor]) VALUES(N'9ead0000-2026-4028-8000-000000000002',N'PUBLISHED',N'9ead0001-2026-4028-8000-000000000002',0,1,N'2026-11-28T09:27:26.7084595',N'2026-11-28T10:49:41.2571235',N'bootstrap');
INSERT [reading].[reading_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at],[actor]) VALUES(N'9ead0000-2026-4028-8000-000000000003',N'PUBLISHED',N'9ead0001-2026-4028-8000-000000000003',0,1,N'2026-11-28T09:27:26.7134570',N'2026-11-28T10:49:52.2213434',N'bootstrap');
INSERT [reading].[reading_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at],[actor]) VALUES(N'9ead0000-2026-4028-8000-000000000004',N'PUBLISHED',N'9ead0001-2026-4028-8000-000000000004',0,1,N'2026-11-28T09:27:26.7174562',N'2026-11-28T10:50:31.4047229',N'bootstrap');
INSERT [reading].[reading_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at],[actor]) VALUES(N'9ead0000-2026-4028-8000-000000000005',N'PUBLISHED',N'9ead0001-2026-4028-8000-000000000005',0,1,N'2026-11-28T09:27:26.7244323',N'2026-11-28T10:50:45.4856925',N'bootstrap');
INSERT [reading].[reading_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at],[actor]) VALUES(N'9ead0000-2026-4028-8000-000000000006',N'PUBLISHED',N'9ead0001-2026-4028-8000-000000000006',0,1,N'2026-11-28T09:27:26.7297929',N'2026-11-28T10:51:07.1848604',N'bootstrap');
INSERT [reading].[reading_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at],[actor]) VALUES(N'9ead0000-2026-4028-8000-000000000007',N'PUBLISHED',N'9ead0001-2026-4028-8000-000000000007',0,1,N'2026-11-28T09:27:26.7349440',N'2026-11-28T10:51:26.8507586',N'bootstrap');
INSERT [reading].[reading_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at],[actor]) VALUES(N'9ead0000-2026-4028-8000-000000000008',N'PUBLISHED',N'9ead0001-2026-4028-8000-000000000008',0,1,N'2026-11-28T09:27:26.7409465',N'2026-11-28T10:51:46.6476019',N'bootstrap');
INSERT [reading].[reading_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at],[actor]) VALUES(N'9ead0000-2026-4028-8000-000000000009',N'PUBLISHED',N'9ead0001-2026-4028-8000-000000000009',0,1,N'2026-11-28T09:27:26.7464553',N'2026-11-28T10:51:57.8357959',N'bootstrap');
INSERT [reading].[reading_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at],[actor]) VALUES(N'9ead0000-2026-4028-8000-000000000010',N'PUBLISHED',N'9ead0001-2026-4028-8000-000000000010',0,1,N'2026-11-28T09:27:26.7524552',N'2026-11-28T10:52:17.5703795',N'bootstrap');
INSERT [reading].[reading_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at],[actor]) VALUES(N'9ead0000-2026-4028-8000-000000000012',N'PUBLISHED',N'9ead0001-2026-4028-8000-000000000012',0,1,N'2026-11-28T09:27:26.7584603',N'2026-11-28T10:52:28.6521196',N'bootstrap');
INSERT [reading].[reading_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at],[actor]) VALUES(N'9ead0000-2026-4028-8000-000000000013',N'PUBLISHED',N'9ead0001-2026-4028-8000-000000000013',0,1,N'2026-11-28T09:27:26.7644578',N'2026-11-28T10:48:51.2120860',N'bootstrap');
GO
-- Nap [writing].[writing_lesson_versions]: 21 dong CATALOG; khong lay tai khoan, token, payment hay provider secret.
INSERT [writing].[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'11110000-0000-4000-8000-000000000001',N'11100000-0000-4000-8000-000000000001',1,N'PUBLISHED',N'A place near my home',N'A1',N'DESCRIPTION',NULL,N'{"title":"A place near my home","level":"A1","type":"DESCRIPTION","categoryId":null,"summary":{"vi":"Giới thiệu một địa điểm quen thuộc và lý do bạn thích nơi đó.","en":"Describe a familiar place and explain why you like it."},"prompt":"Describe a place near your home. You may invent the place. Say where it is, what you can do there and why you like it.","recipient":"A new neighbour","purpose":"Describe a familiar place","points":[{"id":"point-1","text":"What is the place, and where is it?"},{"id":"point-2","text":"What can you do there?"},{"id":"point-3","text":"Why do you like it?"}],"min":30,"max":60,"minutes":10,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Review level suitability and AI feedback quality before public release.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:09:39.1857381');
INSERT [writing].[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'11110000-0000-4000-8000-000000000002',N'11100000-0000-4000-8000-000000000002',1,N'PUBLISHED',N'An invitation for Saturday',N'A1',N'EMAIL',NULL,N'{"title":"An invitation for Saturday","level":"A1","type":"EMAIL","categoryId":null,"summary":{"vi":"Viết lời nhắn ngắn mời một người bạn tham gia hoạt động cuối tuần.","en":"Write a short message inviting a friend to a weekend activity."},"prompt":"Write a short message to your friend Sam. Invite Sam to do an activity with you on Saturday. Say what the activity is, where and when to meet, and what to bring. You may invent the details.","recipient":"Your friend Sam","purpose":"Make a clear and friendly invitation","points":[{"id":"point-1","text":"What do you want to do together?"},{"id":"point-2","text":"Where and when can you meet?"},{"id":"point-3","text":"What should Sam bring?"}],"min":30,"max":60,"minutes":10,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Review level suitability and AI feedback quality before public release.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:09:39.1857381');
INSERT [writing].[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'11110000-0000-4000-8000-000000000003',N'11100000-0000-4000-8000-000000000003',1,N'PUBLISHED',N'Meet our new club member',N'A1',N'DESCRIPTION',NULL,N'{"title":"Meet our new club member","level":"A1","type":"DESCRIPTION","categoryId":null,"summary":{"vi":"Giới thiệu một nhân vật giả định với câu lạc bộ tiếng Anh.","en":"Introduce an imaginary person to your English club."},"prompt":"Your English club has a new member. Invent a person and write a short introduction for the club noticeboard. Give a first name, say what the person likes doing, and describe when they can join club activities. Do not use real contact details.","recipient":"Members of an English club","purpose":"Introduce a person using simple familiar information","points":[{"id":"point-1","text":"What is the person’s first name?"},{"id":"point-2","text":"What does this person like doing?"},{"id":"point-3","text":"When can the person come to the club?"}],"min":30,"max":60,"minutes":10,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Review level suitability and AI feedback quality before public release.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:09:39.1867378');
INSERT [writing].[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'11110000-0000-4000-8000-000000000004',N'11100000-0000-4000-8000-000000000004',1,N'SUPERSEDED',N'A weekend worth sharing',N'A2',N'EMAIL',NULL,N'{"title":"A weekend worth sharing","level":"A2","type":"EMAIL","categoryId":null,"summary":{"vi":"Kể về chuyến đi cuối tuần và rủ bạn cùng đi lần tới.","en":"Describe a weekend visit and invite a friend next time."},"prompt":"Your friend Alex wants to hear about your weekend. Write an email about a place you visited. Tell Alex what you did, say what you enjoyed, and invite Alex to go there with you next time. The visit may be real or imagined.","recipient":"Your friend Alex","purpose":"Share an experience and make an invitation","points":[{"id":"point-1","text":"Where did you go, and what did you do?"},{"id":"point-2","text":"What did you enjoy about the visit?"},{"id":"point-3","text":"When could you go there with Alex?"}],"min":60,"max":100,"minutes":15,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Review level suitability and AI feedback quality before public release.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:09:39.1867378');
INSERT [writing].[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'11110000-0000-4000-8000-000000000005',N'11100000-0000-4000-8000-000000000005',1,N'PUBLISHED',N'A change to our plans',N'A2',N'EMAIL',NULL,N'{"title":"A change to our plans","level":"A2","type":"EMAIL","categoryId":null,"summary":{"vi":"Giải thích một thay đổi trong kế hoạch và đề xuất thời gian gặp mới.","en":"Explain a change of plan and suggest a new meeting time."},"prompt":"You planned to meet your friend Jamie at a park on Friday, but you cannot go. Write Jamie an email. Explain the change, give a simple reason, and suggest another day and an activity. You may use an imaginary reason.","recipient":"Your friend Jamie","purpose":"Explain a change and agree on a new plan","points":[{"id":"point-1","text":"What plan has changed?"},{"id":"point-2","text":"Why can you not meet on Friday?"},{"id":"point-3","text":"What new day and activity do you suggest?"}],"min":60,"max":100,"minutes":15,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Review level suitability and AI feedback quality before public release.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:09:39.1867378');
INSERT [writing].[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'11110000-0000-4000-8000-000000000006',N'11100000-0000-4000-8000-000000000006',1,N'PUBLISHED',N'A useful new skill',N'A2',N'DESCRIPTION',NULL,N'{"title":"A useful new skill","level":"A2","type":"DESCRIPTION","categoryId":null,"summary":{"vi":"Kể cách bạn học một kỹ năng đơn giản và khi nào kỹ năng đó hữu ích.","en":"Describe learning a simple skill and when it is useful."},"prompt":"A student newsletter is collecting short pieces about learning something new. Describe a simple skill you learned, how you practised it, and a time it helped you. The experience may be real or imagined.","recipient":"Readers of a student newsletter","purpose":"Describe a learning experience in a simple sequence","points":[{"id":"point-1","text":"What skill did you learn?"},{"id":"point-2","text":"How did you practise it?"},{"id":"point-3","text":"When was the skill useful?"}],"min":60,"max":100,"minutes":15,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Review level suitability and AI feedback quality before public release.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:09:39.1867378');
INSERT [writing].[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'11110000-0000-4000-8000-000000000007',N'11100000-0000-4000-8000-000000000007',1,N'PUBLISHED',N'A small problem, a clear request',N'B1',N'EMAIL',NULL,N'{"title":"A small problem, a clear request","level":"B1","type":"EMAIL","categoryId":null,"summary":{"vi":"Giải thích một vấn đề tại nơi lưu trú và đề nghị hỗ trợ lịch sự.","en":"Explain a problem at your accommodation and ask politely for help."},"prompt":"You are staying in a guesthouse. The desk lamp in your room does not work, and you need it for an evening course. Write an email to the manager explaining the problem, why it matters and what help you would like. You may invent all details.","recipient":"The guesthouse manager","purpose":"Explain a problem and request help politely","points":[{"id":"point-1","text":"Explain the problem and when it started."},{"id":"point-2","text":"Say why you need the lamp."},{"id":"point-3","text":"Make a clear, polite request."}],"min":100,"max":160,"minutes":20,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Review level suitability and AI feedback quality before public release.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:09:39.1867378');
INSERT [writing].[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'11110000-0000-4000-8000-000000000008',N'11100000-0000-4000-8000-000000000008',1,N'PUBLISHED',N'An unexpected lesson',N'B1',N'DESCRIPTION',NULL,N'{"title":"An unexpected lesson","level":"B1","type":"DESCRIPTION","categoryId":null,"summary":{"vi":"Kể một lần kế hoạch thay đổi và điều bạn học từ trải nghiệm đó.","en":"Describe a changed plan and what you learned from the experience."},"prompt":"Write for a student magazine about a real or imagined occasion when a plan changed unexpectedly. Explain what you had planned, what happened instead, how you reacted and what you learned from the experience.","recipient":"Readers of a student magazine","purpose":"Tell a connected story and reflect on it","points":[{"id":"point-1","text":"Describe the original plan."},{"id":"point-2","text":"Explain what changed and how you reacted."},{"id":"point-3","text":"Say what you learned."}],"min":100,"max":160,"minutes":20,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Review level suitability and AI feedback quality before public release.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:09:39.1867378');
INSERT [writing].[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'11110000-0000-4000-8000-000000000009',N'11100000-0000-4000-8000-000000000009',1,N'PUBLISHED',N'A club activity that welcomes everyone',N'B1',N'OPINION',NULL,N'{"title":"A club activity that welcomes everyone","level":"B1","type":"OPINION","categoryId":null,"summary":{"vi":"Đề xuất hoạt động câu lạc bộ và giải thích cách giúp người mới tham gia.","en":"Recommend a club activity and explain how newcomers could join."},"prompt":"Your English club can add one monthly activity. Some members want a film discussion; others want a simple board-game evening. Write a short proposal recommending one option. Explain your reasons, consider a possible difficulty and suggest how to welcome new members.","recipient":"The English club organiser","purpose":"Recommend an activity with reasons and practical support","points":[{"id":"point-1","text":"Recommend one activity and give reasons."},{"id":"point-2","text":"Consider a difficulty for some members."},{"id":"point-3","text":"Explain how new members could take part."}],"min":100,"max":160,"minutes":20,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Review level suitability and AI feedback quality before public release.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:09:39.1867378');
INSERT [writing].[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'11110000-0000-4000-8000-000000000010',N'11100000-0000-4000-8000-000000000010',1,N'PUBLISHED',N'Should our town try a car-free day?',N'B2',N'OPINION',NULL,N'{"title":"Should our town try a car-free day?","level":"B2","type":"OPINION","categoryId":null,"summary":{"vi":"Cân nhắc lợi ích, khó khăn và cách tổ chức một ngày không ô tô.","en":"Weigh the benefits, difficulties and practicalities of a car-free day."},"prompt":"Your local community website is discussing a monthly car-free day in the town centre. Write a short article giving your opinion. Consider a benefit and a difficulty, then suggest how the town could make the idea work fairly for different residents.","recipient":"Readers of a community website","purpose":"Develop and support a balanced opinion","points":[{"id":"point-1","text":"State your opinion and explain a benefit."},{"id":"point-2","text":"Consider a difficulty for some residents."},{"id":"point-3","text":"Suggest a practical way forward."}],"min":160,"max":250,"minutes":25,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Review level suitability and AI feedback quality before public release.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:09:39.1877391');
INSERT [writing].[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'11110000-0000-4000-8000-000000000011',N'11100000-0000-4000-8000-000000000011',1,N'PUBLISHED',N'A better shared space',N'B2',N'OPINION',NULL,N'{"title":"A better shared space","level":"B2","type":"OPINION","categoryId":null,"summary":{"vi":"Cân nhắc nhu cầu học yên tĩnh và sinh hoạt nhóm trong một phòng dùng chung.","en":"Balance quiet study and group activities in a shared room."},"prompt":"A community centre has one empty room. Some residents want a quiet study space; others prefer a space for group activities. Give your opinion, discuss both needs and propose a realistic arrangement. Explain how the room could be managed fairly.","recipient":"The community centre committee","purpose":"Compare different needs and justify a practical proposal","points":[{"id":"point-1","text":"Explain the needs of both groups."},{"id":"point-2","text":"Support your preferred arrangement."},{"id":"point-3","text":"Suggest how the room could be managed fairly."}],"min":160,"max":250,"minutes":25,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Review level suitability and AI feedback quality before public release.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:09:39.1877391');
INSERT [writing].[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'11110000-0000-4000-8000-000000000012',N'11100000-0000-4000-8000-000000000012',1,N'PUBLISHED',N'Making flexible study work',N'B2',N'EMAIL',NULL,N'{"title":"Making flexible study work","level":"B2","type":"EMAIL","categoryId":null,"summary":{"vi":"Đánh giá đề xuất học linh hoạt và đưa ra khuyến nghị có cân nhắc.","en":"Evaluate a flexible-study proposal and make a balanced recommendation."},"prompt":"Your evening-course coordinator proposes replacing one weekly classroom session with independent online study. Write an email responding to the proposal. Evaluate a benefit and a concern for different learners, recommend a suitable approach and suggest how the course could judge whether it works.","recipient":"The evening-course coordinator","purpose":"Evaluate a proposal and make a reasoned recommendation","points":[{"id":"point-1","text":"Evaluate a benefit and a concern for learners."},{"id":"point-2","text":"Recommend an approach and justify your view."},{"id":"point-3","text":"Suggest a practical way to review the results."}],"min":160,"max":250,"minutes":25,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Review level suitability and AI feedback quality before public release.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:09:39.1877391');
INSERT [writing].[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'2adf1d6e-fef1-4db2-91e5-19c22bde8508',N'c2ce3ccd-db27-48ae-9dd4-c17c951b3b75',2,N'PUBLISHED',N'QA garden project QAA80CDF1 v2',N'B1',N'QAA80CDF1',NULL,N'{"title":"QA garden project QAA80CDF1 v2","level":"B1","type":"QAA80CDF1","categoryId":null,"summary":{"vi":"Đề xuất hoạt động câu lạc bộ và giải thích cách giúp người mới tham gia.","en":"Recommend a club activity and explain how newcomers could join."},"prompt":"Write a short message to your club and explain why you would like to start a community garden. Also include a proposed budget.","recipient":"The English club organiser","purpose":"Recommend an activity with reasons and practical support","points":[{"id":"point-1","text":"Recommend one activity and give reasons."},{"id":"point-2","text":"Consider a difficulty for some members."},{"id":"point-3","text":"Explain how new members could take part."}],"min":100,"max":160,"minutes":20,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"Original synthetic fixture for local acceptance only.","editorialNotes":null,"rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-12-11T09:18:42.0690414');
INSERT [writing].[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'711ccb04-9d4b-434d-913d-2320f9085800',N'11100000-0000-4000-8000-000000000004',4,N'PUBLISHED',N'A weekend worth sharing',N'A2',N'STORY',NULL,N'{"title":"A weekend worth sharing","level":"A2","type":"STORY","categoryId":null,"summary":{"vi":"Kể về chuyến đi cuối tuần và rủ bạn cùng đi lần tới.","en":"Describe a weekend visit and invite a friend next time."},"prompt":"Your friend Alex wants to hear about your weekend. Write an email about a place you visited. Tell Alex what you did, say what you enjoyed, and invite Alex to go there with you next time. The visit may be real or imagined.","recipient":"Your friend Alex","purpose":"Share an experience and make an invitation","points":[{"id":"point-1","text":"Where did you go, and what did you do?"},{"id":"point-2","text":"What did you enjoy about the visit?"},{"id":"point-3","text":"When could you go there with Alex?"}],"min":60,"max":100,"minutes":15,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout; original editorial content. Independent pedagogical calibration and public privacy review are pending.","rubricVersion":"TN_GENERAL_WRITING_V1"}',1,N'2026-11-29T18:38:28.5569110');
INSERT [writing].[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'9268d1f0-24a4-4670-a6a3-6b75b17df864',N'f04234bb-9c9a-452e-a9fb-de1ce121f7b4',1,N'SUPERSEDED',N'QA version check 4d46ae19',N'B1',N'OPINION',NULL,N'{"title":"QA version check 4d46ae19","level":"B1","type":"OPINION","categoryId":null,"summary":{"vi":"Đề xuất hoạt động câu lạc bộ và giải thích cách giúp người mới tham gia.","en":"Recommend a club activity and explain how newcomers could join."},"prompt":"Write to your English club and propose a board-game evening for new members. Describe its benefits and tell the club how you could organise it.","recipient":"The English club organiser","purpose":"Recommend an activity with reasons and practical support","points":[{"id":"point-1","text":"Recommend one activity and give reasons."},{"id":"point-2","text":"Consider a difficulty for some members."},{"id":"point-3","text":"Explain how new members could take part."}],"min":100,"max":160,"minutes":20,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"Original local QA prompt.","editorialNotes":null,"rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-12-11T10:34:54.2277239');
INSERT [writing].[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'63f713f8-2dbe-492e-8369-74adb84ce6c8',N'de36248a-db04-48b9-8798-fd01e9102d56',2,N'PUBLISHED',N'QA version check ded5f346 v2',N'B1',N'OPINION',NULL,N'{"title":"QA version check ded5f346 v2","level":"B1","type":"OPINION","categoryId":null,"summary":{"vi":"Đề xuất hoạt động câu lạc bộ và giải thích cách giúp người mới tham gia.","en":"Recommend a club activity and explain how newcomers could join."},"prompt":"Write to your English club and propose a board-game evening for new members. Describe its benefits and tell the club how you could organise it. In this new version include the budget as well.","recipient":"The English club organiser","purpose":"Recommend an activity with reasons and practical support","points":[{"id":"point-1","text":"Recommend one activity and give reasons."},{"id":"point-2","text":"Consider a difficulty for some members."},{"id":"point-3","text":"Explain how new members could take part."}],"min":100,"max":160,"minutes":20,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"Original local QA prompt.","editorialNotes":null,"rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-12-11T10:16:40.1207505');
INSERT [writing].[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'b9afea24-9d0d-4426-b56f-812e8866e170',N'de36248a-db04-48b9-8798-fd01e9102d56',1,N'SUPERSEDED',N'QA version check ded5f346',N'B1',N'OPINION',NULL,N'{"title":"QA version check ded5f346","level":"B1","type":"OPINION","categoryId":null,"summary":{"vi":"Đề xuất hoạt động câu lạc bộ và giải thích cách giúp người mới tham gia.","en":"Recommend a club activity and explain how newcomers could join."},"prompt":"Write to your English club and propose a board-game evening for new members. Describe its benefits and tell the club how you could organise it.","recipient":"The English club organiser","purpose":"Recommend an activity with reasons and practical support","points":[{"id":"point-1","text":"Recommend one activity and give reasons."},{"id":"point-2","text":"Consider a difficulty for some members."},{"id":"point-3","text":"Explain how new members could take part."}],"min":100,"max":160,"minutes":20,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"Original local QA prompt.","editorialNotes":null,"rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-12-11T10:16:35.9598417');
INSERT [writing].[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'd9342dac-e9f5-4cb1-8fb1-95084f154b42',N'11100000-0000-4000-8000-000000000004',2,N'SUPERSEDED',N'A weekend worth sharing',N'A2',N'EMAIL',NULL,N'{"title":"A weekend worth sharing","level":"A2","type":"EMAIL","categoryId":null,"summary":{"vi":"Kể về chuyến đi cuối tuần và rủ bạn cùng đi lần tới.","en":"Describe a weekend visit and invite a friend next time."},"prompt":"Your friend Alex wants to hear about your weekend. Write an email about a place you visited. Tell Alex what you did, say what you enjoyed, and invite Alex to go there with you next time. The visit may be real or imagined.","recipient":"Your friend Alex","purpose":"Share an experience and make an invitation","points":[{"id":"point-1","text":"Where did you go, and what did you do?"},{"id":"point-2","text":"What did you enjoy about the visit?"},{"id":"point-3","text":"When could you go there with Alex?"}],"min":60,"max":100,"minutes":15,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Original editorial task reviewed for clarity and privacy; independent pedagogical calibration is still pending.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:31:44.5196545');
INSERT [writing].[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'ee0a2ca1-154d-4b66-b959-cf75d3ee5f86',N'f04234bb-9c9a-452e-a9fb-de1ce121f7b4',2,N'PUBLISHED',N'QA version check 4d46ae19 v2',N'B1',N'OPINION',NULL,N'{"title":"QA version check 4d46ae19 v2","level":"B1","type":"OPINION","categoryId":null,"summary":{"vi":"Đề xuất hoạt động câu lạc bộ và giải thích cách giúp người mới tham gia.","en":"Recommend a club activity and explain how newcomers could join."},"prompt":"Write to your English club and propose a board-game evening for new members. Describe its benefits and tell the club how you could organise it. In this new version include the budget as well.","recipient":"The English club organiser","purpose":"Recommend an activity with reasons and practical support","points":[{"id":"point-1","text":"Recommend one activity and give reasons."},{"id":"point-2","text":"Consider a difficulty for some members."},{"id":"point-3","text":"Explain how new members could take part."}],"min":100,"max":160,"minutes":20,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"Original local QA prompt.","editorialNotes":null,"rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-12-11T10:34:56.3579820');
INSERT [writing].[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'1bbc9b7e-a1e8-4556-9833-d825b6b8c3f9',N'c2ce3ccd-db27-48ae-9dd4-c17c951b3b75',1,N'SUPERSEDED',N'QA garden project QAA80CDF1',N'B1',N'QAA80CDF1',NULL,N'{"title":"QA garden project QAA80CDF1","level":"B1","type":"QAA80CDF1","categoryId":null,"summary":{"vi":"Đề xuất hoạt động câu lạc bộ và giải thích cách giúp người mới tham gia.","en":"Recommend a club activity and explain how newcomers could join."},"prompt":"Write a short message to your club and explain why you would like to start a community garden.","recipient":"The English club organiser","purpose":"Recommend an activity with reasons and practical support","points":[{"id":"point-1","text":"Recommend one activity and give reasons."},{"id":"point-2","text":"Consider a difficulty for some members."},{"id":"point-3","text":"Explain how new members could take part."}],"min":100,"max":160,"minutes":20,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"Original synthetic fixture for local acceptance only.","editorialNotes":null,"rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-12-11T09:18:40.3001498');
INSERT [writing].[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'2a93c50c-9e7a-423d-a6d0-f336b752b6a8',N'11100000-0000-4000-8000-000000000004',3,N'SUPERSEDED',N'A weekend worth sharing',N'A2',N'EMAIL',NULL,N'{"title":"A weekend worth sharing","level":"A2","type":"EMAIL","categoryId":null,"summary":{"vi":"Kể về chuyến đi cuối tuần và rủ bạn cùng đi lần tới.","en":"Describe a weekend visit and invite a friend next time."},"prompt":"Your friend Alex wants to hear about your weekend. Write an email about a place you visited. Tell Alex what you did, say what you enjoyed, and invite Alex to go there with you next time. The visit may be real or imagined.","recipient":"Your friend Alex","purpose":"Share an experience and make an invitation","points":[{"id":"point-1","text":"Where did you go, and what did you do?"},{"id":"point-2","text":"What did you enjoy about the visit?"},{"id":"point-3","text":"When could you go there with Alex?"}],"min":60,"max":100,"minutes":15,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout; original editorial content. Independent pedagogical calibration and public privacy review are pending.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T22:03:37.1796514');
GO
-- Nap [writing].[writing_lessons]: 15 dong CATALOG; khong lay tai khoan, token, payment hay provider secret.
INSERT [writing].[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'11100000-0000-4000-8000-000000000001',N'PUBLISHED',N'11110000-0000-4000-8000-000000000001',0,0,N'2026-11-28T21:09:39.1846719',N'2026-11-28T21:09:39.1846719');
INSERT [writing].[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'11100000-0000-4000-8000-000000000002',N'PUBLISHED',N'11110000-0000-4000-8000-000000000002',0,0,N'2026-11-28T21:09:39.1857381',N'2026-11-28T21:09:39.1857381');
INSERT [writing].[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'11100000-0000-4000-8000-000000000003',N'PUBLISHED',N'11110000-0000-4000-8000-000000000003',0,0,N'2026-11-28T21:09:39.1867378',N'2026-11-28T21:09:39.1867378');
INSERT [writing].[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'11100000-0000-4000-8000-000000000004',N'PUBLISHED',N'711ccb04-9d4b-434d-913d-2320f9085800',0,11,N'2026-11-28T21:09:39.1867378',N'2026-11-29T18:38:28.5618553');
INSERT [writing].[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'11100000-0000-4000-8000-000000000005',N'PUBLISHED',N'11110000-0000-4000-8000-000000000005',0,0,N'2026-11-28T21:09:39.1867378',N'2026-11-28T21:09:39.1867378');
INSERT [writing].[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'11100000-0000-4000-8000-000000000006',N'PUBLISHED',N'11110000-0000-4000-8000-000000000006',0,0,N'2026-11-28T21:09:39.1867378',N'2026-11-28T21:09:39.1867378');
INSERT [writing].[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'11100000-0000-4000-8000-000000000007',N'PUBLISHED',N'11110000-0000-4000-8000-000000000007',0,0,N'2026-11-28T21:09:39.1867378',N'2026-11-28T21:09:39.1867378');
INSERT [writing].[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'11100000-0000-4000-8000-000000000008',N'PUBLISHED',N'11110000-0000-4000-8000-000000000008',0,0,N'2026-11-28T21:09:39.1867378',N'2026-11-28T21:09:39.1867378');
INSERT [writing].[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'11100000-0000-4000-8000-000000000009',N'PUBLISHED',N'11110000-0000-4000-8000-000000000009',0,0,N'2026-11-28T21:09:39.1867378',N'2026-11-28T21:09:39.1867378');
INSERT [writing].[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'11100000-0000-4000-8000-000000000010',N'PUBLISHED',N'11110000-0000-4000-8000-000000000010',0,0,N'2026-11-28T21:09:39.1867378',N'2026-11-28T21:09:39.1867378');
INSERT [writing].[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'11100000-0000-4000-8000-000000000011',N'PUBLISHED',N'11110000-0000-4000-8000-000000000011',0,0,N'2026-11-28T21:09:39.1877391',N'2026-11-28T21:09:39.1877391');
INSERT [writing].[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'11100000-0000-4000-8000-000000000012',N'PUBLISHED',N'11110000-0000-4000-8000-000000000012',0,0,N'2026-11-28T21:09:39.1877391',N'2026-11-28T21:09:39.1877391');
INSERT [writing].[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'c2ce3ccd-db27-48ae-9dd4-c17c951b3b75',N'ARCHIVED',N'2adf1d6e-fef1-4db2-91e5-19c22bde8508',0,4,N'2026-12-11T09:18:40.2271881',N'2026-12-11T09:18:42.1086235');
INSERT [writing].[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'f04234bb-9c9a-452e-a9fb-de1ce121f7b4',N'ARCHIVED',N'ee0a2ca1-154d-4b66-b959-cf75d3ee5f86',0,4,N'2026-12-11T10:34:54.2029592',N'2026-12-11T10:34:56.4253537');
INSERT [writing].[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'de36248a-db04-48b9-8798-fd01e9102d56',N'ARCHIVED',N'63f713f8-2dbe-492e-8369-74adb84ce6c8',0,4,N'2026-12-11T10:16:35.9377643',N'2026-12-11T10:16:40.1930190');
GO
-- Nap [writing].[writing_task_types]: 5 dong CATALOG; khong lay tai khoan, token, payment hay provider secret.
INSERT [writing].[writing_task_types]([id],[code],[name_vi],[name_en],[description_vi],[description_en],[sort_order],[active],[row_revision],[created_at],[updated_at]) VALUES(N'2d0c8adf-f0a6-43df-8673-31e3a8231466',N'DESCRIPTION',N'Miêu tả và kể chuyện',N'Description and narrative',N'',N'',20,1,0,N'2026-11-29T18:19:44.4092092',N'2026-11-29T18:19:44.4092092');
INSERT [writing].[writing_task_types]([id],[code],[name_vi],[name_en],[description_vi],[description_en],[sort_order],[active],[row_revision],[created_at],[updated_at]) VALUES(N'5453528e-c166-4e4d-92fa-6a71612effb7',N'EMAIL',N'Email và lời nhắn',N'Email and messages',N'',N'',10,1,0,N'2026-11-29T18:19:44.4092092',N'2026-11-29T18:19:44.4092092');
INSERT [writing].[writing_task_types]([id],[code],[name_vi],[name_en],[description_vi],[description_en],[sort_order],[active],[row_revision],[created_at],[updated_at]) VALUES(N'ac5791c6-f9a2-4e3c-bd9a-98c16d8b22d2',N'STORY',N'Kể chuyện',N'Story',N'',N'',1,1,1,N'2026-11-29T18:21:47.0962801',N'2026-11-29T18:21:50.3602758');
INSERT [writing].[writing_task_types]([id],[code],[name_vi],[name_en],[description_vi],[description_en],[sort_order],[active],[row_revision],[created_at],[updated_at]) VALUES(N'1f8c5b90-f048-4abf-adad-bb41b12f4118',N'OPINION',N'Trình bày quan điểm',N'Opinion',N'',N'',30,1,0,N'2026-11-29T18:19:44.4092092',N'2026-11-29T18:19:44.4092092');
INSERT [writing].[writing_task_types]([id],[code],[name_vi],[name_en],[description_vi],[description_en],[sort_order],[active],[row_revision],[created_at],[updated_at]) VALUES(N'809727f7-7bf0-4560-804d-bba175483475',N'QAA80CDF1',N'Dạng thử QAA80CDF1',N'QA type QAA80CDF1',N'Dạng viết dùng riêng cho kiểm thử',N'Dedicated QA writing task type',9500,0,1,N'2026-12-11T09:18:40.1150154',N'2026-12-11T09:18:42.1206254');
GO
-- Xac minh FK/CHECK cua reading.module_topic_audit sau nap du lieu.
ALTER TABLE [reading].[module_topic_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua reading.module_topics sau nap du lieu.
ALTER TABLE [reading].[module_topics] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua reading.reading_ai_explanations sau nap du lieu.
ALTER TABLE [reading].[reading_ai_explanations] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua reading.reading_ai_usage sau nap du lieu.
ALTER TABLE [reading].[reading_ai_usage] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua reading.reading_attempt_answers sau nap du lieu.
ALTER TABLE [reading].[reading_attempt_answers] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua reading.reading_attempt_results sau nap du lieu.
ALTER TABLE [reading].[reading_attempt_results] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua reading.reading_attempts sau nap du lieu.
ALTER TABLE [reading].[reading_attempts] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua reading.reading_content_audit sau nap du lieu.
ALTER TABLE [reading].[reading_content_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua reading.reading_lesson_versions sau nap du lieu.
ALTER TABLE [reading].[reading_lesson_versions] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua reading.reading_lessons sau nap du lieu.
ALTER TABLE [reading].[reading_lessons] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua reading.reading_operations sau nap du lieu.
ALTER TABLE [reading].[reading_operations] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua writing.module_topic_audit sau nap du lieu.
ALTER TABLE [writing].[module_topic_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua writing.module_topics sau nap du lieu.
ALTER TABLE [writing].[module_topics] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua writing.writing_content_audit sau nap du lieu.
ALTER TABLE [writing].[writing_content_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua writing.writing_evaluation_results sau nap du lieu.
ALTER TABLE [writing].[writing_evaluation_results] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua writing.writing_evaluations sau nap du lieu.
ALTER TABLE [writing].[writing_evaluations] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua writing.writing_lesson_versions sau nap du lieu.
ALTER TABLE [writing].[writing_lesson_versions] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua writing.writing_lessons sau nap du lieu.
ALTER TABLE [writing].[writing_lessons] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua writing.writing_operations sau nap du lieu.
ALTER TABLE [writing].[writing_operations] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua writing.writing_submissions sau nap du lieu.
ALTER TABLE [writing].[writing_submissions] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua writing.writing_task_type_audit sau nap du lieu.
ALTER TABLE [writing].[writing_task_type_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua writing.writing_task_types sau nap du lieu.
ALTER TABLE [writing].[writing_task_types] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua writing.writing_works sau nap du lieu.
ALTER TABLE [writing].[writing_works] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Doi chieu so bang va so dong tung bang truoc READY.
IF (SELECT COUNT_BIG(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation')<>23 THROW 51239,N'So bang khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[module_topic_audit])<>0 THROW 51239,N'So dong reading.module_topic_audit khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[module_topics])<>5 THROW 51239,N'So dong reading.module_topics khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_ai_explanations])<>0 THROW 51239,N'So dong reading.reading_ai_explanations khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_ai_usage])<>0 THROW 51239,N'So dong reading.reading_ai_usage khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_attempt_answers])<>0 THROW 51239,N'So dong reading.reading_attempt_answers khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_attempt_results])<>0 THROW 51239,N'So dong reading.reading_attempt_results khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_attempts])<>0 THROW 51239,N'So dong reading.reading_attempts khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_content_audit])<>0 THROW 51239,N'So dong reading.reading_content_audit khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_lesson_versions])<>14 THROW 51239,N'So dong reading.reading_lesson_versions khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_lessons])<>12 THROW 51239,N'So dong reading.reading_lessons khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_operations])<>0 THROW 51239,N'So dong reading.reading_operations khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[module_topic_audit])<>0 THROW 51239,N'So dong writing.module_topic_audit khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[module_topics])<>0 THROW 51239,N'So dong writing.module_topics khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_content_audit])<>0 THROW 51239,N'So dong writing.writing_content_audit khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_evaluation_results])<>0 THROW 51239,N'So dong writing.writing_evaluation_results khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_evaluations])<>0 THROW 51239,N'So dong writing.writing_evaluations khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_lesson_versions])<>21 THROW 51239,N'So dong writing.writing_lesson_versions khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_lessons])<>15 THROW 51239,N'So dong writing.writing_lessons khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_operations])<>0 THROW 51239,N'So dong writing.writing_operations khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_submissions])<>0 THROW 51239,N'So dong writing.writing_submissions khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_task_type_audit])<>0 THROW 51239,N'So dong writing.writing_task_type_audit khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_task_types])<>5 THROW 51239,N'So dong writing.writing_task_types khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_works])<>0 THROW 51239,N'So dong writing.writing_works khong khop.',1;
-- Tu choi constraint chua trusted; READY chi sau khi tat ca kiem tra thanh cong.
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) THROW 51239,N'Constraint chua trusted.',1;
UPDATE dbo.bootstrap_installation SET status=N'READY' WHERE package_id=N'tnenglish-clean-20261213_v9';
COMMIT TRANSACTION;
-- SELECT xac minh goi da cai.
SELECT DB_NAME() AS database_name,package_id,status FROM dbo.bootstrap_installation;
GO
SET NOEXEC OFF;
GO
