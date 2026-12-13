/* 243 - Bo cai day du catalog hien hanh: tnenglish_speaking, tnenglish-clean-20261213_v9.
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
IF DB_ID(N'tnenglish_speaking') IS NULL EXEC(N'CREATE DATABASE [tnenglish_speaking] COLLATE SQL_Latin1_General_CP1_CI_AS');
GO
USE [tnenglish_speaking];
GO
-- Chi chap nhan DB rong hoac bo qua READY dung goi; khong ghi de du lieu.
IF OBJECT_ID(N'dbo.bootstrap_installation',N'U') IS NOT NULL
BEGIN
 DECLARE @ready bit=0;
 EXEC sys.sp_executesql N'SELECT @r=1 FROM dbo.bootstrap_installation WHERE package_id=N''tnenglish-clean-20261213_v9'' AND status=N''READY''',N'@r bit OUTPUT',@r=@ready OUTPUT;
 IF @ready<>1 THROW 51239,N'Marker khac goi; can migration, khong ghi de.',1;
 PRINT N'BOOTSTRAP_SKIP_READY tnenglish_speaking';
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
-- Khoi schema 1: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 2: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 3: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[cefr_levels](
	[code] [nvarchar](2) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[sort_order] [int] NOT NULL,
	[name_vi] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[name_en] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[description_vi] [nvarchar](1000) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[description_en] [nvarchar](1000) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[reference_url] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
UNIQUE NONCLUSTERED 
(
	[sort_order] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 4: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 5: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 6: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[content_classification_audit](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[content_kind] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[content_id] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[actor] [nvarchar](200) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[goal_codes] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[classification_version] [bigint] NOT NULL,
	[created_at] [datetimeoffset](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 7: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 8: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 9: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[content_classifications](
	[content_kind] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[content_id] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[level_basis] [nvarchar](30) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[evidence] [nvarchar](2000) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[reviewed_level] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[classification_version] [bigint] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[content_kind] ASC,
	[content_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 10: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 11: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 12: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[content_learning_goals](
	[content_kind] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[content_id] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[goal_code] [nvarchar](30) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[content_kind] ASC,
	[content_id] ASC,
	[goal_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 13: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 14: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 15: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[learning_goals](
	[code] [nvarchar](30) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[sort_order] [int] NOT NULL,
	[name_vi] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[name_en] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[description_vi] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[description_en] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
UNIQUE NONCLUSTERED 
(
	[sort_order] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 16: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 17: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 18: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[module_topic_audit](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[topic_id] [bigint] NOT NULL,
	[actor] [nvarchar](200) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[action] [nvarchar](30) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[topic_version] [bigint] NOT NULL,
	[created_at] [datetimeoffset](6) NOT NULL,
PRIMARY KEY CLUSTERED 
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
CREATE TABLE [dbo].[module_topics](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[name] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[name_en] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[slug] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[topic_version] [bigint] NOT NULL,
	[created_at] [datetimeoffset](6) NOT NULL,
 CONSTRAINT [PK_module_topics] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
 CONSTRAINT [UK_module_topics_name] UNIQUE NONCLUSTERED 
(
	[name] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
 CONSTRAINT [UK_module_topics_slug] UNIQUE NONCLUSTERED 
(
	[slug] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 22: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 23: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 24: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[speaking_active_slots](
	[user_id] [nvarchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[session_id] [uniqueidentifier] NOT NULL,
	[reserved_until] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_speaking_active_slots] PRIMARY KEY CLUSTERED 
(
	[user_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 25: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 26: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 27: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[speaking_admin_audit](
	[id] [uniqueidentifier] NOT NULL,
	[actor_id] [nvarchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[action] [nvarchar](60) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[target_id] [nvarchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[detail] [nvarchar](300) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_speaking_admin_audit] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 28: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 29: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 30: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[speaking_answer_claims](
	[id] [uniqueidentifier] NOT NULL,
	[session_id] [uniqueidentifier] NOT NULL,
	[request_key] [nvarchar](80) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[body_hash] [nvarchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[status] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[claim_token] [uniqueidentifier] NOT NULL,
	[lease_until] [datetime2](7) NOT NULL,
	[user_turn_id] [uniqueidentifier] NULL,
	[assistant_turn_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[response_version] [int] NULL,
 CONSTRAINT [PK_speaking_answer_claims] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 31: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 32: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 33: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[speaking_connections](
	[id] [uniqueidentifier] NOT NULL,
	[session_id] [uniqueidentifier] NOT NULL,
	[status] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[provider] [nvarchar](40) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[model_name] [nvarchar](80) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[expires_at] [datetime2](7) NOT NULL,
	[resume_handle] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[last_activity_at] [datetime2](7) NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[worker_id] [uniqueidentifier] NULL,
 CONSTRAINT [PK_speaking_connections] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 34: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 35: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 36: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[speaking_event_receipts](
	[connection_id] [uniqueidentifier] NOT NULL,
	[client_event_id] [nvarchar](80) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[sequence_no] [int] NOT NULL,
	[event_type] [nvarchar](40) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[content_hash] [nvarchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[accepted_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_speaking_event_receipts] PRIMARY KEY CLUSTERED 
(
	[connection_id] ASC,
	[client_event_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
 CONSTRAINT [UQ_speaking_event_sequence] UNIQUE NONCLUSTERED 
(
	[connection_id] ASC,
	[sequence_no] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 37: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 38: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 39: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[speaking_outbox](
	[id] [uniqueidentifier] NOT NULL,
	[session_id] [uniqueidentifier] NOT NULL,
	[transcript_revision] [int] NOT NULL,
	[status] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[attempts] [int] NOT NULL,
	[next_attempt_at] [datetime2](7) NOT NULL,
	[last_error] [nvarchar](300) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[claim_token] [uniqueidentifier] NULL,
 CONSTRAINT [PK_speaking_outbox] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 40: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 41: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 42: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[speaking_provider_ledger](
	[session_id] [uniqueidentifier] NOT NULL,
	[calls] [int] NOT NULL,
 CONSTRAINT [PK_speaking_provider_ledger] PRIMARY KEY CLUSTERED 
(
	[session_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 43: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 44: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 45: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[speaking_reports](
	[id] [uniqueidentifier] NOT NULL,
	[session_id] [uniqueidentifier] NOT NULL,
	[transcript_revision] [int] NOT NULL,
	[rubric_version] [nvarchar](40) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[status] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[completeness] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[evidence_sufficient] [bit] NOT NULL,
	[summary_text] [nvarchar](2000) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[body_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[practice_score] [int] NULL,
	[created_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_speaking_reports] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
 CONSTRAINT [UQ_speaking_reports_revision] UNIQUE NONCLUSTERED 
(
	[session_id] ASC,
	[transcript_revision] ASC,
	[rubric_version] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 46: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 47: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 48: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[speaking_reservations](
	[id] [uniqueidentifier] NOT NULL,
	[user_id] [nvarchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[session_id] [uniqueidentifier] NOT NULL,
	[period_key] [nvarchar](16) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[reserved_seconds] [int] NOT NULL,
	[settled_seconds] [int] NOT NULL,
	[state] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[policy_version] [nvarchar](40) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_speaking_reservations] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
 CONSTRAINT [UQ_speaking_reservations_session] UNIQUE NONCLUSTERED 
(
	[session_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 49: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 50: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 51: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[speaking_runtime_settings](
	[id] [int] NOT NULL,
	[catalog_enabled] [bit] NULL,
	[new_sessions_enabled] [bit] NULL,
	[realtime_enabled] [bit] NULL,
	[webrtc_enabled] [bit] NULL,
	[turn_based_enabled] [bit] NULL,
	[reports_enabled] [bit] NULL,
	[topic_speaking_enabled] [bit] NOT NULL,
	[free_talk_enabled] [bit] NOT NULL,
	[numeric_rubric_enabled] [bit] NOT NULL,
	[live_objective_eval_enabled] [bit] NOT NULL,
	[daily_quota_seconds] [int] NULL,
	[retention_days] [int] NULL,
	[default_voice] [nvarchar](40) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[updated_by] [nvarchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[updated_at] [datetime2](7) NOT NULL,
	[row_version] [int] NOT NULL,
	[text_base_url] [nvarchar](300) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[text_model] [nvarchar](120) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[text_api_key] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[realtime_base_url] [nvarchar](300) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[realtime_model] [nvarchar](120) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[realtime_api_key] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
 CONSTRAINT [PK_speaking_runtime_settings] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 52: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 53: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 54: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[speaking_scenario_versions](
	[scenario_id] [uniqueidentifier] NOT NULL,
	[version_no] [int] NOT NULL,
	[level] [nvarchar](8) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[title] [nvarchar](160) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[summary] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[learner_role] [nvarchar](160) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[partner_role] [nvarchar](160) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[background] [nvarchar](2000) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[opening] [nvarchar](1000) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[goals_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[topic_ids_json] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[prompt_version] [nvarchar](40) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[published_at] [datetime2](7) NOT NULL,
	[content_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[lesson_mode] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
 CONSTRAINT [PK_speaking_scenario_versions] PRIMARY KEY CLUSTERED 
(
	[scenario_id] ASC,
	[version_no] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 55: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 56: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 57: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[speaking_scenarios](
	[id] [uniqueidentifier] NOT NULL,
	[slug] [nvarchar](80) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[status] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[level] [nvarchar](8) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[title] [nvarchar](160) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[summary] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[learner_role] [nvarchar](160) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[partner_role] [nvarchar](160) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[background] [nvarchar](2000) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[opening] [nvarchar](1000) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[goals_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[topic_ids_json] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[published_version] [int] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NOT NULL,
	[content_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[draft_revision] [int] NOT NULL,
	[published_revision] [int] NULL,
	[lesson_mode] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
 CONSTRAINT [PK_speaking_scenarios] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
 CONSTRAINT [UQ_speaking_scenarios_slug] UNIQUE NONCLUSTERED 
(
	[slug] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 58: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 59: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 60: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[speaking_sessions](
	[id] [uniqueidentifier] NOT NULL,
	[user_id] [nvarchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[scenario_id] [uniqueidentifier] NULL,
	[scenario_version] [int] NULL,
	[snapshot_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[level] [nvarchar](8) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[support_mode] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[planned_seconds] [int] NOT NULL,
	[mode] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[status] [nvarchar](24) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[conversation_version] [int] NOT NULL,
	[transcript_revision] [int] NOT NULL,
	[deadline_at] [datetime2](7) NULL,
	[started_at] [datetime2](7) NULL,
	[finished_at] [datetime2](7) NULL,
	[end_reason] [nvarchar](40) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[completeness] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[consent_version] [nvarchar](40) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[age_confirmed] [bit] NOT NULL,
	[idempotency_key] [nvarchar](80) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[row_version] [int] NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[created_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NOT NULL,
	[provider_calls] [int] NOT NULL,
	[hint_count] [int] NOT NULL,
	[last_hint_at] [datetime2](3) NULL,
	[purpose] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[lesson_mode] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[current_question_id] [nvarchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[voice_name] [nvarchar](40) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[purged_at] [datetime2](7) NULL,
 CONSTRAINT [PK_speaking_sessions] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 61: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 62: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 63: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[speaking_transcriptions](
	[id] [uniqueidentifier] NOT NULL,
	[session_id] [uniqueidentifier] NOT NULL,
	[request_key] [nvarchar](80) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[body_hash] [nvarchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[status] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[claim_token] [uniqueidentifier] NOT NULL,
	[lease_until] [datetime2](7) NOT NULL,
	[transcript] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[consumed_key] [nvarchar](80) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_speaking_transcriptions] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 64: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 65: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 66: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[speaking_turns](
	[id] [uniqueidentifier] NOT NULL,
	[session_id] [uniqueidentifier] NOT NULL,
	[turn_order] [int] NOT NULL,
	[role] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[input_mode] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[raw_text] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[corrected_text] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[interrupted] [bit] NOT NULL,
	[truncated] [bit] NOT NULL,
	[correlation_id] [nvarchar](80) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[request_key] [nvarchar](80) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[feedback_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
 CONSTRAINT [PK_speaking_turns] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
 CONSTRAINT [UQ_speaking_turns_order] UNIQUE NONCLUSTERED 
(
	[session_id] ASC,
	[turn_order] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 67: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 68: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 69: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[speaking_usage_logs](
	[id] [uniqueidentifier] NOT NULL,
	[operation_key] [nvarchar](120) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[session_id] [uniqueidentifier] NULL,
	[scenario_id] [uniqueidentifier] NULL,
	[scenario_version] [int] NULL,
	[purpose] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[session_mode] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[lesson_mode] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[stage] [nvarchar](32) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[provider] [nvarchar](40) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[model_name] [nvarchar](80) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[unit_type] [nvarchar](24) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[input_units] [bigint] NOT NULL,
	[output_units] [bigint] NOT NULL,
	[duration_ms] [int] NOT NULL,
	[estimated_cost_usd] [decimal](12, 6) NULL,
	[status] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_speaking_usage_logs] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
 CONSTRAINT [UQ_speaking_usage_logs_op] UNIQUE NONCLUSTERED 
(
	[operation_key] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 70: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON

GO
-- Khoi schema 71: bang, cot, constraint va index hien hanh.
CREATE UNIQUE NONCLUSTERED INDEX [UQ_speaking_answer_claims_key] ON [dbo].[speaking_answer_claims]
(
	[session_id] ASC,
	[request_key] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 72: bang, cot, constraint va index hien hanh.
CREATE NONCLUSTERED INDEX [IX_speaking_connections_session] ON [dbo].[speaking_connections]
(
	[session_id] ASC,
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 73: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON

GO
-- Khoi schema 74: bang, cot, constraint va index hien hanh.
CREATE NONCLUSTERED INDEX [IX_speaking_outbox_due] ON [dbo].[speaking_outbox]
(
	[status] ASC,
	[next_attempt_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 75: bang, cot, constraint va index hien hanh.
CREATE UNIQUE NONCLUSTERED INDEX [UQ_speaking_outbox_revision] ON [dbo].[speaking_outbox]
(
	[session_id] ASC,
	[transcript_revision] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 76: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON

GO
-- Khoi schema 77: bang, cot, constraint va index hien hanh.
CREATE NONCLUSTERED INDEX [IX_speaking_reservations_user] ON [dbo].[speaking_reservations]
(
	[user_id] ASC,
	[period_key] ASC,
	[state] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 78: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON

GO
-- Khoi schema 79: bang, cot, constraint va index hien hanh.
CREATE NONCLUSTERED INDEX [IX_speaking_sessions_owner] ON [dbo].[speaking_sessions]
(
	[user_id] ASC,
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 80: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON

GO
-- Khoi schema 81: bang, cot, constraint va index hien hanh.
CREATE NONCLUSTERED INDEX [IX_speaking_sessions_owner_purpose] ON [dbo].[speaking_sessions]
(
	[user_id] ASC,
	[purpose] ASC,
	[created_at] DESC
)
WHERE ([deleted_at] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 82: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON

GO
-- Khoi schema 83: bang, cot, constraint va index hien hanh.
CREATE UNIQUE NONCLUSTERED INDEX [UQ_speaking_sessions_idem] ON [dbo].[speaking_sessions]
(
	[user_id] ASC,
	[idempotency_key] ASC
)
WHERE ([idempotency_key] IS NOT NULL AND [deleted_at] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 84: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON

GO
-- Khoi schema 85: bang, cot, constraint va index hien hanh.
CREATE UNIQUE NONCLUSTERED INDEX [UQ_speaking_transcriptions_key] ON [dbo].[speaking_transcriptions]
(
	[session_id] ASC,
	[request_key] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 86: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON

GO
-- Khoi schema 87: bang, cot, constraint va index hien hanh.
CREATE UNIQUE NONCLUSTERED INDEX [UQ_speaking_turns_request] ON [dbo].[speaking_turns]
(
	[session_id] ASC,
	[request_key] ASC
)
WHERE ([request_key] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 88: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON

GO
-- Khoi schema 89: bang, cot, constraint va index hien hanh.
CREATE NONCLUSTERED INDEX [IX_speaking_usage_logs_created] ON [dbo].[speaking_usage_logs]
(
	[created_at] DESC,
	[purpose] ASC,
	[stage] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 90: bang, cot, constraint va index hien hanh.
CREATE NONCLUSTERED INDEX [IX_speaking_usage_logs_scenario] ON [dbo].[speaking_usage_logs]
(
	[scenario_id] ASC,
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 91: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[content_classification_audit] ADD  DEFAULT (sysdatetimeoffset()) FOR [created_at]
GO
-- Khoi schema 92: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[content_classifications] ADD  DEFAULT ((0)) FOR [classification_version]
GO
-- Khoi schema 93: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[module_topics] ADD  CONSTRAINT [DF_module_topics_active]  DEFAULT ((1)) FOR [is_active]
GO
-- Khoi schema 94: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[module_topics] ADD  CONSTRAINT [DF_module_topics_version]  DEFAULT ((0)) FOR [topic_version]
GO
-- Khoi schema 95: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[module_topics] ADD  CONSTRAINT [DF_module_topics_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khoi schema 96: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_provider_ledger] ADD  CONSTRAINT [DF_speaking_provider_ledger_calls]  DEFAULT ((0)) FOR [calls]
GO
-- Khoi schema 97: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_reservations] ADD  CONSTRAINT [DF_speaking_reservations_settled]  DEFAULT ((0)) FOR [settled_seconds]
GO
-- Khoi schema 98: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_runtime_settings] ADD  CONSTRAINT [DF_speaking_settings_topic]  DEFAULT ((0)) FOR [topic_speaking_enabled]
GO
-- Khoi schema 99: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_runtime_settings] ADD  CONSTRAINT [DF_speaking_settings_free_talk]  DEFAULT ((0)) FOR [free_talk_enabled]
GO
-- Khoi schema 100: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_runtime_settings] ADD  CONSTRAINT [DF_speaking_settings_numeric_rubric]  DEFAULT ((0)) FOR [numeric_rubric_enabled]
GO
-- Khoi schema 101: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_runtime_settings] ADD  CONSTRAINT [DF_speaking_settings_live_eval]  DEFAULT ((1)) FOR [live_objective_eval_enabled]
GO
-- Khoi schema 102: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_runtime_settings] ADD  CONSTRAINT [DF_speaking_settings_version]  DEFAULT ((0)) FOR [row_version]
GO
-- Khoi schema 103: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_scenario_versions] ADD  CONSTRAINT [DF_speaking_version_content]  DEFAULT (N'{}') FOR [content_json]
GO
-- Khoi schema 104: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_scenario_versions] ADD  CONSTRAINT [DF_speaking_versions_lesson_mode]  DEFAULT (N'ROLEPLAY') FOR [lesson_mode]
GO
-- Khoi schema 105: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_scenarios] ADD  CONSTRAINT [DF_speaking_scenarios_topics]  DEFAULT (N'[]') FOR [topic_ids_json]
GO
-- Khoi schema 106: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_scenarios] ADD  CONSTRAINT [DF_speaking_content]  DEFAULT (N'{}') FOR [content_json]
GO
-- Khoi schema 107: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_scenarios] ADD  CONSTRAINT [DF_speaking_draft_revision]  DEFAULT ((1)) FOR [draft_revision]
GO
-- Khoi schema 108: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_scenarios] ADD  CONSTRAINT [DF_speaking_scenarios_lesson_mode]  DEFAULT (N'ROLEPLAY') FOR [lesson_mode]
GO
-- Khoi schema 109: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_sessions] ADD  CONSTRAINT [DF_speaking_sessions_provider_calls]  DEFAULT ((0)) FOR [provider_calls]
GO
-- Khoi schema 110: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_sessions] ADD  CONSTRAINT [DF_speaking_hint_count]  DEFAULT ((0)) FOR [hint_count]
GO
-- Khoi schema 111: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_sessions] ADD  CONSTRAINT [DF_speaking_sessions_purpose]  DEFAULT (N'LEARNER') FOR [purpose]
GO
-- Khoi schema 112: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_sessions] ADD  CONSTRAINT [DF_speaking_sessions_lesson_mode]  DEFAULT (N'ROLEPLAY') FOR [lesson_mode]
GO
-- Khoi schema 113: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_turns] ADD  CONSTRAINT [DF_speaking_turns_interrupted]  DEFAULT ((0)) FOR [interrupted]
GO
-- Khoi schema 114: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_turns] ADD  CONSTRAINT [DF_speaking_turns_truncated]  DEFAULT ((0)) FOR [truncated]
GO
-- Khoi schema 115: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_usage_logs] ADD  CONSTRAINT [DF_speaking_usage_lesson_mode]  DEFAULT (N'ROLEPLAY') FOR [lesson_mode]
GO
-- Khoi schema 116: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_usage_logs] ADD  CONSTRAINT [DF_speaking_usage_in]  DEFAULT ((0)) FOR [input_units]
GO
-- Khoi schema 117: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_usage_logs] ADD  CONSTRAINT [DF_speaking_usage_out]  DEFAULT ((0)) FOR [output_units]
GO
-- Khoi schema 118: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_usage_logs] ADD  CONSTRAINT [DF_speaking_usage_duration]  DEFAULT ((0)) FOR [duration_ms]
GO
-- Khoi schema 119: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[content_learning_goals]  WITH CHECK ADD FOREIGN KEY([goal_code])
REFERENCES [dbo].[learning_goals] ([code])
GO
-- Khoi schema 120: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_active_slots]  WITH CHECK ADD  CONSTRAINT [FK_speaking_slots_session] FOREIGN KEY([session_id])
REFERENCES [dbo].[speaking_sessions] ([id])
GO
-- Khoi schema 121: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_active_slots] CHECK CONSTRAINT [FK_speaking_slots_session]
GO
-- Khoi schema 122: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_answer_claims]  WITH CHECK ADD  CONSTRAINT [FK_speaking_answer_claims_session] FOREIGN KEY([session_id])
REFERENCES [dbo].[speaking_sessions] ([id])
GO
-- Khoi schema 123: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_answer_claims] CHECK CONSTRAINT [FK_speaking_answer_claims_session]
GO
-- Khoi schema 124: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_connections]  WITH CHECK ADD  CONSTRAINT [FK_speaking_connections_session] FOREIGN KEY([session_id])
REFERENCES [dbo].[speaking_sessions] ([id])
GO
-- Khoi schema 125: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_connections] CHECK CONSTRAINT [FK_speaking_connections_session]
GO
-- Khoi schema 126: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_event_receipts]  WITH CHECK ADD  CONSTRAINT [FK_speaking_receipts_connection] FOREIGN KEY([connection_id])
REFERENCES [dbo].[speaking_connections] ([id])
GO
-- Khoi schema 127: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_event_receipts] CHECK CONSTRAINT [FK_speaking_receipts_connection]
GO
-- Khoi schema 128: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_provider_ledger]  WITH CHECK ADD  CONSTRAINT [FK_speaking_provider_ledger_session] FOREIGN KEY([session_id])
REFERENCES [dbo].[speaking_sessions] ([id])
GO
-- Khoi schema 129: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_provider_ledger] CHECK CONSTRAINT [FK_speaking_provider_ledger_session]
GO
-- Khoi schema 130: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_reports]  WITH CHECK ADD  CONSTRAINT [FK_speaking_reports_session] FOREIGN KEY([session_id])
REFERENCES [dbo].[speaking_sessions] ([id])
GO
-- Khoi schema 131: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_reports] CHECK CONSTRAINT [FK_speaking_reports_session]
GO
-- Khoi schema 132: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_scenario_versions]  WITH CHECK ADD  CONSTRAINT [FK_speaking_versions_scenario] FOREIGN KEY([scenario_id])
REFERENCES [dbo].[speaking_scenarios] ([id])
GO
-- Khoi schema 133: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_scenario_versions] CHECK CONSTRAINT [FK_speaking_versions_scenario]
GO
-- Khoi schema 134: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_sessions]  WITH CHECK ADD  CONSTRAINT [FK_speaking_sessions_scenario] FOREIGN KEY([scenario_id])
REFERENCES [dbo].[speaking_scenarios] ([id])
GO
-- Khoi schema 135: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_sessions] CHECK CONSTRAINT [FK_speaking_sessions_scenario]
GO
-- Khoi schema 136: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_transcriptions]  WITH CHECK ADD  CONSTRAINT [FK_speaking_transcriptions_session] FOREIGN KEY([session_id])
REFERENCES [dbo].[speaking_sessions] ([id])
GO
-- Khoi schema 137: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_transcriptions] CHECK CONSTRAINT [FK_speaking_transcriptions_session]
GO
-- Khoi schema 138: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_turns]  WITH CHECK ADD  CONSTRAINT [FK_speaking_turns_session] FOREIGN KEY([session_id])
REFERENCES [dbo].[speaking_sessions] ([id])
GO
-- Khoi schema 139: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_turns] CHECK CONSTRAINT [FK_speaking_turns_session]
GO
-- Khoi schema 140: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_usage_logs]  WITH CHECK ADD  CONSTRAINT [FK_speaking_usage_logs_session] FOREIGN KEY([session_id])
REFERENCES [dbo].[speaking_sessions] ([id])
GO
-- Khoi schema 141: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_usage_logs] CHECK CONSTRAINT [FK_speaking_usage_logs_session]
GO
-- Khoi schema 142: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[cefr_levels]  WITH CHECK ADD CHECK  (([code]='C2' OR [code]='C1' OR [code]='B2' OR [code]='B1' OR [code]='A2' OR [code]='A1'))
GO
-- Khoi schema 143: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[content_classifications]  WITH CHECK ADD CHECK  (([classification_version]>=(0)))
GO
-- Khoi schema 144: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[content_classifications]  WITH CHECK ADD CHECK  (([level_basis]='CONFLICT' OR [level_basis]='NOT_APPLICABLE' OR [level_basis]='UNSPECIFIED' OR [level_basis]='UNREVIEWED' OR [level_basis]='EDITORIAL' OR [level_basis]='SOURCE'))
GO
-- Khoi schema 145: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_answer_claims]  WITH CHECK ADD  CONSTRAINT [CK_speaking_answer_claims_status] CHECK  (([status]=N'FAILED' OR [status]=N'SUCCEEDED' OR [status]=N'PROCESSING'))
GO
-- Khoi schema 146: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_answer_claims] CHECK CONSTRAINT [CK_speaking_answer_claims_status]
GO
-- Khoi schema 147: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_answer_claims]  WITH CHECK ADD  CONSTRAINT [CK_speaking_answer_response_version] CHECK  (([response_version] IS NULL OR [response_version]>(0)))
GO
-- Khoi schema 148: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_answer_claims] CHECK CONSTRAINT [CK_speaking_answer_response_version]
GO
-- Khoi schema 149: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_connections]  WITH CHECK ADD  CONSTRAINT [CK_speaking_connections_status] CHECK  (([status]=N'CLOSED' OR [status]=N'LIVE' OR [status]=N'ISSUED'))
GO
-- Khoi schema 150: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_connections] CHECK CONSTRAINT [CK_speaking_connections_status]
GO
-- Khoi schema 151: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_outbox]  WITH CHECK ADD  CONSTRAINT [CK_speaking_outbox_status] CHECK  (([status]=N'DEAD' OR [status]=N'DONE' OR [status]=N'PROCESSING' OR [status]=N'PUBLISHED' OR [status]=N'CLAIMED' OR [status]=N'PENDING'))
GO
-- Khoi schema 152: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_outbox] CHECK CONSTRAINT [CK_speaking_outbox_status]
GO
-- Khoi schema 153: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_provider_ledger]  WITH CHECK ADD  CONSTRAINT [CK_speaking_provider_ledger_calls] CHECK  (([calls]>=(0) AND [calls]<=(12)))
GO
-- Khoi schema 154: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_provider_ledger] CHECK CONSTRAINT [CK_speaking_provider_ledger_calls]
GO
-- Khoi schema 155: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_reports]  WITH CHECK ADD  CONSTRAINT [CK_speaking_reports_score] CHECK  (([practice_score] IS NULL OR [practice_score]>=(0) AND [practice_score]<=(100)))
GO
-- Khoi schema 156: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_reports] CHECK CONSTRAINT [CK_speaking_reports_score]
GO
-- Khoi schema 157: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_reports]  WITH CHECK ADD  CONSTRAINT [CK_speaking_reports_status] CHECK  (([status]=N'INSUFFICIENT' OR [status]=N'FAILED' OR [status]=N'COMPLETED' OR [status]=N'PENDING'))
GO
-- Khoi schema 158: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_reports] CHECK CONSTRAINT [CK_speaking_reports_status]
GO
-- Khoi schema 159: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_reservations]  WITH CHECK ADD  CONSTRAINT [CK_speaking_reservations_state] CHECK  (([state]=N'RELEASED' OR [state]=N'SETTLED' OR [state]=N'HELD'))
GO
-- Khoi schema 160: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_reservations] CHECK CONSTRAINT [CK_speaking_reservations_state]
GO
-- Khoi schema 161: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_runtime_settings]  WITH CHECK ADD  CONSTRAINT [CK_speaking_runtime_settings_quota] CHECK  (([daily_quota_seconds] IS NULL OR [daily_quota_seconds]>=(60) AND [daily_quota_seconds]<=(14400)))
GO
-- Khoi schema 162: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_runtime_settings] CHECK CONSTRAINT [CK_speaking_runtime_settings_quota]
GO
-- Khoi schema 163: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_runtime_settings]  WITH CHECK ADD  CONSTRAINT [CK_speaking_runtime_settings_retention] CHECK  (([retention_days] IS NULL OR [retention_days]>=(1) AND [retention_days]<=(365)))
GO
-- Khoi schema 164: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_runtime_settings] CHECK CONSTRAINT [CK_speaking_runtime_settings_retention]
GO
-- Khoi schema 165: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_runtime_settings]  WITH CHECK ADD  CONSTRAINT [CK_speaking_runtime_settings_singleton] CHECK  (([id]=(1)))
GO
-- Khoi schema 166: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_runtime_settings] CHECK CONSTRAINT [CK_speaking_runtime_settings_singleton]
GO
-- Khoi schema 167: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_scenario_versions]  WITH CHECK ADD  CONSTRAINT [CK_speaking_version_content_json] CHECK  ((isjson([content_json])=(1)))
GO
-- Khoi schema 168: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_scenario_versions] CHECK CONSTRAINT [CK_speaking_version_content_json]
GO
-- Khoi schema 169: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_scenario_versions]  WITH CHECK ADD  CONSTRAINT [CK_speaking_versions_lesson_mode] CHECK  (([lesson_mode]=N'TOPIC' OR [lesson_mode]=N'ROLEPLAY'))
GO
-- Khoi schema 170: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_scenario_versions] CHECK CONSTRAINT [CK_speaking_versions_lesson_mode]
GO
-- Khoi schema 171: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_scenarios]  WITH CHECK ADD  CONSTRAINT [CK_speaking_content_json] CHECK  ((isjson([content_json])=(1) AND [draft_revision]>(0) AND ([published_revision] IS NULL OR [published_revision]>(0))))
GO
-- Khoi schema 172: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_scenarios] CHECK CONSTRAINT [CK_speaking_content_json]
GO
-- Khoi schema 173: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_scenarios]  WITH CHECK ADD  CONSTRAINT [CK_speaking_scenarios_lesson_mode] CHECK  (([lesson_mode]=N'TOPIC' OR [lesson_mode]=N'ROLEPLAY'))
GO
-- Khoi schema 174: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_scenarios] CHECK CONSTRAINT [CK_speaking_scenarios_lesson_mode]
GO
-- Khoi schema 175: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_scenarios]  WITH CHECK ADD  CONSTRAINT [CK_speaking_scenarios_level] CHECK  (([level]=N'C2' OR [level]=N'C1' OR [level]=N'B2' OR [level]=N'B1' OR [level]=N'A2' OR [level]=N'A1'))
GO
-- Khoi schema 176: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_scenarios] CHECK CONSTRAINT [CK_speaking_scenarios_level]
GO
-- Khoi schema 177: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_scenarios]  WITH CHECK ADD  CONSTRAINT [CK_speaking_scenarios_status] CHECK  (([status]=N'ARCHIVED' OR [status]=N'PUBLISHED' OR [status]=N'DRAFT'))
GO
-- Khoi schema 178: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_scenarios] CHECK CONSTRAINT [CK_speaking_scenarios_status]
GO
-- Khoi schema 179: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_sessions]  WITH CHECK ADD  CONSTRAINT [CK_speaking_hint_count] CHECK  (([hint_count]>=(0) AND [hint_count]<=(5)))
GO
-- Khoi schema 180: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_sessions] CHECK CONSTRAINT [CK_speaking_hint_count]
GO
-- Khoi schema 181: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_sessions]  WITH CHECK ADD  CONSTRAINT [CK_speaking_sessions_lesson_binding] CHECK  (([lesson_mode]=N'FREE_TALK' AND [scenario_id] IS NULL AND [scenario_version] IS NULL OR ([lesson_mode]=N'TOPIC' OR [lesson_mode]=N'ROLEPLAY') AND [scenario_id] IS NOT NULL AND [scenario_version] IS NOT NULL))
GO
-- Khoi schema 182: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_sessions] CHECK CONSTRAINT [CK_speaking_sessions_lesson_binding]
GO
-- Khoi schema 183: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_sessions]  WITH CHECK ADD  CONSTRAINT [CK_speaking_sessions_lesson_mode] CHECK  (([lesson_mode]=N'FREE_TALK' OR [lesson_mode]=N'TOPIC' OR [lesson_mode]=N'ROLEPLAY'))
GO
-- Khoi schema 184: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_sessions] CHECK CONSTRAINT [CK_speaking_sessions_lesson_mode]
GO
-- Khoi schema 185: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_sessions]  WITH CHECK ADD  CONSTRAINT [CK_speaking_sessions_mode] CHECK  (([mode]=N'TURN_BASED' OR [mode]=N'REALTIME'))
GO
-- Khoi schema 186: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_sessions] CHECK CONSTRAINT [CK_speaking_sessions_mode]
GO
-- Khoi schema 187: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_sessions]  WITH CHECK ADD  CONSTRAINT [CK_speaking_sessions_purpose] CHECK  (([purpose]=N'ADMIN_TEST' OR [purpose]=N'LEARNER'))
GO
-- Khoi schema 188: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_sessions] CHECK CONSTRAINT [CK_speaking_sessions_purpose]
GO
-- Khoi schema 189: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_sessions]  WITH CHECK ADD  CONSTRAINT [CK_speaking_sessions_status] CHECK  (([status]=N'EXPIRED' OR [status]=N'CANCELLED' OR [status]=N'SCORING_FAILED' OR [status]=N'COMPLETED' OR [status]=N'SCORING' OR [status]=N'FINISHING' OR [status]=N'IN_PROGRESS' OR [status]=N'READY' OR [status]=N'CREATED'))
GO
-- Khoi schema 190: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_sessions] CHECK CONSTRAINT [CK_speaking_sessions_status]
GO
-- Khoi schema 191: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_sessions]  WITH CHECK ADD  CONSTRAINT [CK_speaking_sessions_support] CHECK  (([support_mode]=N'HINTS' OR [support_mode]=N'MINIMAL'))
GO
-- Khoi schema 192: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_sessions] CHECK CONSTRAINT [CK_speaking_sessions_support]
GO
-- Khoi schema 193: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_transcriptions]  WITH CHECK ADD  CONSTRAINT [CK_speaking_transcriptions_status] CHECK  (([status]=N'FAILED' OR [status]=N'SUCCEEDED' OR [status]=N'PROCESSING'))
GO
-- Khoi schema 194: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_transcriptions] CHECK CONSTRAINT [CK_speaking_transcriptions_status]
GO
-- Khoi schema 195: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_transcriptions]  WITH CHECK ADD  CONSTRAINT [CK_speaking_transcriptions_text] CHECK  (([status]<>N'SUCCEEDED' OR [transcript] IS NOT NULL AND len([transcript])>(0)))
GO
-- Khoi schema 196: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_transcriptions] CHECK CONSTRAINT [CK_speaking_transcriptions_text]
GO
-- Khoi schema 197: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_turns]  WITH CHECK ADD  CONSTRAINT [CK_speaking_turn_feedback] CHECK  (([feedback_json] IS NULL OR isjson([feedback_json])=(1)))
GO
-- Khoi schema 198: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_turns] CHECK CONSTRAINT [CK_speaking_turn_feedback]
GO
-- Khoi schema 199: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_turns]  WITH CHECK ADD  CONSTRAINT [CK_speaking_turns_input] CHECK  (([input_mode]=N'SYSTEM' OR [input_mode]=N'REALTIME' OR [input_mode]=N'TEXT' OR [input_mode]=N'VOICE'))
GO
-- Khoi schema 200: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_turns] CHECK CONSTRAINT [CK_speaking_turns_input]
GO
-- Khoi schema 201: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_turns]  WITH CHECK ADD  CONSTRAINT [CK_speaking_turns_role] CHECK  (([role]=N'SYSTEM' OR [role]=N'ASSISTANT' OR [role]=N'USER'))
GO
-- Khoi schema 202: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_turns] CHECK CONSTRAINT [CK_speaking_turns_role]
GO
-- Khoi schema 203: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_usage_logs]  WITH CHECK ADD  CONSTRAINT [CK_speaking_usage_cost] CHECK  (([estimated_cost_usd] IS NULL OR [estimated_cost_usd]>=(0)))
GO
-- Khoi schema 204: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_usage_logs] CHECK CONSTRAINT [CK_speaking_usage_cost]
GO
-- Khoi schema 205: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_usage_logs]  WITH CHECK ADD  CONSTRAINT [CK_speaking_usage_lesson_mode] CHECK  (([lesson_mode]=N'FREE_TALK' OR [lesson_mode]=N'TOPIC' OR [lesson_mode]=N'ROLEPLAY'))
GO
-- Khoi schema 206: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_usage_logs] CHECK CONSTRAINT [CK_speaking_usage_lesson_mode]
GO
-- Khoi schema 207: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_usage_logs]  WITH CHECK ADD  CONSTRAINT [CK_speaking_usage_purpose] CHECK  (([purpose]=N'ADMIN_TEST' OR [purpose]=N'LEARNER'))
GO
-- Khoi schema 208: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_usage_logs] CHECK CONSTRAINT [CK_speaking_usage_purpose]
GO
-- Khoi schema 209: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_usage_logs]  WITH CHECK ADD  CONSTRAINT [CK_speaking_usage_session_mode] CHECK  (([session_mode]=N'TURN_BASED' OR [session_mode]=N'REALTIME'))
GO
-- Khoi schema 210: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_usage_logs] CHECK CONSTRAINT [CK_speaking_usage_session_mode]
GO
-- Khoi schema 211: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_usage_logs]  WITH CHECK ADD  CONSTRAINT [CK_speaking_usage_stage] CHECK  (([stage]=N'REALTIME_GRANT' OR [stage]=N'TTS' OR [stage]=N'LLM_REPORT' OR [stage]=N'LLM_REALTIME_EVAL' OR [stage]=N'LLM_TURN' OR [stage]=N'STT'))
GO
-- Khoi schema 212: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_usage_logs] CHECK CONSTRAINT [CK_speaking_usage_stage]
GO
-- Khoi schema 213: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_usage_logs]  WITH CHECK ADD  CONSTRAINT [CK_speaking_usage_status] CHECK  (([status]=N'FAILED' OR [status]=N'SUCCEEDED'))
GO
-- Khoi schema 214: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_usage_logs] CHECK CONSTRAINT [CK_speaking_usage_status]
GO
-- Khoi schema 215: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_usage_logs]  WITH CHECK ADD  CONSTRAINT [CK_speaking_usage_unit_type] CHECK  (([unit_type]=N'CONNECTION' OR [unit_type]=N'CHARS' OR [unit_type]=N'TOKENS' OR [unit_type]=N'AUDIO_BYTES'))
GO
-- Khoi schema 216: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_usage_logs] CHECK CONSTRAINT [CK_speaking_usage_unit_type]
GO
-- Khoi schema 217: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_usage_logs]  WITH CHECK ADD  CONSTRAINT [CK_speaking_usage_units] CHECK  (([input_units]>=(0) AND [output_units]>=(0) AND [duration_ms]>=(0)))
GO
-- Khoi schema 218: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[speaking_usage_logs] CHECK CONSTRAINT [CK_speaking_usage_units]
GO
-- Tam tat FK/CHECK cua dbo.cefr_levels de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[cefr_levels] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.content_classification_audit de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[content_classification_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.content_classifications de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[content_classifications] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.content_learning_goals de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[content_learning_goals] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.learning_goals de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[learning_goals] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.module_topic_audit de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[module_topic_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.module_topics de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[module_topics] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.speaking_active_slots de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[speaking_active_slots] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.speaking_admin_audit de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[speaking_admin_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.speaking_answer_claims de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[speaking_answer_claims] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.speaking_connections de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[speaking_connections] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.speaking_event_receipts de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[speaking_event_receipts] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.speaking_outbox de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[speaking_outbox] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.speaking_provider_ledger de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[speaking_provider_ledger] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.speaking_reports de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[speaking_reports] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.speaking_reservations de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[speaking_reservations] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.speaking_runtime_settings de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[speaking_runtime_settings] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.speaking_scenario_versions de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[speaking_scenario_versions] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.speaking_scenarios de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[speaking_scenarios] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.speaking_sessions de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[speaking_sessions] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.speaking_transcriptions de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[speaking_transcriptions] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.speaking_turns de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[speaking_turns] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.speaking_usage_logs de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[speaking_usage_logs] NOCHECK CONSTRAINT ALL;
GO
-- Nap [dbo].[cefr_levels]: 6 dong CATALOG; khong lay tai khoan, token, payment hay provider secret.
INSERT [dbo].[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES(N'A1',1,N'Sơ cấp',N'Beginner',N'Hiểu và dùng các cách diễn đạt rất cơ bản trong tình huống quen thuộc.',N'Understands and uses very basic expressions in familiar situations.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
INSERT [dbo].[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES(N'A2',2,N'Cơ bản',N'Elementary',N'Giao tiếp đơn giản về nhu cầu trực tiếp và các hoạt động thường ngày.',N'Communicates simply about immediate needs and routine activities.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
INSERT [dbo].[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES(N'B1',3,N'Trung cấp',N'Intermediate',N'Hiểu ý chính và xử lý nhiều tình huống quen thuộc trong học tập, công việc và đời sống.',N'Understands main points and handles many familiar study, work and everyday situations.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
INSERT [dbo].[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES(N'B2',4,N'Trung cấp cao',N'Upper-intermediate',N'Hiểu nội dung phức tạp và tương tác tương đối tự nhiên, trình bày quan điểm rõ ràng.',N'Understands complex content, interacts with relative fluency and explains viewpoints clearly.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
INSERT [dbo].[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES(N'C1',5,N'Nâng cao',N'Advanced',N'Sử dụng ngôn ngữ linh hoạt, hiệu quả với nội dung dài, phức tạp và hàm ý.',N'Uses language flexibly and effectively with extended, complex and implicit content.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
INSERT [dbo].[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES(N'C2',6,N'Thành thạo',N'Proficient',N'Hiểu gần như mọi nội dung và diễn đạt chính xác các sắc thái tinh tế.',N'Understands virtually all content and expresses fine shades of meaning precisely.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
GO
-- Nap [dbo].[content_classifications]: 8 dong CATALOG; khong lay tai khoan, token, payment hay provider secret.
INSERT [dbo].[content_classifications]([content_kind],[content_id],[level_basis],[evidence],[reviewed_level],[classification_version]) VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000001',N'EDITORIAL',N'Giữ mức mục tiêu do biên tập viên khai báo trong tình huống. Không dùng điểm luyện tập để chứng nhận CEFR; không sửa phiên bản đã xuất bản hoặc báo cáo cũ.',N'A2',0);
INSERT [dbo].[content_classifications]([content_kind],[content_id],[level_basis],[evidence],[reviewed_level],[classification_version]) VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000002',N'EDITORIAL',N'Giữ mức mục tiêu do biên tập viên khai báo trong tình huống. Không dùng điểm luyện tập để chứng nhận CEFR; không sửa phiên bản đã xuất bản hoặc báo cáo cũ.',N'A2',0);
INSERT [dbo].[content_classifications]([content_kind],[content_id],[level_basis],[evidence],[reviewed_level],[classification_version]) VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000003',N'EDITORIAL',N'Giữ mức mục tiêu do biên tập viên khai báo trong tình huống. Không dùng điểm luyện tập để chứng nhận CEFR; không sửa phiên bản đã xuất bản hoặc báo cáo cũ.',N'B1',0);
INSERT [dbo].[content_classifications]([content_kind],[content_id],[level_basis],[evidence],[reviewed_level],[classification_version]) VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000004',N'EDITORIAL',N'Giữ mức mục tiêu do biên tập viên khai báo trong tình huống. Không dùng điểm luyện tập để chứng nhận CEFR; không sửa phiên bản đã xuất bản hoặc báo cáo cũ.',N'B2',0);
INSERT [dbo].[content_classifications]([content_kind],[content_id],[level_basis],[evidence],[reviewed_level],[classification_version]) VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000005',N'EDITORIAL',N'Giữ mức mục tiêu do biên tập viên khai báo trong tình huống. Không dùng điểm luyện tập để chứng nhận CEFR; không sửa phiên bản đã xuất bản hoặc báo cáo cũ.',N'C1',0);
INSERT [dbo].[content_classifications]([content_kind],[content_id],[level_basis],[evidence],[reviewed_level],[classification_version]) VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000006',N'EDITORIAL',N'Giữ mức mục tiêu do biên tập viên khai báo trong tình huống. Không dùng điểm luyện tập để chứng nhận CEFR; không sửa phiên bản đã xuất bản hoặc báo cáo cũ.',N'A1',0);
INSERT [dbo].[content_classifications]([content_kind],[content_id],[level_basis],[evidence],[reviewed_level],[classification_version]) VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000007',N'EDITORIAL',N'Giữ mức mục tiêu do biên tập viên khai báo trong tình huống. Không dùng điểm luyện tập để chứng nhận CEFR; không sửa phiên bản đã xuất bản hoặc báo cáo cũ.',N'B1',0);
INSERT [dbo].[content_classifications]([content_kind],[content_id],[level_basis],[evidence],[reviewed_level],[classification_version]) VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000008',N'EDITORIAL',N'Giữ mức mục tiêu do biên tập viên khai báo trong tình huống. Không dùng điểm luyện tập để chứng nhận CEFR; không sửa phiên bản đã xuất bản hoặc báo cáo cũ.',N'B2',0);
GO
-- Nap [dbo].[content_learning_goals]: 11 dong CATALOG; khong lay tai khoan, token, payment hay provider secret.
INSERT [dbo].[content_learning_goals]([content_kind],[content_id],[goal_code]) VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000001',N'COMMUNICATION');
INSERT [dbo].[content_learning_goals]([content_kind],[content_id],[goal_code]) VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000002',N'COMMUNICATION');
INSERT [dbo].[content_learning_goals]([content_kind],[content_id],[goal_code]) VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000003',N'COMMUNICATION');
INSERT [dbo].[content_learning_goals]([content_kind],[content_id],[goal_code]) VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000004',N'COMMUNICATION');
INSERT [dbo].[content_learning_goals]([content_kind],[content_id],[goal_code]) VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000004',N'WORKPLACE');
INSERT [dbo].[content_learning_goals]([content_kind],[content_id],[goal_code]) VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000005',N'COMMUNICATION');
INSERT [dbo].[content_learning_goals]([content_kind],[content_id],[goal_code]) VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000005',N'WORKPLACE');
INSERT [dbo].[content_learning_goals]([content_kind],[content_id],[goal_code]) VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000006',N'COMMUNICATION');
INSERT [dbo].[content_learning_goals]([content_kind],[content_id],[goal_code]) VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000007',N'COMMUNICATION');
INSERT [dbo].[content_learning_goals]([content_kind],[content_id],[goal_code]) VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000008',N'COMMUNICATION');
INSERT [dbo].[content_learning_goals]([content_kind],[content_id],[goal_code]) VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000008',N'WORKPLACE');
GO
-- Nap [dbo].[learning_goals]: 5 dong CATALOG; khong lay tai khoan, token, payment hay provider secret.
INSERT [dbo].[learning_goals]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en]) VALUES(N'COMMUNICATION',2,N'Giao tiếp',N'Communication',N'Luyện giao tiếp trong các tình huống thực tế.',N'Practises communication in real-life situations.');
INSERT [dbo].[learning_goals]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en]) VALUES(N'GENERAL',1,N'Tiếng Anh tổng quát',N'General English',N'Phát triển tiếng Anh nền tảng theo kỹ năng.',N'Develops general English across language skills.');
INSERT [dbo].[learning_goals]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en]) VALUES(N'IELTS',5,N'IELTS',N'IELTS',N'Nội dung hướng tới IELTS; không tự gán band điểm hoặc mức CEFR.',N'IELTS-oriented content; no automatic band or CEFR assignment.');
INSERT [dbo].[learning_goals]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en]) VALUES(N'TOEIC',4,N'TOEIC',N'TOEIC',N'Nội dung hướng tới TOEIC; không tự quy đổi sang CEFR hoặc điểm mục tiêu.',N'TOEIC-oriented content; no automatic CEFR or target-score conversion.');
INSERT [dbo].[learning_goals]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en]) VALUES(N'WORKPLACE',3,N'Tiếng Anh công việc',N'Workplace English',N'Tiếng Anh phục vụ công việc và môi trường nghề nghiệp.',N'English for work and professional situations.');
GO
-- Nap [dbo].[module_topics]: 5 dong CATALOG; khong lay tai khoan, token, payment hay provider secret.
SET IDENTITY_INSERT [dbo].[module_topics] ON;
INSERT [dbo].[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES(1,N'Du lịch',N'Travel',N'du-lich-8eae3849c75540bcaa800e1fb5cd44a0',N'Sân bay, khách sạn và những chuyến đi.',1,4,N'2026-11-18T19:02:45.3100730+00:00');
INSERT [dbo].[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES(2,N'Đời sống',N'Daily Life',N'doi-song',N'Các tình huống giao tiếp hằng ngày: quán cà phê, mua sắm, sinh hoạt.',1,1,N'2026-11-26T13:46:10.1200440+07:00');
INSERT [dbo].[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES(3,N'Công việc',N'Work & Career',N'cong-viec',N'Phỏng vấn xin việc, họp nhóm, thuyết trình và cân bằng công việc.',1,1,N'2026-11-26T13:46:10.1206010+07:00');
INSERT [dbo].[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES(4,N'Sức khỏe',N'Health',N'suc-khoe',N'Khám bệnh, hiệu thuốc, lối sống lành mạnh và thể chất.',1,1,N'2026-11-26T13:46:10.1206010+07:00');
INSERT [dbo].[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES(5,N'Công nghệ & Xã hội',N'Technology & Society',N'cong-nghe',N'Trí tuệ nhân tạo, làm việc số và các thảo luận chuyên sâu.',1,1,N'2026-11-26T13:46:10.1206010+07:00');
SET IDENTITY_INSERT [dbo].[module_topics] OFF;
GO
-- Nap [dbo].[speaking_runtime_settings]: 1 dong SANITIZED; khong lay tai khoan, token, payment hay provider secret.
INSERT [dbo].[speaking_runtime_settings]([id],[catalog_enabled],[new_sessions_enabled],[realtime_enabled],[webrtc_enabled],[turn_based_enabled],[reports_enabled],[topic_speaking_enabled],[free_talk_enabled],[numeric_rubric_enabled],[live_objective_eval_enabled],[daily_quota_seconds],[retention_days],[default_voice],[updated_by],[updated_at],[row_version],[text_base_url],[text_model],[text_api_key],[realtime_base_url],[realtime_model],[realtime_api_key]) VALUES(1,1,1,1,1,1,1,1,1,1,1,3200,30,N'Aoede',N'bootstrap',N'2026-11-30T03:53:04.8719320',25,NULL,N'gpt-6.1-sol',NULL,NULL,N'gemini-2.5-flash-native-audio-preview-12-2025',NULL);
GO
-- Nap [dbo].[speaking_scenario_versions]: 8 dong CATALOG; khong lay tai khoan, token, payment hay provider secret.
INSERT [dbo].[speaking_scenario_versions]([scenario_id],[version_no],[level],[title],[summary],[learner_role],[partner_role],[background],[opening],[goals_json],[topic_ids_json],[prompt_version],[published_at],[content_json],[lesson_mode]) VALUES(N'48ca0000-0000-4000-8000-000000000001',1,N'A2',N'Ordering at a café',N'Order a drink and a snack, ask the price, and practise polite English.',N'A customer',N'A café server',N'You are visiting a small café. Order a drink and a snack, ask the price, and say thank you.',N'Hello! What would you like to order?',N'["Order a drink politely","Ask the price","Thank the café server"]',N'[2]',N'speaking-conversation-v1',N'2026-11-23T19:13:19.3393359',N'{
  "learnerBrief": "Bạn đang ghé một quán cà phê nhỏ vào buổi sáng. Hãy gọi đồ uống yêu thích, chọn kích cỡ hoặc tùy chọn phù hợp, hỏi giá tiền và cảm ơn nhân viên một cách lịch sự.",
  "estimatedMinutes": 5,
  "objectives": [
    {"id": "order_drink", "title": "Order a drink politely", "criteria": "Learner clearly requests a specific drink using polite phrasing or clear intent.", "required": true},
    {"id": "ask_price", "title": "Ask the price", "criteria": "Learner asks how much their order costs or checks the total price.", "required": true},
    {"id": "thank_server", "title": "Thank the café server", "criteria": "Learner expresses thanks politely before finishing the transaction.", "required": true}
  ],
  "vocabulary": ["iced latte", "americano", "oat milk", "medium", "large", "for here", "to go", "croissant"],
  "samplePhrases": ["Could I have a medium iced latte, please?", "How much is the total?", "Thank you so much, have a great day!"],
  "constraints": ["Ask one short question at a time", "Keep sentences natural and friendly at A2 level", "Offer a small snack or size option naturally"],
  "assessmentNotes": "Accept any natural polite drink request. Minor grammar or ASR near-misses should be coached gently without failing a clearly understood goal.",
  "questions": []
}',N'ROLEPLAY');
INSERT [dbo].[speaking_scenario_versions]([scenario_id],[version_no],[level],[title],[summary],[learner_role],[partner_role],[background],[opening],[goals_json],[topic_ids_json],[prompt_version],[published_at],[content_json],[lesson_mode]) VALUES(N'48ca0000-0000-4000-8000-000000000002',1,N'A2',N'Hotel Check-in',N'Confirm your reservation, request a quiet room, and ask about hotel amenities.',N'Hotel guest',N'Hotel receptionist',N'You have just arrived at Riverside Boutique Hotel in the afternoon. Your reservation is for two nights in a standard double room. Breakfast is served from 7:00 to 10:00 AM.',N'Good afternoon! Welcome to Riverside Hotel. How may I help you today?',N'["Confirm your reservation details","Request a room preference","Ask about breakfast or Wi-Fi"]',N'[1]',N'speaking-conversation-v1',N'2026-11-26T06:46:10.1524158',N'{
  "learnerBrief": "Bạn vừa đến khách sạn sau chuyến bay dài. Hãy xác nhận đặt phòng, hỏi mật khẩu Wi-Fi hoặc giờ ăn sáng và đề nghị một phòng yên tĩnh nếu có thể.",
  "estimatedMinutes": 5,
  "objectives": [
    {"id": "confirm_booking", "title": "Confirm your reservation details", "criteria": "Learner provides their name or booking details to check in.", "required": true},
    {"id": "room_preference", "title": "Request a room preference", "criteria": "Learner politely asks for a quiet room, high floor, or specific preference.", "required": true},
    {"id": "ask_amenity", "title": "Ask about breakfast or Wi-Fi", "criteria": "Learner asks about breakfast hours, Wi-Fi access, or check-out time.", "required": true}
  ],
  "vocabulary": ["reservation", "check-in", "quiet room", "key card", "breakfast buffet", "Wi-Fi password", "check-out"],
  "samplePhrases": ["Hi, I have a reservation under the name...", "Would it be possible to get a quiet room?", "What time is breakfast served?"],
  "constraints": ["Be welcoming and concise at A2 level", "Ask one check-in question at a time", "Confirm room number and breakfast hours clearly"],
  "assessmentNotes": "Focus on polite requests and clear communication of travel needs.",
  "questions": []
}',N'ROLEPLAY');
INSERT [dbo].[speaking_scenario_versions]([scenario_id],[version_no],[level],[title],[summary],[learner_role],[partner_role],[background],[opening],[goals_json],[topic_ids_json],[prompt_version],[published_at],[content_json],[lesson_mode]) VALUES(N'48ca0000-0000-4000-8000-000000000003',1,N'B1',N'At the Doctor''s Clinic',N'Explain your symptoms, answer follow-up health questions, and confirm treatment instructions.',N'Patient',N'General practitioner',N'You are visiting a neighborhood clinic because you have not felt well for a few days. The doctor needs to understand your symptoms, duration, and any medication allergies before recommending rest and treatment.',N'Hello! Please have a seat. What brings you into the clinic today?',N'["Describe your symptoms clearly","Explain when symptoms started","Ask about medicine or recovery advice"]',N'[4]',N'speaking-conversation-v1',N'2026-11-26T06:46:10.1524158',N'{
  "learnerBrief": "Bạn đi khám vì bị đau họng và hơi sốt vài ngày gần đây. Hãy mô tả triệu chứng, trả lời câu hỏi của bác sĩ về thời gian và dị ứng, sau đó hỏi cách uống thuốc và nghỉ ngơi.",
  "estimatedMinutes": 8,
  "objectives": [
    {"id": "describe_symptoms", "title": "Describe your symptoms clearly", "criteria": "Learner describes at least two symptoms or clearly explains how they feel.", "required": true},
    {"id": "explain_duration", "title": "Explain when symptoms started", "criteria": "Learner states how long they have had the symptoms or how they progressed.", "required": true},
    {"id": "ask_treatment", "title": "Ask about medicine or recovery advice", "criteria": "Learner asks how to take prescribed medicine or what to do to recover.", "required": true}
  ],
  "vocabulary": ["sore throat", "mild fever", "cough", "allergy", "prescription", "dosage", "rest", "side effects"],
  "samplePhrases": ["I have had a sore throat and a mild fever for three days.", "I am not allergic to any medication.", "How many times a day should I take this?"],
  "constraints": ["Stay empathetic, calm, and clear at B1 level", "Ask one follow-up medical question at a time", "Keep advice safe and generic for roleplay practice"],
  "assessmentNotes": "Reward accurate present perfect / past time expressions for symptom duration and clear clarifying questions.",
  "questions": []
}',N'ROLEPLAY');
INSERT [dbo].[speaking_scenario_versions]([scenario_id],[version_no],[level],[title],[summary],[learner_role],[partner_role],[background],[opening],[goals_json],[topic_ids_json],[prompt_version],[published_at],[content_json],[lesson_mode]) VALUES(N'48ca0000-0000-4000-8000-000000000004',1,N'B2',N'Job Interview: Hiring Manager Round',N'Introduce your experience, explain how you solved a real challenge, and ask insightful questions.',N'Job candidate',N'Hiring manager',N'You are interviewing for a mid-level specialist role at an international tech company. The hiring manager wants to understand your background, problem-solving style, and curiosity about the team.',N'Thanks for joining today! To kick things off, could you walk me through your background and what drew you to this role?',N'["Summarize your relevant experience","Describe a problem you solved","Ask a thoughtful question about the role"]',N'[3]',N'speaking-conversation-v1',N'2026-11-26T06:46:10.1534160',N'{
  "learnerBrief": "Bạn đang tham gia vòng phỏng vấn với Quản lý tuyển dụng. Hãy giới thiệu ngắn gọn kinh nghiệm, chia sẻ một thử thách thực tế bạn từng giải quyết theo hướng kết quả và đặt một câu hỏi thông minh về đội nhóm.",
  "estimatedMinutes": 10,
  "objectives": [
    {"id": "intro_background", "title": "Summarize your relevant experience", "criteria": "Learner introduces their background, key skills, or recent role clearly.", "required": true},
    {"id": "share_challenge", "title": "Describe a problem you solved", "criteria": "Learner explains a concrete project challenge, their action, and the outcome.", "required": true},
    {"id": "ask_interviewer", "title": "Ask a thoughtful question about the role", "criteria": "Learner asks a meaningful question about team culture, priorities, or expectations.", "required": true}
  ],
  "vocabulary": ["cross-functional", "ownership", "trade-off", "deliverable", "deadline", "scalable", "collaboration", "impact"],
  "samplePhrases": ["In my previous role, I focused primarily on...", "One challenging situation was when...", "What does success look like in the first 90 days?"],
  "constraints": ["Conduct a realistic, professional B2 interview", "Ask one focused behavioral question at a time", "Probe briefly for concrete outcomes without lecturing"],
  "assessmentNotes": "Evaluate structure, clarity, professional register, and tense consistency when recounting past achievements.",
  "questions": []
}',N'ROLEPLAY');
INSERT [dbo].[speaking_scenario_versions]([scenario_id],[version_no],[level],[title],[summary],[learner_role],[partner_role],[background],[opening],[goals_json],[topic_ids_json],[prompt_version],[published_at],[content_json],[lesson_mode]) VALUES(N'48ca0000-0000-4000-8000-000000000005',1,N'C1',N'Pitching an AI Feature to Stakeholders',N'Present a product proposal, handle tough cost and quality pushback, and align on a pilot.',N'Product lead',N'VP of Product',N'You are pitching a new AI coaching feature during a quarterly roadmap review. The VP of Product is interested in learner outcomes but cautious about inference cost, latency, and hallucination risks.',N'I saw your proposal for adding live AI coaching to the roadmap. Give me the short version: why should we prioritize this quarter over core reliability work?',N'["Articulate clear user value","Address cost or risk pushback","Propose a measurable pilot plan"]',N'[5]',N'speaking-conversation-v1',N'2026-11-26T06:46:10.1589111',N'{
  "learnerBrief": "Bạn là người đề xuất tích hợp tính năng AI vào sản phẩm học tập. Hãy trình bày giá trị cốt lõi cho người dùng, giải đáp phản biện về chi phí/rủi ro từ Giám đốc sản phẩm và đề xuất kế hoạch thử nghiệm (pilot) có thể đo lường.",
  "estimatedMinutes": 10,
  "objectives": [
    {"id": "articulate_value", "title": "Articulate clear user value", "criteria": "Learner clearly explains the problem solved and value created for users.", "required": true},
    {"id": "address_tradeoffs", "title": "Address cost or risk pushback", "criteria": "Learner responds constructively to concerns about cost, accuracy, or privacy.", "required": true},
    {"id": "propose_pilot", "title": "Propose a measurable pilot plan", "criteria": "Learner outlines a bounded rollout or concrete success metric to validate the feature.", "required": true}
  ],
  "vocabulary": ["value proposition", "guardrails", "latency", "unit economics", "phased rollout", "retention", "trade-off", "benchmark"],
  "samplePhrases": ["The core problem we are solving is...", "To keep operating costs predictable, we can...", "I propose running a two-week pilot with a clear retention metric."],
  "constraints": ["Play a sharp but constructive VP of Product at C1 level", "Challenge one assumption at a time (cost, quality, or privacy)", "Keep turns concise so the learner does most of the speaking"],
  "assessmentNotes": "Expect nuanced hedging, persuasive signposting, and precise vocabulary appropriate for executive C1 communication.",
  "questions": []
}',N'ROLEPLAY');
INSERT [dbo].[speaking_scenario_versions]([scenario_id],[version_no],[level],[title],[summary],[learner_role],[partner_role],[background],[opening],[goals_json],[topic_ids_json],[prompt_version],[published_at],[content_json],[lesson_mode]) VALUES(N'48ca0000-0000-4000-8000-000000000006',1,N'A1',N'My Daily Routine',N'Answer 3 guided questions about your morning, daytime, and evening habits.',N'Speaker',N'Speaking coach',N'A beginner-friendly Topic Speaking practice about everyday habits, schedules, and simple free-time activities.',N'What time do you usually wake up, and what is the first thing you do in the morning?',N'["Share your morning routine","Describe your work or study day","Talk about how you relax in the evening"]',N'[2]',N'speaking-conversation-v1',N'2026-11-26T06:46:10.1589111',N'{
  "learnerBrief": "Trả lời lần lượt 3 câu hỏi ngắn về thói quen sinh hoạt mỗi ngày của bạn. Nói tự nhiên bằng thì hiện tại đơn và chuyển sang câu tiếp theo khi bạn đã trả lời xong.",
  "estimatedMinutes": 5,
  "objectives": [
    {"id": "morning_habit", "title": "Share your morning routine", "criteria": "Learner states what time they wake up or mentions at least one morning activity.", "required": true},
    {"id": "daytime_activity", "title": "Describe your work or study day", "criteria": "Learner describes what they usually do during the day.", "required": true},
    {"id": "evening_unwind", "title": "Talk about how you relax in the evening", "criteria": "Learner mentions an evening habit or bedtime routine.", "required": true}
  ],
  "vocabulary": ["wake up", "brush my teeth", "commute", "have lunch", "go for a walk", "cook dinner", "go to bed"],
  "samplePhrases": ["I usually wake up around 7 a.m.", "During the day, I work at my computer.", "In the evening, I like to read or watch a short show."],
  "constraints": ["Use warm, simple A1 English", "Stay strictly on the current question and ask at most one gentle follow-up", "Never jump ahead to future topic questions"],
  "assessmentNotes": "Encourage basic present simple sentences and time expressions (at 7 a.m., in the morning, usually).",
  "questions": [
    {"id": "q1", "prompt": "What time do you usually wake up, and what is the first thing you do in the morning?", "followUps": ["Do you drink coffee or tea in the morning?"], "targetSeconds": 60},
    {"id": "q2", "prompt": "What do you normally do during the daytime on weekdays?", "followUps": ["What part of your day is the busiest?"], "targetSeconds": 60},
    {"id": "q3", "prompt": "How do you like to relax in the evening before going to sleep?", "followUps": ["What time do you usually go to bed?"], "targetSeconds": 60}
  ]
}',N'TOPIC');
INSERT [dbo].[speaking_scenario_versions]([scenario_id],[version_no],[level],[title],[summary],[learner_role],[partner_role],[background],[opening],[goals_json],[topic_ids_json],[prompt_version],[published_at],[content_json],[lesson_mode]) VALUES(N'48ca0000-0000-4000-8000-000000000007',1,N'B1',N'Memorable Travel Experiences',N'Practise storytelling across 3 topic questions about past trips, surprises, and dream destinations.',N'Speaker',N'Speaking examiner',N'A B1 Topic Speaking session focused on narrating past travel experiences, explaining challenges, and expressing future plans.',N'Tell me about one of the most memorable trips you have ever taken. Where did you go and who were you with?',N'["Describe a memorable past trip","Explain a travel challenge or surprise","Share a future dream destination"]',N'[1]',N'speaking-conversation-v1',N'2026-11-26T06:46:10.1599156',N'{
  "learnerBrief": "Luyện kể chuyện và nêu cảm nhận qua 3 câu hỏi nối tiếp về du lịch: chuyến đi đáng nhớ nhất, một sự cố bất ngờ và điểm đến mơ ước tiếp theo của bạn.",
  "estimatedMinutes": 8,
  "objectives": [
    {"id": "describe_trip", "title": "Describe a memorable past trip", "criteria": "Learner names a destination and explains what made the trip memorable using past tense.", "required": true},
    {"id": "handle_challenge", "title": "Explain a travel challenge or surprise", "criteria": "Learner recounts a small problem, surprise, or lesson learned while traveling.", "required": true},
    {"id": "future_destination", "title": "Share a future dream destination", "criteria": "Learner describes a place they want to visit next and gives at least one reason why.", "required": true}
  ],
  "vocabulary": ["itinerary", "scenery", "local cuisine", "delayed flight", "unforgettable", "off the beaten path", "souvenir"],
  "samplePhrases": ["One of the most memorable trips I ever took was to...", "What surprised me most was...", "If I had the chance, I would love to visit..."],
  "constraints": ["Keep follow-up questions engaging at B1 level", "Stay on the current topic question until the server advances", "Respond briefly so the learner practices extended answers"],
  "assessmentNotes": "Check past tense storytelling, descriptive adjectives, and clear cause-and-effect linking words.",
  "questions": [
    {"id": "q1", "prompt": "Tell me about one of the most memorable trips you have ever taken. Where did you go and who were you with?", "followUps": ["What was your favorite moment from that trip?"], "targetSeconds": 90},
    {"id": "q2", "prompt": "Have you ever faced an unexpected challenge or funny surprise while traveling? How did you handle it?", "followUps": ["What did you learn from that experience?"], "targetSeconds": 90},
    {"id": "q3", "prompt": "Which destination is at the top of your bucket list right now, and why do you want to visit it?", "followUps": ["What is the first thing you would do once you arrive?"], "targetSeconds": 90}
  ]
}',N'TOPIC');
INSERT [dbo].[speaking_scenario_versions]([scenario_id],[version_no],[level],[title],[summary],[learner_role],[partner_role],[background],[opening],[goals_json],[topic_ids_json],[prompt_version],[published_at],[content_json],[lesson_mode]) VALUES(N'48ca0000-0000-4000-8000-000000000008',1,N'B2',N'Remote Work & Work-Life Balance',N'Discuss pros and cons of hybrid work, healthy boundaries, and the future of workplaces.',N'Speaker',N'Discussion facilitator',N'A B2 Topic Speaking module focused on structured argumentation, balanced comparisons, and workplace vocabulary.',N'Do you prefer working remotely, in an office, or in a hybrid setup? What are the main pros and cons for you?',N'["Compare remote and office work","Explain how to protect work-life balance","Express a reasoned opinion about the future"]',N'[3]',N'speaking-conversation-v1',N'2026-11-26T06:46:10.1599156',N'{
  "learnerBrief": "Thảo luận chuyên sâu qua 3 câu hỏi chủ đề về làm việc từ xa và cân bằng cuộc sống: trình bày quan điểm cá nhân, nêu ưu/nhược điểm và dự đoán xu hướng tương lai.",
  "estimatedMinutes": 10,
  "objectives": [
    {"id": "compare_work_styles", "title": "Compare remote and office work", "criteria": "Learner compares at least one advantage and one drawback of remote or hybrid work.", "required": true},
    {"id": "share_boundaries", "title": "Explain how to protect work-life balance", "criteria": "Learner gives concrete habits or boundaries that help stay productive without burnout.", "required": true},
    {"id": "predict_future", "title": "Express a reasoned opinion about the future", "criteria": "Learner states a clear opinion about how workplaces will evolve with supporting reasoning.", "required": true}
  ],
  "vocabulary": ["hybrid model", "deep focus", "burnout", "commute", "async communication", "boundaries", "flexibility", "team cohesion"],
  "samplePhrases": ["On the one hand, remote work saves hours of commuting...", "To avoid burnout, I make a point of...", "In the long run, I believe hybrid schedules will..."],
  "constraints": ["Facilitate a natural B2 discussion", "Stay on the active question and ask at most one probing follow-up", "Avoid giving long speeches yourself"],
  "assessmentNotes": "Assess opinion framing, contrast connectors (however, on the other hand, whereas), and precise workplace vocabulary.",
  "questions": [
    {"id": "q1", "prompt": "Do you prefer working remotely, in an office, or in a hybrid setup? What are the main pros and cons for you?", "followUps": ["Has your preference changed over the past few years?"], "targetSeconds": 120},
    {"id": "q2", "prompt": "What habits or boundaries help people stay productive without burning out when working from home?", "followUps": ["What is the biggest distraction you personally have to manage?"], "targetSeconds": 120},
    {"id": "q3", "prompt": "How do you think company culture and office spaces will evolve over the next five years?", "followUps": ["Do you think junior employees need more in-person mentoring?"], "targetSeconds": 120}
  ]
}',N'TOPIC');
GO
-- Nap [dbo].[speaking_scenarios]: 8 dong CATALOG; khong lay tai khoan, token, payment hay provider secret.
INSERT [dbo].[speaking_scenarios]([id],[slug],[status],[level],[title],[summary],[learner_role],[partner_role],[background],[opening],[goals_json],[topic_ids_json],[published_version],[created_at],[updated_at],[content_json],[draft_revision],[published_revision],[lesson_mode]) VALUES(N'48ca0000-0000-4000-8000-000000000001',N'local-preview-ordering-at-a-cafe',N'PUBLISHED',N'A2',N'Ordering at a café',N'Order a drink and a snack, ask the price, and practise polite English.',N'A customer',N'A café server',N'You are visiting a small café. Order a drink and a snack, ask the price, and say thank you.',N'Hello! What would you like to order?',N'["Order a drink politely","Ask the price"]',N'[2]',1,N'2026-11-23T19:09:53.0601481',N'2026-11-26T06:46:10.1514089',N'{
  "learnerBrief": "Bạn đang ghé một quán cà phê nhỏ vào buổi sáng. Hãy gọi đồ uống yêu thích, chọn kích cỡ hoặc tùy chọn phù hợp, hỏi giá tiền và cảm ơn nhân viên một cách lịch sự.",
  "estimatedMinutes": 5,
  "objectives": [
    {"id": "order_drink", "title": "Order a drink politely", "criteria": "Learner clearly requests a specific drink using polite phrasing or clear intent.", "required": true},
    {"id": "ask_price", "title": "Ask the price", "criteria": "Learner asks how much their order costs or checks the total price.", "required": true},
    {"id": "thank_server", "title": "Thank the café server", "criteria": "Learner expresses thanks politely before finishing the transaction.", "required": true}
  ],
  "vocabulary": ["iced latte", "americano", "oat milk", "medium", "large", "for here", "to go", "croissant"],
  "samplePhrases": ["Could I have a medium iced latte, please?", "How much is the total?", "Thank you so much, have a great day!"],
  "constraints": ["Ask one short question at a time", "Keep sentences natural and friendly at A2 level", "Offer a small snack or size option naturally"],
  "assessmentNotes": "Accept any natural polite drink request. Minor grammar or ASR near-misses should be coached gently without failing a clearly understood goal.",
  "questions": []
}',2,NULL,N'ROLEPLAY');
INSERT [dbo].[speaking_scenarios]([id],[slug],[status],[level],[title],[summary],[learner_role],[partner_role],[background],[opening],[goals_json],[topic_ids_json],[published_version],[created_at],[updated_at],[content_json],[draft_revision],[published_revision],[lesson_mode]) VALUES(N'48ca0000-0000-4000-8000-000000000002',N'hotel-check-in',N'PUBLISHED',N'A2',N'Hotel Check-in',N'Confirm your reservation, request a quiet room, and ask about hotel amenities.',N'Hotel guest',N'Hotel receptionist',N'You have just arrived at Riverside Boutique Hotel in the afternoon. Your reservation is for two nights in a standard double room. Breakfast is served from 7:00 to 10:00 AM.',N'Good afternoon! Welcome to Riverside Hotel. How may I help you today?',N'["Confirm your reservation details","Request a room preference","Ask about breakfast or Wi-Fi"]',N'[1]',1,N'2026-11-26T06:46:10.1514089',N'2026-11-26T06:46:10.1514089',N'{
  "learnerBrief": "Bạn vừa đến khách sạn sau chuyến bay dài. Hãy xác nhận đặt phòng, hỏi mật khẩu Wi-Fi hoặc giờ ăn sáng và đề nghị một phòng yên tĩnh nếu có thể.",
  "estimatedMinutes": 5,
  "objectives": [
    {"id": "confirm_booking", "title": "Confirm your reservation details", "criteria": "Learner provides their name or booking details to check in.", "required": true},
    {"id": "room_preference", "title": "Request a room preference", "criteria": "Learner politely asks for a quiet room, high floor, or specific preference.", "required": true},
    {"id": "ask_amenity", "title": "Ask about breakfast or Wi-Fi", "criteria": "Learner asks about breakfast hours, Wi-Fi access, or check-out time.", "required": true}
  ],
  "vocabulary": ["reservation", "check-in", "quiet room", "key card", "breakfast buffet", "Wi-Fi password", "check-out"],
  "samplePhrases": ["Hi, I have a reservation under the name...", "Would it be possible to get a quiet room?", "What time is breakfast served?"],
  "constraints": ["Be welcoming and concise at A2 level", "Ask one check-in question at a time", "Confirm room number and breakfast hours clearly"],
  "assessmentNotes": "Focus on polite requests and clear communication of travel needs.",
  "questions": []
}',1,1,N'ROLEPLAY');
INSERT [dbo].[speaking_scenarios]([id],[slug],[status],[level],[title],[summary],[learner_role],[partner_role],[background],[opening],[goals_json],[topic_ids_json],[published_version],[created_at],[updated_at],[content_json],[draft_revision],[published_revision],[lesson_mode]) VALUES(N'48ca0000-0000-4000-8000-000000000003',N'doctors-appointment',N'PUBLISHED',N'B1',N'At the Doctor''s Clinic',N'Explain your symptoms, answer follow-up health questions, and confirm treatment instructions.',N'Patient',N'General practitioner',N'You are visiting a neighborhood clinic because you have not felt well for a few days. The doctor needs to understand your symptoms, duration, and any medication allergies before recommending rest and treatment.',N'Hello! Please have a seat. What brings you into the clinic today?',N'["Describe your symptoms clearly","Explain when symptoms started","Ask about medicine or recovery advice"]',N'[4]',1,N'2026-11-26T06:46:10.1524158',N'2026-11-26T06:46:10.1524158',N'{
  "learnerBrief": "Bạn đi khám vì bị đau họng và hơi sốt vài ngày gần đây. Hãy mô tả triệu chứng, trả lời câu hỏi của bác sĩ về thời gian và dị ứng, sau đó hỏi cách uống thuốc và nghỉ ngơi.",
  "estimatedMinutes": 8,
  "objectives": [
    {"id": "describe_symptoms", "title": "Describe your symptoms clearly", "criteria": "Learner describes at least two symptoms or clearly explains how they feel.", "required": true},
    {"id": "explain_duration", "title": "Explain when symptoms started", "criteria": "Learner states how long they have had the symptoms or how they progressed.", "required": true},
    {"id": "ask_treatment", "title": "Ask about medicine or recovery advice", "criteria": "Learner asks how to take prescribed medicine or what to do to recover.", "required": true}
  ],
  "vocabulary": ["sore throat", "mild fever", "cough", "allergy", "prescription", "dosage", "rest", "side effects"],
  "samplePhrases": ["I have had a sore throat and a mild fever for three days.", "I am not allergic to any medication.", "How many times a day should I take this?"],
  "constraints": ["Stay empathetic, calm, and clear at B1 level", "Ask one follow-up medical question at a time", "Keep advice safe and generic for roleplay practice"],
  "assessmentNotes": "Reward accurate present perfect / past time expressions for symptom duration and clear clarifying questions.",
  "questions": []
}',1,1,N'ROLEPLAY');
INSERT [dbo].[speaking_scenarios]([id],[slug],[status],[level],[title],[summary],[learner_role],[partner_role],[background],[opening],[goals_json],[topic_ids_json],[published_version],[created_at],[updated_at],[content_json],[draft_revision],[published_revision],[lesson_mode]) VALUES(N'48ca0000-0000-4000-8000-000000000004',N'job-interview-practice',N'PUBLISHED',N'B2',N'Job Interview: Hiring Manager Round',N'Introduce your experience, explain how you solved a real challenge, and ask insightful questions.',N'Job candidate',N'Hiring manager',N'You are interviewing for a mid-level specialist role at an international tech company. The hiring manager wants to understand your background, problem-solving style, and curiosity about the team.',N'Thanks for joining today! To kick things off, could you walk me through your background and what drew you to this role?',N'["Summarize your relevant experience","Describe a problem you solved","Ask a thoughtful question about the role"]',N'[3]',1,N'2026-11-26T06:46:10.1534160',N'2026-11-26T06:46:10.1534160',N'{
  "learnerBrief": "Bạn đang tham gia vòng phỏng vấn với Quản lý tuyển dụng. Hãy giới thiệu ngắn gọn kinh nghiệm, chia sẻ một thử thách thực tế bạn từng giải quyết theo hướng kết quả và đặt một câu hỏi thông minh về đội nhóm.",
  "estimatedMinutes": 10,
  "objectives": [
    {"id": "intro_background", "title": "Summarize your relevant experience", "criteria": "Learner introduces their background, key skills, or recent role clearly.", "required": true},
    {"id": "share_challenge", "title": "Describe a problem you solved", "criteria": "Learner explains a concrete project challenge, their action, and the outcome.", "required": true},
    {"id": "ask_interviewer", "title": "Ask a thoughtful question about the role", "criteria": "Learner asks a meaningful question about team culture, priorities, or expectations.", "required": true}
  ],
  "vocabulary": ["cross-functional", "ownership", "trade-off", "deliverable", "deadline", "scalable", "collaboration", "impact"],
  "samplePhrases": ["In my previous role, I focused primarily on...", "One challenging situation was when...", "What does success look like in the first 90 days?"],
  "constraints": ["Conduct a realistic, professional B2 interview", "Ask one focused behavioral question at a time", "Probe briefly for concrete outcomes without lecturing"],
  "assessmentNotes": "Evaluate structure, clarity, professional register, and tense consistency when recounting past achievements.",
  "questions": []
}',1,1,N'ROLEPLAY');
INSERT [dbo].[speaking_scenarios]([id],[slug],[status],[level],[title],[summary],[learner_role],[partner_role],[background],[opening],[goals_json],[topic_ids_json],[published_version],[created_at],[updated_at],[content_json],[draft_revision],[published_revision],[lesson_mode]) VALUES(N'48ca0000-0000-4000-8000-000000000005',N'pitching-ai-feature',N'PUBLISHED',N'C1',N'Pitching an AI Feature to Stakeholders',N'Present a product proposal, handle tough cost and quality pushback, and align on a pilot.',N'Product lead',N'VP of Product',N'You are pitching a new AI coaching feature during a quarterly roadmap review. The VP of Product is interested in learner outcomes but cautious about inference cost, latency, and hallucination risks.',N'I saw your proposal for adding live AI coaching to the roadmap. Give me the short version: why should we prioritize this quarter over core reliability work?',N'["Articulate clear user value","Address cost or risk pushback","Propose a measurable pilot plan"]',N'[5]',1,N'2026-11-26T06:46:10.1534160',N'2026-11-26T06:46:10.1534160',N'{
  "learnerBrief": "Bạn là người đề xuất tích hợp tính năng AI vào sản phẩm học tập. Hãy trình bày giá trị cốt lõi cho người dùng, giải đáp phản biện về chi phí/rủi ro từ Giám đốc sản phẩm và đề xuất kế hoạch thử nghiệm (pilot) có thể đo lường.",
  "estimatedMinutes": 10,
  "objectives": [
    {"id": "articulate_value", "title": "Articulate clear user value", "criteria": "Learner clearly explains the problem solved and value created for users.", "required": true},
    {"id": "address_tradeoffs", "title": "Address cost or risk pushback", "criteria": "Learner responds constructively to concerns about cost, accuracy, or privacy.", "required": true},
    {"id": "propose_pilot", "title": "Propose a measurable pilot plan", "criteria": "Learner outlines a bounded rollout or concrete success metric to validate the feature.", "required": true}
  ],
  "vocabulary": ["value proposition", "guardrails", "latency", "unit economics", "phased rollout", "retention", "trade-off", "benchmark"],
  "samplePhrases": ["The core problem we are solving is...", "To keep operating costs predictable, we can...", "I propose running a two-week pilot with a clear retention metric."],
  "constraints": ["Play a sharp but constructive VP of Product at C1 level", "Challenge one assumption at a time (cost, quality, or privacy)", "Keep turns concise so the learner does most of the speaking"],
  "assessmentNotes": "Expect nuanced hedging, persuasive signposting, and precise vocabulary appropriate for executive C1 communication.",
  "questions": []
}',1,1,N'ROLEPLAY');
INSERT [dbo].[speaking_scenarios]([id],[slug],[status],[level],[title],[summary],[learner_role],[partner_role],[background],[opening],[goals_json],[topic_ids_json],[published_version],[created_at],[updated_at],[content_json],[draft_revision],[published_revision],[lesson_mode]) VALUES(N'48ca0000-0000-4000-8000-000000000006',N'my-daily-routine',N'PUBLISHED',N'A1',N'My Daily Routine',N'Answer 3 guided questions about your morning, daytime, and evening habits.',N'Speaker',N'Speaking coach',N'A beginner-friendly Topic Speaking practice about everyday habits, schedules, and simple free-time activities.',N'What time do you usually wake up, and what is the first thing you do in the morning?',N'["Share your morning routine","Describe your work or study day","Talk about how you relax in the evening"]',N'[2]',1,N'2026-11-26T06:46:10.1589111',N'2026-11-26T06:46:10.1589111',N'{
  "learnerBrief": "Trả lời lần lượt 3 câu hỏi ngắn về thói quen sinh hoạt mỗi ngày của bạn. Nói tự nhiên bằng thì hiện tại đơn và chuyển sang câu tiếp theo khi bạn đã trả lời xong.",
  "estimatedMinutes": 5,
  "objectives": [
    {"id": "morning_habit", "title": "Share your morning routine", "criteria": "Learner states what time they wake up or mentions at least one morning activity.", "required": true},
    {"id": "daytime_activity", "title": "Describe your work or study day", "criteria": "Learner describes what they usually do during the day.", "required": true},
    {"id": "evening_unwind", "title": "Talk about how you relax in the evening", "criteria": "Learner mentions an evening habit or bedtime routine.", "required": true}
  ],
  "vocabulary": ["wake up", "brush my teeth", "commute", "have lunch", "go for a walk", "cook dinner", "go to bed"],
  "samplePhrases": ["I usually wake up around 7 a.m.", "During the day, I work at my computer.", "In the evening, I like to read or watch a short show."],
  "constraints": ["Use warm, simple A1 English", "Stay strictly on the current question and ask at most one gentle follow-up", "Never jump ahead to future topic questions"],
  "assessmentNotes": "Encourage basic present simple sentences and time expressions (at 7 a.m., in the morning, usually).",
  "questions": [
    {"id": "q1", "prompt": "What time do you usually wake up, and what is the first thing you do in the morning?", "followUps": ["Do you drink coffee or tea in the morning?"], "targetSeconds": 60},
    {"id": "q2", "prompt": "What do you normally do during the daytime on weekdays?", "followUps": ["What part of your day is the busiest?"], "targetSeconds": 60},
    {"id": "q3", "prompt": "How do you like to relax in the evening before going to sleep?", "followUps": ["What time do you usually go to bed?"], "targetSeconds": 60}
  ]
}',1,1,N'TOPIC');
INSERT [dbo].[speaking_scenarios]([id],[slug],[status],[level],[title],[summary],[learner_role],[partner_role],[background],[opening],[goals_json],[topic_ids_json],[published_version],[created_at],[updated_at],[content_json],[draft_revision],[published_revision],[lesson_mode]) VALUES(N'48ca0000-0000-4000-8000-000000000007',N'memorable-travel-experiences',N'PUBLISHED',N'B1',N'Memorable Travel Experiences',N'Practise storytelling across 3 topic questions about past trips, surprises, and dream destinations.',N'Speaker',N'Speaking examiner',N'A B1 Topic Speaking session focused on narrating past travel experiences, explaining challenges, and expressing future plans.',N'Tell me about one of the most memorable trips you have ever taken. Where did you go and who were you with?',N'["Describe a memorable past trip","Explain a travel challenge or surprise","Share a future dream destination"]',N'[1]',1,N'2026-11-26T06:46:10.1599156',N'2026-11-26T06:46:10.1599156',N'{
  "learnerBrief": "Luyện kể chuyện và nêu cảm nhận qua 3 câu hỏi nối tiếp về du lịch: chuyến đi đáng nhớ nhất, một sự cố bất ngờ và điểm đến mơ ước tiếp theo của bạn.",
  "estimatedMinutes": 8,
  "objectives": [
    {"id": "describe_trip", "title": "Describe a memorable past trip", "criteria": "Learner names a destination and explains what made the trip memorable using past tense.", "required": true},
    {"id": "handle_challenge", "title": "Explain a travel challenge or surprise", "criteria": "Learner recounts a small problem, surprise, or lesson learned while traveling.", "required": true},
    {"id": "future_destination", "title": "Share a future dream destination", "criteria": "Learner describes a place they want to visit next and gives at least one reason why.", "required": true}
  ],
  "vocabulary": ["itinerary", "scenery", "local cuisine", "delayed flight", "unforgettable", "off the beaten path", "souvenir"],
  "samplePhrases": ["One of the most memorable trips I ever took was to...", "What surprised me most was...", "If I had the chance, I would love to visit..."],
  "constraints": ["Keep follow-up questions engaging at B1 level", "Stay on the current topic question until the server advances", "Respond briefly so the learner practices extended answers"],
  "assessmentNotes": "Check past tense storytelling, descriptive adjectives, and clear cause-and-effect linking words.",
  "questions": [
    {"id": "q1", "prompt": "Tell me about one of the most memorable trips you have ever taken. Where did you go and who were you with?", "followUps": ["What was your favorite moment from that trip?"], "targetSeconds": 90},
    {"id": "q2", "prompt": "Have you ever faced an unexpected challenge or funny surprise while traveling? How did you handle it?", "followUps": ["What did you learn from that experience?"], "targetSeconds": 90},
    {"id": "q3", "prompt": "Which destination is at the top of your bucket list right now, and why do you want to visit it?", "followUps": ["What is the first thing you would do once you arrive?"], "targetSeconds": 90}
  ]
}',1,1,N'TOPIC');
INSERT [dbo].[speaking_scenarios]([id],[slug],[status],[level],[title],[summary],[learner_role],[partner_role],[background],[opening],[goals_json],[topic_ids_json],[published_version],[created_at],[updated_at],[content_json],[draft_revision],[published_revision],[lesson_mode]) VALUES(N'48ca0000-0000-4000-8000-000000000008',N'remote-work-life-balance',N'PUBLISHED',N'B2',N'Remote Work & Work-Life Balance',N'Discuss pros and cons of hybrid work, healthy boundaries, and the future of workplaces.',N'Speaker',N'Discussion facilitator',N'A B2 Topic Speaking module focused on structured argumentation, balanced comparisons, and workplace vocabulary.',N'Do you prefer working remotely, in an office, or in a hybrid setup? What are the main pros and cons for you?',N'["Compare remote and office work","Explain how to protect work-life balance","Express a reasoned opinion about the future"]',N'[3]',1,N'2026-11-26T06:46:10.1599156',N'2026-11-26T06:46:10.1599156',N'{
  "learnerBrief": "Thảo luận chuyên sâu qua 3 câu hỏi chủ đề về làm việc từ xa và cân bằng cuộc sống: trình bày quan điểm cá nhân, nêu ưu/nhược điểm và dự đoán xu hướng tương lai.",
  "estimatedMinutes": 10,
  "objectives": [
    {"id": "compare_work_styles", "title": "Compare remote and office work", "criteria": "Learner compares at least one advantage and one drawback of remote or hybrid work.", "required": true},
    {"id": "share_boundaries", "title": "Explain how to protect work-life balance", "criteria": "Learner gives concrete habits or boundaries that help stay productive without burnout.", "required": true},
    {"id": "predict_future", "title": "Express a reasoned opinion about the future", "criteria": "Learner states a clear opinion about how workplaces will evolve with supporting reasoning.", "required": true}
  ],
  "vocabulary": ["hybrid model", "deep focus", "burnout", "commute", "async communication", "boundaries", "flexibility", "team cohesion"],
  "samplePhrases": ["On the one hand, remote work saves hours of commuting...", "To avoid burnout, I make a point of...", "In the long run, I believe hybrid schedules will..."],
  "constraints": ["Facilitate a natural B2 discussion", "Stay on the active question and ask at most one probing follow-up", "Avoid giving long speeches yourself"],
  "assessmentNotes": "Assess opinion framing, contrast connectors (however, on the other hand, whereas), and precise workplace vocabulary.",
  "questions": [
    {"id": "q1", "prompt": "Do you prefer working remotely, in an office, or in a hybrid setup? What are the main pros and cons for you?", "followUps": ["Has your preference changed over the past few years?"], "targetSeconds": 120},
    {"id": "q2", "prompt": "What habits or boundaries help people stay productive without burning out when working from home?", "followUps": ["What is the biggest distraction you personally have to manage?"], "targetSeconds": 120},
    {"id": "q3", "prompt": "How do you think company culture and office spaces will evolve over the next five years?", "followUps": ["Do you think junior employees need more in-person mentoring?"], "targetSeconds": 120}
  ]
}',1,1,N'TOPIC');
GO
-- Xac minh FK/CHECK cua dbo.cefr_levels sau nap du lieu.
ALTER TABLE [dbo].[cefr_levels] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.content_classification_audit sau nap du lieu.
ALTER TABLE [dbo].[content_classification_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.content_classifications sau nap du lieu.
ALTER TABLE [dbo].[content_classifications] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.content_learning_goals sau nap du lieu.
ALTER TABLE [dbo].[content_learning_goals] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.learning_goals sau nap du lieu.
ALTER TABLE [dbo].[learning_goals] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.module_topic_audit sau nap du lieu.
ALTER TABLE [dbo].[module_topic_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.module_topics sau nap du lieu.
ALTER TABLE [dbo].[module_topics] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.speaking_active_slots sau nap du lieu.
ALTER TABLE [dbo].[speaking_active_slots] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.speaking_admin_audit sau nap du lieu.
ALTER TABLE [dbo].[speaking_admin_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.speaking_answer_claims sau nap du lieu.
ALTER TABLE [dbo].[speaking_answer_claims] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.speaking_connections sau nap du lieu.
ALTER TABLE [dbo].[speaking_connections] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.speaking_event_receipts sau nap du lieu.
ALTER TABLE [dbo].[speaking_event_receipts] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.speaking_outbox sau nap du lieu.
ALTER TABLE [dbo].[speaking_outbox] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.speaking_provider_ledger sau nap du lieu.
ALTER TABLE [dbo].[speaking_provider_ledger] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.speaking_reports sau nap du lieu.
ALTER TABLE [dbo].[speaking_reports] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.speaking_reservations sau nap du lieu.
ALTER TABLE [dbo].[speaking_reservations] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.speaking_runtime_settings sau nap du lieu.
ALTER TABLE [dbo].[speaking_runtime_settings] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.speaking_scenario_versions sau nap du lieu.
ALTER TABLE [dbo].[speaking_scenario_versions] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.speaking_scenarios sau nap du lieu.
ALTER TABLE [dbo].[speaking_scenarios] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.speaking_sessions sau nap du lieu.
ALTER TABLE [dbo].[speaking_sessions] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.speaking_transcriptions sau nap du lieu.
ALTER TABLE [dbo].[speaking_transcriptions] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.speaking_turns sau nap du lieu.
ALTER TABLE [dbo].[speaking_turns] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.speaking_usage_logs sau nap du lieu.
ALTER TABLE [dbo].[speaking_usage_logs] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Doi chieu so bang va so dong tung bang truoc READY.
IF (SELECT COUNT_BIG(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation')<>23 THROW 51239,N'So bang khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[cefr_levels])<>6 THROW 51239,N'So dong dbo.cefr_levels khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[content_classification_audit])<>0 THROW 51239,N'So dong dbo.content_classification_audit khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[content_classifications])<>8 THROW 51239,N'So dong dbo.content_classifications khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[content_learning_goals])<>11 THROW 51239,N'So dong dbo.content_learning_goals khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[learning_goals])<>5 THROW 51239,N'So dong dbo.learning_goals khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[module_topic_audit])<>0 THROW 51239,N'So dong dbo.module_topic_audit khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[module_topics])<>5 THROW 51239,N'So dong dbo.module_topics khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_active_slots])<>0 THROW 51239,N'So dong dbo.speaking_active_slots khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_admin_audit])<>0 THROW 51239,N'So dong dbo.speaking_admin_audit khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_answer_claims])<>0 THROW 51239,N'So dong dbo.speaking_answer_claims khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_connections])<>0 THROW 51239,N'So dong dbo.speaking_connections khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_event_receipts])<>0 THROW 51239,N'So dong dbo.speaking_event_receipts khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_outbox])<>0 THROW 51239,N'So dong dbo.speaking_outbox khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_provider_ledger])<>0 THROW 51239,N'So dong dbo.speaking_provider_ledger khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_reports])<>0 THROW 51239,N'So dong dbo.speaking_reports khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_reservations])<>0 THROW 51239,N'So dong dbo.speaking_reservations khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_runtime_settings])<>1 THROW 51239,N'So dong dbo.speaking_runtime_settings khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_scenario_versions])<>8 THROW 51239,N'So dong dbo.speaking_scenario_versions khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_scenarios])<>8 THROW 51239,N'So dong dbo.speaking_scenarios khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_sessions])<>0 THROW 51239,N'So dong dbo.speaking_sessions khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_transcriptions])<>0 THROW 51239,N'So dong dbo.speaking_transcriptions khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_turns])<>0 THROW 51239,N'So dong dbo.speaking_turns khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_usage_logs])<>0 THROW 51239,N'So dong dbo.speaking_usage_logs khong khop.',1;
-- Tu choi constraint chua trusted; READY chi sau khi tat ca kiem tra thanh cong.
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) THROW 51239,N'Constraint chua trusted.',1;
UPDATE dbo.bootstrap_installation SET status=N'READY' WHERE package_id=N'tnenglish-clean-20261213_v9';
COMMIT TRANSACTION;
-- SELECT xac minh goi da cai.
SELECT DB_NAME() AS database_name,package_id,status FROM dbo.bootstrap_installation;
GO
SET NOEXEC OFF;
GO
