/* 239 - Bo cai day du catalog hien hanh: tnenglish, tnenglish-clean-20261213_v9.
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
IF DB_ID(N'tnenglish') IS NULL EXEC(N'CREATE DATABASE [tnenglish] COLLATE SQL_Latin1_General_CP1_CI_AS');
GO
USE [tnenglish];
GO
-- Chi chap nhan DB rong hoac bo qua READY dung goi; khong ghi de du lieu.
IF OBJECT_ID(N'dbo.bootstrap_installation',N'U') IS NOT NULL
BEGIN
 DECLARE @ready bit=0;
 EXEC sys.sp_executesql N'SELECT @r=1 FROM dbo.bootstrap_installation WHERE package_id=N''tnenglish-clean-20261213_v9'' AND status=N''READY''',N'@r bit OUTPUT',@r=@ready OUTPUT;
 IF @ready<>1 THROW 51239,N'Marker khac goi; can migration, khong ghi de.',1;
 PRINT N'BOOTSTRAP_SKIP_READY tnenglish';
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
SET ANSI_PADDING ON
GO
-- Khoi schema 4: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[ai_allowance_adjustments](
	[user_id] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[feature] [varchar](80) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[period_key] [date] NOT NULL,
	[bonus] [int] NOT NULL,
	[blocked] [bit] NOT NULL,
	[revision] [bigint] NOT NULL,
 CONSTRAINT [PK_ai_allowance_adjustments] PRIMARY KEY CLUSTERED 
(
	[user_id] ASC,
	[feature] ASC,
	[period_key] ASC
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
CREATE TABLE [dbo].[ai_allowance_audit](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[request_id] [uniqueidentifier] NOT NULL,
	[actor] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[action] [varchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[user_id] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[feature] [varchar](80) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[plan] [varchar](10) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[period_key] [date] NULL,
	[before_value] [nvarchar](200) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[after_value] [nvarchar](200) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[reason] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
UNIQUE NONCLUSTERED 
(
	[request_id] ASC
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
CREATE TABLE [dbo].[ai_allowance_baselines](
	[feature] [varchar](80) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[daily_limit] [int] NOT NULL,
	[observed_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[feature] ASC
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
SET ANSI_PADDING ON
GO
-- Khoi schema 19: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[ai_allowance_policies](
	[feature] [varchar](80) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[plan] [varchar](10) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[daily_limit] [int] NULL,
	[revision] [bigint] NOT NULL,
	[updated_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_ai_allowance_policies] PRIMARY KEY CLUSTERED 
(
	[feature] ASC,
	[plan] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 20: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 21: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 22: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 23: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 24: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[ai_call_events](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[instance_id] [uniqueidentifier] NOT NULL,
	[task] [varchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[connection_id] [uniqueidentifier] NULL,
	[outcome] [varchar](24) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[latency_ms] [bigint] NOT NULL,
	[occurred_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 25: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 26: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 27: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 28: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 29: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[ai_connection_versions](
	[id] [uniqueidentifier] NOT NULL,
	[name] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[capability] [varchar](32) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[base_url] [nvarchar](300) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[model] [nvarchar](160) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[encrypted_key] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[created_by] [nvarchar](128) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[region] [nvarchar](80) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[voice] [nvarchar](160) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[encrypted_secret] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[agent_name] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 30: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 31: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 32: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 33: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 34: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[ai_registry_audit](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[action] [varchar](32) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[task] [varchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[connection_id] [uniqueidentifier] NULL,
	[actor] [nvarchar](128) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 35: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 36: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 37: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 38: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[ai_registry_mutex](
	[id] [int] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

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
CREATE TABLE [dbo].[ai_runtime_heartbeats](
	[instance_id] [uniqueidentifier] NOT NULL,
	[task] [varchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[registry_enabled] [bit] NOT NULL,
	[source] [varchar](16) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[connection_id] [uniqueidentifier] NULL,
	[started_at] [datetime2](7) NOT NULL,
	[last_seen_at] [datetime2](7) NOT NULL,
	[dropped_events] [bigint] NOT NULL,
 CONSTRAINT [PK_ai_runtime_heartbeats] PRIMARY KEY CLUSTERED 
(
	[instance_id] ASC,
	[task] ASC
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
CREATE TABLE [dbo].[ai_task_bindings](
	[task] [varchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[connection_id] [uniqueidentifier] NULL,
	[revision] [bigint] NOT NULL,
	[updated_by] [nvarchar](128) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[updated_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[task] ASC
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
CREATE TABLE [dbo].[ai_voice_policies](
	[task] [varchar](80) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[connection_id] [uniqueidentifier] NOT NULL,
	[revision] [bigint] NOT NULL,
	[default_voice] [nvarchar](160) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[voices_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[updated_by] [nvarchar](160) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[updated_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_ai_voice_policies] PRIMARY KEY CLUSTERED 
(
	[task] ASC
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
CREATE TABLE [dbo].[ai_voice_policy_audit](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[task] [varchar](80) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[actor] [nvarchar](160) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[previous_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[next_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[occurred_at] [datetime2](7) NOT NULL,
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
CREATE TABLE [dbo].[ai_voice_samples](
	[connection_id] [uniqueidentifier] NOT NULL,
	[voice_id] [nvarchar](160) COLLATE Latin1_General_100_BIN2 NOT NULL,
	[mime] [varchar](40) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[audio] [varbinary](max) NOT NULL,
	[verified_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_ai_voice_samples] PRIMARY KEY CLUSTERED 
(
	[connection_id] ASC,
	[voice_id] ASC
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
CREATE TABLE [dbo].[categories](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[created_at] [datetimeoffset](6) NULL,
	[description] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[display_order] [int] NULL,
	[name] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[slug] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[updated_at] [datetimeoffset](6) NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
 CONSTRAINT [UKt8o6pivur7nn124jehx7cygw5] UNIQUE NONCLUSTERED 
(
	[name] ASC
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
SET ANSI_PADDING ON
GO
-- Khoi schema 70: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[learning_active_sessions](
	[id] [uniqueidentifier] NOT NULL,
	[user_id] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[skill] [varchar](16) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[content_ref] [nvarchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[activity_date] [date] NOT NULL,
	[active_seconds] [int] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 71: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 72: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 73: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 74: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[learning_activity_cursors](
	[receipt_id] [uniqueidentifier] NOT NULL,
	[processed_seconds] [int] NOT NULL,
	[last_report_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[receipt_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 75: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 76: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 77: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[learning_activity_windows](
	[user_id] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[activity_date] [date] NOT NULL,
	[accounted_through] [datetime2](7) NOT NULL,
 CONSTRAINT [pk_learning_activity_windows] PRIMARY KEY CLUSTERED 
(
	[user_id] ASC,
	[activity_date] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 78: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 79: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 80: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 81: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[premium_payments](
	[id] [nvarchar](255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[amount_vnd] [bigint] NOT NULL,
	[created_at] [datetimeoffset](6) NOT NULL,
	[expires_at] [datetimeoffset](6) NOT NULL,
	[order_code] [bigint] NOT NULL,
	[order_info] [nvarchar](255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[package_type] [nvarchar](30) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[paid_at] [datetimeoffset](6) NULL,
	[provider] [nvarchar](30) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[provider_code] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[provider_description] [nvarchar](255) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[provider_payment_link_id] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[provider_reference] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[provider_status] [nvarchar](30) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[status] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[txn_ref] [nvarchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[updated_at] [datetimeoffset](6) NOT NULL,
	[user_id] [nvarchar](255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[catalog_version] [varchar](80) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[entitlement_snapshot] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
 CONSTRAINT [uk_premium_payments_order_code] UNIQUE NONCLUSTERED 
(
	[order_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
 CONSTRAINT [uk_premium_payments_txn_ref] UNIQUE NONCLUSTERED 
(
	[txn_ref] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 82: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 83: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 84: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 85: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[topic_audit](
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
-- Khoi schema 86: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 87: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 88: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[topic_revision](
	[id] [int] NOT NULL,
	[revision] [bigint] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 89: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 90: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 91: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[topics](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[name] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[name_en] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[slug] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[topic_version] [bigint] NOT NULL,
	[created_at] [datetimeoffset](6) NOT NULL,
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
-- Khoi schema 92: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 93: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 94: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[user_daily_activities](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[activity_date] [date] NOT NULL,
	[checked_in] [bit] NOT NULL,
	[created_at] [datetimeoffset](6) NULL,
	[goal_reached] [bit] NOT NULL,
	[new_words_learned] [int] NOT NULL,
	[study_minutes] [int] NOT NULL,
	[updated_at] [datetimeoffset](6) NULL,
	[words_reviewed] [int] NOT NULL,
	[user_id] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
 CONSTRAINT [uk_user_day] UNIQUE NONCLUSTERED 
(
	[user_id] ASC,
	[activity_date] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 95: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON

GO
-- Khoi schema 96: bang, cot, constraint va index hien hanh.
CREATE NONCLUSTERED INDEX [IX_ai_allowance_audit_user] ON [dbo].[ai_allowance_audit]
(
	[user_id] ASC,
	[id] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 97: bang, cot, constraint va index hien hanh.
CREATE NONCLUSTERED INDEX [IX_ai_call_events_time] ON [dbo].[ai_call_events]
(
	[occurred_at] DESC
)
INCLUDE([task],[connection_id],[outcome],[latency_ms]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 98: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON

GO
-- Khoi schema 99: bang, cot, constraint va index hien hanh.
CREATE UNIQUE NONCLUSTERED INDEX [UKoul14ho7bctbefv8jywp5v3i2] ON [dbo].[categories]
(
	[slug] ASC
)
WHERE ([slug] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 100: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON

GO
-- Khoi schema 101: bang, cot, constraint va index hien hanh.
CREATE NONCLUSTERED INDEX [ix_learning_active_user_day] ON [dbo].[learning_active_sessions]
(
	[user_id] ASC,
	[activity_date] ASC
)
INCLUDE([active_seconds]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 102: bang, cot, constraint va index hien hanh.
CREATE NONCLUSTERED INDEX [idx_premium_payments_order_code] ON [dbo].[premium_payments]
(
	[order_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 103: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON

GO
-- Khoi schema 104: bang, cot, constraint va index hien hanh.
CREATE NONCLUSTERED INDEX [idx_premium_payments_txn_ref] ON [dbo].[premium_payments]
(
	[txn_ref] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 105: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON

GO
-- Khoi schema 106: bang, cot, constraint va index hien hanh.
CREATE NONCLUSTERED INDEX [idx_premium_payments_user_id] ON [dbo].[premium_payments]
(
	[user_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 107: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_allowance_adjustments] ADD  DEFAULT ((0)) FOR [bonus]
GO
-- Khoi schema 108: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_allowance_adjustments] ADD  DEFAULT ((0)) FOR [blocked]
GO
-- Khoi schema 109: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_allowance_adjustments] ADD  DEFAULT ((0)) FOR [revision]
GO
-- Khoi schema 110: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_allowance_audit] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khoi schema 111: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_allowance_baselines] ADD  DEFAULT (sysutcdatetime()) FOR [observed_at]
GO
-- Khoi schema 112: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_allowance_policies] ADD  DEFAULT ((0)) FOR [revision]
GO
-- Khoi schema 113: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_allowance_policies] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khoi schema 114: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_connection_versions] ADD  CONSTRAINT [DF_ai_connection_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khoi schema 115: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_connection_versions] ADD  CONSTRAINT [DF_ai_connection_region]  DEFAULT (N'') FOR [region]
GO
-- Khoi schema 116: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_connection_versions] ADD  CONSTRAINT [DF_ai_connection_voice]  DEFAULT (N'') FOR [voice]
GO
-- Khoi schema 117: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_connection_versions] ADD  CONSTRAINT [DF_ai_connection_agent]  DEFAULT (N'') FOR [agent_name]
GO
-- Khoi schema 118: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_registry_audit] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khoi schema 119: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_task_bindings] ADD  CONSTRAINT [DF_ai_binding_revision]  DEFAULT ((0)) FOR [revision]
GO
-- Khoi schema 120: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_task_bindings] ADD  CONSTRAINT [DF_ai_binding_updated]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khoi schema 121: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_voice_policies] ADD  CONSTRAINT [DF_ai_voice_policy_updated]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khoi schema 122: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_voice_policy_audit] ADD  CONSTRAINT [DF_ai_voice_audit_at]  DEFAULT (sysutcdatetime()) FOR [occurred_at]
GO
-- Khoi schema 123: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_voice_samples] ADD  CONSTRAINT [DF_ai_voice_sample_verified]  DEFAULT (sysutcdatetime()) FOR [verified_at]
GO
-- Khoi schema 124: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[learning_active_sessions] ADD  CONSTRAINT [df_learning_active_seconds]  DEFAULT ((0)) FOR [active_seconds]
GO
-- Khoi schema 125: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[topics] ADD  DEFAULT ((1)) FOR [is_active]
GO
-- Khoi schema 126: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[topics] ADD  DEFAULT ((0)) FOR [topic_version]
GO
-- Khoi schema 127: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[topics] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khoi schema 128: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_task_bindings]  WITH CHECK ADD FOREIGN KEY([connection_id])
REFERENCES [dbo].[ai_connection_versions] ([id])
GO
-- Khoi schema 129: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_voice_policies]  WITH CHECK ADD  CONSTRAINT [FK_ai_voice_policy_connection] FOREIGN KEY([connection_id])
REFERENCES [dbo].[ai_connection_versions] ([id])
GO
-- Khoi schema 130: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_voice_policies] CHECK CONSTRAINT [FK_ai_voice_policy_connection]
GO
-- Khoi schema 131: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_voice_samples]  WITH CHECK ADD  CONSTRAINT [FK_ai_voice_sample_connection] FOREIGN KEY([connection_id])
REFERENCES [dbo].[ai_connection_versions] ([id])
GO
-- Khoi schema 132: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_voice_samples] CHECK CONSTRAINT [FK_ai_voice_sample_connection]
GO
-- Khoi schema 133: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[learning_activity_cursors]  WITH CHECK ADD  CONSTRAINT [fk_learning_cursor_receipt] FOREIGN KEY([receipt_id])
REFERENCES [dbo].[learning_active_sessions] ([id])
GO
-- Khoi schema 134: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[learning_activity_cursors] CHECK CONSTRAINT [fk_learning_cursor_receipt]
GO
-- Khoi schema 135: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_allowance_adjustments]  WITH CHECK ADD  CONSTRAINT [CK_ai_allowance_bonus] CHECK  (([bonus]>=(0) AND [bonus]<=(1000000)))
GO
-- Khoi schema 136: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_allowance_adjustments] CHECK CONSTRAINT [CK_ai_allowance_bonus]
GO
-- Khoi schema 137: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_allowance_baselines]  WITH CHECK ADD  CONSTRAINT [CK_ai_allowance_baseline] CHECK  (([daily_limit]>=(1) AND [daily_limit]<=(1000000)))
GO
-- Khoi schema 138: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_allowance_baselines] CHECK CONSTRAINT [CK_ai_allowance_baseline]
GO
-- Khoi schema 139: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_allowance_policies]  WITH CHECK ADD  CONSTRAINT [CK_ai_allowance_limit] CHECK  (([daily_limit] IS NULL OR [daily_limit]>=(0) AND [daily_limit]<=(1000000)))
GO
-- Khoi schema 140: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_allowance_policies] CHECK CONSTRAINT [CK_ai_allowance_limit]
GO
-- Khoi schema 141: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_allowance_policies]  WITH CHECK ADD  CONSTRAINT [CK_ai_allowance_plan] CHECK  (([plan]='PREMIUM' OR [plan]='FREE'))
GO
-- Khoi schema 142: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_allowance_policies] CHECK CONSTRAINT [CK_ai_allowance_plan]
GO
-- Khoi schema 143: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_call_events]  WITH CHECK ADD  CONSTRAINT [CK_ai_call_latency] CHECK  (([latency_ms]>=(0)))
GO
-- Khoi schema 144: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_call_events] CHECK CONSTRAINT [CK_ai_call_latency]
GO
-- Khoi schema 145: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_call_events]  WITH CHECK ADD  CONSTRAINT [CK_ai_call_outcome] CHECK  (([outcome]='PROVIDER_ERROR' OR [outcome]='INVALID_RESPONSE' OR [outcome]='TIMEOUT' OR [outcome]='RATE_LIMITED' OR [outcome]='AUTH_FAILED' OR [outcome]='SUCCESS'))
GO
-- Khoi schema 146: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_call_events] CHECK CONSTRAINT [CK_ai_call_outcome]
GO
-- Khoi schema 147: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_call_events]  WITH CHECK ADD  CONSTRAINT [CK_ai_call_task] CHECK  (([task]='speaking.text' OR [task]='vocabulary.word-lookup' OR [task]='vocabulary.context-reading' OR [task]='writing.grading' OR [task]='reading.explanation'))
GO
-- Khoi schema 148: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_call_events] CHECK CONSTRAINT [CK_ai_call_task]
GO
-- Khoi schema 149: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_connection_versions]  WITH CHECK ADD  CONSTRAINT [CK_ai_connection_capability] CHECK  (([capability]='LIVEKIT' OR [capability]='TTS_ELEVENLABS' OR [capability]='TTS_GEMINI' OR [capability]='AZURE_PRONUNCIATION' OR [capability]='REALTIME_GEMINI' OR [capability]='STT_OPENAI' OR [capability]='TEXT_LLM'))
GO
-- Khoi schema 150: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_connection_versions] CHECK CONSTRAINT [CK_ai_connection_capability]
GO
-- Khoi schema 151: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_registry_mutex]  WITH CHECK ADD CHECK  (([id]=(1)))
GO
-- Khoi schema 152: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_runtime_heartbeats]  WITH CHECK ADD  CONSTRAINT [CK_ai_runtime_source] CHECK  (([source]='UNRESOLVED' OR [source]='MODULE' OR [source]='SHARED'))
GO
-- Khoi schema 153: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_runtime_heartbeats] CHECK CONSTRAINT [CK_ai_runtime_source]
GO
-- Khoi schema 154: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_runtime_heartbeats]  WITH CHECK ADD  CONSTRAINT [CK_ai_runtime_task] CHECK  (([task]='speaking.livekit' OR [task]='speaking.tts' OR [task]='speaking.voice-preview' OR [task]='speaking.realtime' OR [task]='shadowing.pronunciation' OR [task]='speaking.stt' OR [task]='shadowing.stt' OR [task]='dictation.stt' OR [task]='speaking.text' OR [task]='vocabulary.word-lookup' OR [task]='vocabulary.context-reading' OR [task]='writing.grading' OR [task]='reading.explanation'))
GO
-- Khoi schema 155: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_runtime_heartbeats] CHECK CONSTRAINT [CK_ai_runtime_task]
GO
-- Khoi schema 156: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_task_bindings]  WITH CHECK ADD  CONSTRAINT [CK_ai_binding_task] CHECK  (([task]='speaking.livekit' OR [task]='speaking.tts' OR [task]='speaking.voice-preview' OR [task]='speaking.realtime' OR [task]='shadowing.pronunciation' OR [task]='speaking.stt' OR [task]='shadowing.stt' OR [task]='dictation.stt' OR [task]='speaking.text' OR [task]='vocabulary.word-lookup' OR [task]='vocabulary.context-reading' OR [task]='writing.grading' OR [task]='reading.explanation'))
GO
-- Khoi schema 157: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_task_bindings] CHECK CONSTRAINT [CK_ai_binding_task]
GO
-- Khoi schema 158: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_voice_policies]  WITH CHECK ADD  CONSTRAINT [CK_ai_voice_policy_json] CHECK  ((isjson([voices_json])=(1)))
GO
-- Khoi schema 159: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_voice_policies] CHECK CONSTRAINT [CK_ai_voice_policy_json]
GO
-- Khoi schema 160: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_voice_policies]  WITH CHECK ADD  CONSTRAINT [CK_ai_voice_policy_revision] CHECK  (([revision]>(0)))
GO
-- Khoi schema 161: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_voice_policies] CHECK CONSTRAINT [CK_ai_voice_policy_revision]
GO
-- Khoi schema 162: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_voice_policies]  WITH CHECK ADD  CONSTRAINT [CK_ai_voice_policy_task] CHECK  (([task]='speaking.tts' OR [task]='speaking.voice-preview' OR [task]='speaking.realtime'))
GO
-- Khoi schema 163: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_voice_policies] CHECK CONSTRAINT [CK_ai_voice_policy_task]
GO
-- Khoi schema 164: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_voice_samples]  WITH CHECK ADD  CONSTRAINT [CK_ai_voice_sample_mime] CHECK  (([mime]='audio/mpeg' OR [mime]='audio/wav'))
GO
-- Khoi schema 165: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_voice_samples] CHECK CONSTRAINT [CK_ai_voice_sample_mime]
GO
-- Khoi schema 166: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_voice_samples]  WITH CHECK ADD  CONSTRAINT [CK_ai_voice_sample_size] CHECK  ((datalength([audio])>(44) AND datalength([audio])<=(2097152)))
GO
-- Khoi schema 167: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[ai_voice_samples] CHECK CONSTRAINT [CK_ai_voice_sample_size]
GO
-- Khoi schema 168: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[learning_active_sessions]  WITH CHECK ADD  CONSTRAINT [ck_learning_active_seconds] CHECK  (([active_seconds]>=(0) AND [active_seconds]<=(14400)))
GO
-- Khoi schema 169: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[learning_active_sessions] CHECK CONSTRAINT [ck_learning_active_seconds]
GO
-- Khoi schema 170: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[learning_active_sessions]  WITH CHECK ADD  CONSTRAINT [ck_learning_active_skill] CHECK  (([skill]='WRITING' OR [skill]='READING' OR [skill]='SPEAKING' OR [skill]='VOCABULARY' OR [skill]='SHADOWING' OR [skill]='DICTATION'))
GO
-- Khoi schema 171: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[learning_active_sessions] CHECK CONSTRAINT [ck_learning_active_skill]
GO
-- Khoi schema 172: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[learning_activity_cursors]  WITH CHECK ADD  CONSTRAINT [ck_learning_cursor_seconds] CHECK  (([processed_seconds]>=(0) AND [processed_seconds]<=(14400)))
GO
-- Khoi schema 173: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[learning_activity_cursors] CHECK CONSTRAINT [ck_learning_cursor_seconds]
GO
-- Khoi schema 174: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[premium_payments]  WITH CHECK ADD CHECK  (([package_type]='ONE_YEAR' OR [package_type]='THREE_MONTHS' OR [package_type]='ONE_MONTH'))
GO
-- Khoi schema 175: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[premium_payments]  WITH CHECK ADD CHECK  (([status]='FAILED' OR [status]='PAID' OR [status]='PENDING'))
GO
-- Tam tat FK/CHECK cua dbo.ai_allowance_adjustments de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[ai_allowance_adjustments] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.ai_allowance_audit de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[ai_allowance_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.ai_allowance_baselines de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[ai_allowance_baselines] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.ai_allowance_policies de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[ai_allowance_policies] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.ai_call_events de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[ai_call_events] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.ai_connection_versions de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[ai_connection_versions] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.ai_registry_audit de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[ai_registry_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.ai_registry_mutex de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[ai_registry_mutex] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.ai_runtime_heartbeats de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[ai_runtime_heartbeats] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.ai_task_bindings de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[ai_task_bindings] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.ai_voice_policies de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[ai_voice_policies] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.ai_voice_policy_audit de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[ai_voice_policy_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.ai_voice_samples de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[ai_voice_samples] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.categories de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[categories] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.learning_active_sessions de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[learning_active_sessions] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.learning_activity_cursors de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[learning_activity_cursors] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.learning_activity_windows de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[learning_activity_windows] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.premium_payments de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[premium_payments] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.topic_audit de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[topic_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.topic_revision de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[topic_revision] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.topics de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[topics] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.user_daily_activities de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[user_daily_activities] NOCHECK CONSTRAINT ALL;
GO
-- Nap [dbo].[ai_allowance_policies]: 10 dong SANITIZED; khong lay tai khoan, token, payment hay provider secret.
INSERT [dbo].[ai_allowance_policies]([feature],[plan],[daily_limit],[revision],[updated_at]) VALUES(N'reading.explanation',N'FREE',NULL,0,N'2026-11-30T07:11:26.9249335');
INSERT [dbo].[ai_allowance_policies]([feature],[plan],[daily_limit],[revision],[updated_at]) VALUES(N'reading.explanation',N'PREMIUM',NULL,0,N'2026-11-30T07:11:26.9249335');
INSERT [dbo].[ai_allowance_policies]([feature],[plan],[daily_limit],[revision],[updated_at]) VALUES(N'speaking.practice',N'FREE',NULL,0,N'2026-11-30T07:11:26.9249335');
INSERT [dbo].[ai_allowance_policies]([feature],[plan],[daily_limit],[revision],[updated_at]) VALUES(N'speaking.practice',N'PREMIUM',NULL,0,N'2026-11-30T07:11:26.9249335');
INSERT [dbo].[ai_allowance_policies]([feature],[plan],[daily_limit],[revision],[updated_at]) VALUES(N'vocabulary.context-reading',N'FREE',NULL,0,N'2026-11-30T07:11:26.9249335');
INSERT [dbo].[ai_allowance_policies]([feature],[plan],[daily_limit],[revision],[updated_at]) VALUES(N'vocabulary.context-reading',N'PREMIUM',NULL,0,N'2026-11-30T07:11:26.9249335');
INSERT [dbo].[ai_allowance_policies]([feature],[plan],[daily_limit],[revision],[updated_at]) VALUES(N'vocabulary.word-lookup',N'FREE',NULL,0,N'2026-11-30T07:11:26.9249335');
INSERT [dbo].[ai_allowance_policies]([feature],[plan],[daily_limit],[revision],[updated_at]) VALUES(N'vocabulary.word-lookup',N'PREMIUM',NULL,0,N'2026-11-30T07:11:26.9249335');
INSERT [dbo].[ai_allowance_policies]([feature],[plan],[daily_limit],[revision],[updated_at]) VALUES(N'writing.grading',N'FREE',NULL,0,N'2026-11-30T07:11:26.9249335');
INSERT [dbo].[ai_allowance_policies]([feature],[plan],[daily_limit],[revision],[updated_at]) VALUES(N'writing.grading',N'PREMIUM',NULL,0,N'2026-11-30T07:11:26.9249335');
GO
-- Nap [dbo].[ai_registry_mutex]: 1 dong SANITIZED; khong lay tai khoan, token, payment hay provider secret.
INSERT [dbo].[ai_registry_mutex]([id]) VALUES(1);
GO
-- Nap [dbo].[categories]: 4 dong CATALOG; khong lay tai khoan, token, payment hay provider secret.
SET IDENTITY_INSERT [dbo].[categories] ON;
INSERT [dbo].[categories]([id],[created_at],[description],[display_order],[name],[slug],[updated_at]) VALUES(1,N'2026-10-25T00:08:41.4470440+07:00',N'Luyện nghe chép chính tả mỗi ngày, câu ngắn dễ theo.',1,N'Nghe chép chính tả hằng ngày',N'daily-dictation',N'2026-10-25T00:08:41.4470440+07:00');
INSERT [dbo].[categories]([id],[created_at],[description],[display_order],[name],[slug],[updated_at]) VALUES(2,N'2026-10-25T00:08:41.4470440+07:00',N'Hội thoại đời thường: mua sắm, ăn uống, hỏi đường.',2,N'Hội thoại hằng ngày',N'hoi-thoai-hang-ngay',N'2026-10-25T00:08:41.4470440+07:00');
INSERT [dbo].[categories]([id],[created_at],[description],[display_order],[name],[slug],[updated_at]) VALUES(3,N'2026-10-25T00:08:41.4470440+07:00',N'Câu hỏi và câu trả lời thường gặp khi phỏng vấn.',3,N'Phỏng vấn xin việc',N'phong-van-xin-viec',N'2026-10-25T00:08:41.4470440+07:00');
INSERT [dbo].[categories]([id],[created_at],[description],[display_order],[name],[slug],[updated_at]) VALUES(4,N'2026-10-25T00:08:41.4470440+07:00',N'Chủ đề lớp học, học sinh - giáo viên.',4,N'Học tập & trường lớp',N'hoc-tap-truong-lop',N'2026-10-25T00:08:41.4470440+07:00');
SET IDENTITY_INSERT [dbo].[categories] OFF;
GO
-- Nap [dbo].[topic_revision]: 1 dong CATALOG; khong lay tai khoan, token, payment hay provider secret.
INSERT [dbo].[topic_revision]([id],[revision]) VALUES(1,5);
GO
-- Nap [dbo].[topics]: 5 dong CATALOG; khong lay tai khoan, token, payment hay provider secret.
SET IDENTITY_INSERT [dbo].[topics] ON;
INSERT [dbo].[topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES(1,N'Du lịch',N'Travel',N'du-lich-8eae3849c75540bcaa800e1fb5cd44a0',N'Sân bay, khách sạn và những chuyến đi.',1,4,N'2026-11-18T19:02:45.3100730+00:00');
INSERT [dbo].[topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES(2,N'Đời sống',N'Daily Life',N'doi-song',N'Các tình huống giao tiếp hằng ngày: quán cà phê, mua sắm, sinh hoạt.',1,1,N'2026-11-26T13:46:10.1200440+07:00');
INSERT [dbo].[topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES(3,N'Công việc',N'Work & Career',N'cong-viec',N'Phỏng vấn xin việc, họp nhóm, thuyết trình và cân bằng công việc.',1,1,N'2026-11-26T13:46:10.1206010+07:00');
INSERT [dbo].[topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES(4,N'Sức khỏe',N'Health',N'suc-khoe',N'Khám bệnh, hiệu thuốc, lối sống lành mạnh và thể chất.',1,1,N'2026-11-26T13:46:10.1206010+07:00');
INSERT [dbo].[topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES(5,N'Công nghệ & Xã hội',N'Technology & Society',N'cong-nghe',N'Trí tuệ nhân tạo, làm việc số và các thảo luận chuyên sâu.',1,1,N'2026-11-26T13:46:10.1206010+07:00');
SET IDENTITY_INSERT [dbo].[topics] OFF;
GO
-- Xac minh FK/CHECK cua dbo.ai_allowance_adjustments sau nap du lieu.
ALTER TABLE [dbo].[ai_allowance_adjustments] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.ai_allowance_audit sau nap du lieu.
ALTER TABLE [dbo].[ai_allowance_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.ai_allowance_baselines sau nap du lieu.
ALTER TABLE [dbo].[ai_allowance_baselines] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.ai_allowance_policies sau nap du lieu.
ALTER TABLE [dbo].[ai_allowance_policies] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.ai_call_events sau nap du lieu.
ALTER TABLE [dbo].[ai_call_events] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.ai_connection_versions sau nap du lieu.
ALTER TABLE [dbo].[ai_connection_versions] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.ai_registry_audit sau nap du lieu.
ALTER TABLE [dbo].[ai_registry_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.ai_registry_mutex sau nap du lieu.
ALTER TABLE [dbo].[ai_registry_mutex] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.ai_runtime_heartbeats sau nap du lieu.
ALTER TABLE [dbo].[ai_runtime_heartbeats] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.ai_task_bindings sau nap du lieu.
ALTER TABLE [dbo].[ai_task_bindings] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.ai_voice_policies sau nap du lieu.
ALTER TABLE [dbo].[ai_voice_policies] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.ai_voice_policy_audit sau nap du lieu.
ALTER TABLE [dbo].[ai_voice_policy_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.ai_voice_samples sau nap du lieu.
ALTER TABLE [dbo].[ai_voice_samples] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.categories sau nap du lieu.
ALTER TABLE [dbo].[categories] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.learning_active_sessions sau nap du lieu.
ALTER TABLE [dbo].[learning_active_sessions] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.learning_activity_cursors sau nap du lieu.
ALTER TABLE [dbo].[learning_activity_cursors] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.learning_activity_windows sau nap du lieu.
ALTER TABLE [dbo].[learning_activity_windows] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.premium_payments sau nap du lieu.
ALTER TABLE [dbo].[premium_payments] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.topic_audit sau nap du lieu.
ALTER TABLE [dbo].[topic_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.topic_revision sau nap du lieu.
ALTER TABLE [dbo].[topic_revision] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.topics sau nap du lieu.
ALTER TABLE [dbo].[topics] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.user_daily_activities sau nap du lieu.
ALTER TABLE [dbo].[user_daily_activities] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Doi chieu so bang va so dong tung bang truoc READY.
IF (SELECT COUNT_BIG(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation')<>22 THROW 51239,N'So bang khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_allowance_adjustments])<>0 THROW 51239,N'So dong dbo.ai_allowance_adjustments khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_allowance_audit])<>0 THROW 51239,N'So dong dbo.ai_allowance_audit khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_allowance_baselines])<>0 THROW 51239,N'So dong dbo.ai_allowance_baselines khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_allowance_policies])<>10 THROW 51239,N'So dong dbo.ai_allowance_policies khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_call_events])<>0 THROW 51239,N'So dong dbo.ai_call_events khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_connection_versions])<>0 THROW 51239,N'So dong dbo.ai_connection_versions khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_registry_audit])<>0 THROW 51239,N'So dong dbo.ai_registry_audit khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_registry_mutex])<>1 THROW 51239,N'So dong dbo.ai_registry_mutex khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_runtime_heartbeats])<>0 THROW 51239,N'So dong dbo.ai_runtime_heartbeats khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_task_bindings])<>0 THROW 51239,N'So dong dbo.ai_task_bindings khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_voice_policies])<>0 THROW 51239,N'So dong dbo.ai_voice_policies khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_voice_policy_audit])<>0 THROW 51239,N'So dong dbo.ai_voice_policy_audit khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_voice_samples])<>0 THROW 51239,N'So dong dbo.ai_voice_samples khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[categories])<>4 THROW 51239,N'So dong dbo.categories khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[learning_active_sessions])<>0 THROW 51239,N'So dong dbo.learning_active_sessions khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[learning_activity_cursors])<>0 THROW 51239,N'So dong dbo.learning_activity_cursors khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[learning_activity_windows])<>0 THROW 51239,N'So dong dbo.learning_activity_windows khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[premium_payments])<>0 THROW 51239,N'So dong dbo.premium_payments khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[topic_audit])<>0 THROW 51239,N'So dong dbo.topic_audit khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[topic_revision])<>1 THROW 51239,N'So dong dbo.topic_revision khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[topics])<>5 THROW 51239,N'So dong dbo.topics khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[user_daily_activities])<>0 THROW 51239,N'So dong dbo.user_daily_activities khong khop.',1;
-- Tu choi constraint chua trusted; READY chi sau khi tat ca kiem tra thanh cong.
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) THROW 51239,N'Constraint chua trusted.',1;
UPDATE dbo.bootstrap_installation SET status=N'READY' WHERE package_id=N'tnenglish-clean-20261213_v9';
COMMIT TRANSACTION;
-- SELECT xac minh goi da cai.
SELECT DB_NAME() AS database_name,package_id,status FROM dbo.bootstrap_installation;
GO
SET NOEXEC OFF;
GO
