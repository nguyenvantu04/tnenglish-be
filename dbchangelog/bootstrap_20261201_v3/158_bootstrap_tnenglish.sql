/* 158 - Bootstrap sạch tnenglish, gói tnenglish-clean-20261201_v3.
Chỉ DB mới/rỗng; từ chối DB đang dùng hoặc marker gói khác. Không nâng cấp/ghi đè.
Schema giữ bảng nghiệp vụ; chỉ seed catalog allowlist. Không users/lịch sử/payment/API key.
Không BREAKING với DB hiện hữu vì guard từ chối trước khi ghi.
Rollback: lỗi tự rollback transaction DB này; DB rỗng có thể còn. Không tự DROP.
Nếu cần bỏ cài đặt, operator kiểm tra marker/tên DB, backup mọi dữ liệu mới rồi xử lý thủ công.
Không dùng bootstrap để rollback DB đã học hoặc đã chỉnh sửa. */
SET NOCOUNT ON;
SET XACT_ABORT ON;
-- Các SET bắt buộc cho filtered index/computed index và INSERT tương thích SQL Server.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
USE [master];
GO
-- Tạo DB nếu chưa có, giữ collation nguồn; không đổi collation DB đã tồn tại.
IF DB_ID(N'tnenglish') IS NULL EXEC(N'CREATE DATABASE [tnenglish] COLLATE SQL_Latin1_General_CP1_CI_AS');
GO
USE [tnenglish];
GO
-- Guard fail-closed: chỉ cho DB rỗng, hoặc bỏ qua DB READY đúng gói.
IF OBJECT_ID(N'dbo.bootstrap_installation',N'U') IS NOT NULL
BEGIN
 DECLARE @ready bit=0;
 EXEC sys.sp_executesql N'SELECT @r=1 FROM dbo.bootstrap_installation WHERE package_id=N''tnenglish-clean-20261201_v3'' AND status=N''READY''',N'@r bit OUTPUT',@r=@ready OUTPUT;
 IF @ready<>1 THROW 51148,N'Marker bootstrap không hợp lệ; không ghi đè.',1;
 PRINT N'BOOTSTRAP_SKIP_READY tnenglish';
 SET NOEXEC ON;
END
ELSE IF EXISTS(SELECT 1 FROM sys.tables WHERE is_ms_shipped=0) THROW 51148,N'DB đã có bảng; cần migration, không chạy bootstrap.',1;
GO
BEGIN TRANSACTION;
GO
-- Marker và toàn bộ schema/seed cùng transaction; READY chỉ sau xác minh.
CREATE TABLE dbo.bootstrap_installation(package_id nvarchar(100) NOT NULL PRIMARY KEY,status nvarchar(20) NOT NULL CHECK(status IN(N'INSTALLING',N'READY')),installed_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME());
INSERT dbo.bootstrap_installation(package_id,status) VALUES(N'tnenglish-clean-20261201_v3',N'INSTALLING');
GO
-- Khối schema 1: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 2: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 3: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 4: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 5: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 6: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 7: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 8: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 9: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 10: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 11: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 12: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 13: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 14: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 15: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 16: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 17: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 18: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 19: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 20: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 21: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 22: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 23: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 24: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 25: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 26: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 27: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 28: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 29: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 30: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 31: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 32: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 33: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 34: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 35: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 36: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 37: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 38: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [dbo].[ai_registry_mutex](
	[id] [int] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 39: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 40: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 41: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 42: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 43: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 44: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 45: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 46: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 47: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 48: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 49: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 50: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 51: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 52: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 53: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 54: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 55: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 56: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 57: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 58: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 59: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 60: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 61: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 62: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 63: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 64: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 65: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 66: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 67: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 68: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 69: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 70: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 71: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 72: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 73: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 74: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 75: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 76: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 77: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 78: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 79: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 80: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 81: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 82: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 83: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 84: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 85: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 86: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [dbo].[topic_revision](
	[id] [int] NOT NULL,
	[revision] [bigint] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 87: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 88: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 89: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 90: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 91: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 92: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 93: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 94: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_ai_allowance_audit_user] ON [dbo].[ai_allowance_audit]
(
	[user_id] ASC,
	[id] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 95: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_ai_call_events_time] ON [dbo].[ai_call_events]
(
	[occurred_at] DESC
)
INCLUDE([task],[connection_id],[outcome],[latency_ms]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 96: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 97: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE UNIQUE NONCLUSTERED INDEX [UKoul14ho7bctbefv8jywp5v3i2] ON [dbo].[categories]
(
	[slug] ASC
)
WHERE ([slug] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 98: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 99: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [ix_learning_active_user_day] ON [dbo].[learning_active_sessions]
(
	[user_id] ASC,
	[activity_date] ASC
)
INCLUDE([active_seconds]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 100: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [idx_premium_payments_order_code] ON [dbo].[premium_payments]
(
	[order_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 101: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 102: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [idx_premium_payments_txn_ref] ON [dbo].[premium_payments]
(
	[txn_ref] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 103: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 104: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [idx_premium_payments_user_id] ON [dbo].[premium_payments]
(
	[user_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 105: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_allowance_adjustments] ADD  DEFAULT ((0)) FOR [bonus]
GO
-- Khối schema 106: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_allowance_adjustments] ADD  DEFAULT ((0)) FOR [blocked]
GO
-- Khối schema 107: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_allowance_adjustments] ADD  DEFAULT ((0)) FOR [revision]
GO
-- Khối schema 108: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_allowance_audit] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 109: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_allowance_baselines] ADD  DEFAULT (sysutcdatetime()) FOR [observed_at]
GO
-- Khối schema 110: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_allowance_policies] ADD  DEFAULT ((0)) FOR [revision]
GO
-- Khối schema 111: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_allowance_policies] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khối schema 112: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_connection_versions] ADD  CONSTRAINT [DF_ai_connection_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 113: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_connection_versions] ADD  CONSTRAINT [DF_ai_connection_region]  DEFAULT (N'') FOR [region]
GO
-- Khối schema 114: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_connection_versions] ADD  CONSTRAINT [DF_ai_connection_voice]  DEFAULT (N'') FOR [voice]
GO
-- Khối schema 115: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_connection_versions] ADD  CONSTRAINT [DF_ai_connection_agent]  DEFAULT (N'') FOR [agent_name]
GO
-- Khối schema 116: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_registry_audit] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 117: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_task_bindings] ADD  CONSTRAINT [DF_ai_binding_revision]  DEFAULT ((0)) FOR [revision]
GO
-- Khối schema 118: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_task_bindings] ADD  CONSTRAINT [DF_ai_binding_updated]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khối schema 119: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_voice_policies] ADD  CONSTRAINT [DF_ai_voice_policy_updated]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khối schema 120: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_voice_policy_audit] ADD  CONSTRAINT [DF_ai_voice_audit_at]  DEFAULT (sysutcdatetime()) FOR [occurred_at]
GO
-- Khối schema 121: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_voice_samples] ADD  CONSTRAINT [DF_ai_voice_sample_verified]  DEFAULT (sysutcdatetime()) FOR [verified_at]
GO
-- Khối schema 122: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[learning_active_sessions] ADD  CONSTRAINT [df_learning_active_seconds]  DEFAULT ((0)) FOR [active_seconds]
GO
-- Khối schema 123: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[topics] ADD  DEFAULT ((1)) FOR [is_active]
GO
-- Khối schema 124: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[topics] ADD  DEFAULT ((0)) FOR [topic_version]
GO
-- Khối schema 125: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[topics] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 126: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_task_bindings]  WITH CHECK ADD FOREIGN KEY([connection_id])
REFERENCES [dbo].[ai_connection_versions] ([id])
GO
-- Khối schema 127: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_voice_policies]  WITH CHECK ADD  CONSTRAINT [FK_ai_voice_policy_connection] FOREIGN KEY([connection_id])
REFERENCES [dbo].[ai_connection_versions] ([id])
GO
-- Khối schema 128: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_voice_policies] CHECK CONSTRAINT [FK_ai_voice_policy_connection]
GO
-- Khối schema 129: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_voice_samples]  WITH CHECK ADD  CONSTRAINT [FK_ai_voice_sample_connection] FOREIGN KEY([connection_id])
REFERENCES [dbo].[ai_connection_versions] ([id])
GO
-- Khối schema 130: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_voice_samples] CHECK CONSTRAINT [FK_ai_voice_sample_connection]
GO
-- Khối schema 131: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[learning_activity_cursors]  WITH CHECK ADD  CONSTRAINT [fk_learning_cursor_receipt] FOREIGN KEY([receipt_id])
REFERENCES [dbo].[learning_active_sessions] ([id])
GO
-- Khối schema 132: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[learning_activity_cursors] CHECK CONSTRAINT [fk_learning_cursor_receipt]
GO
-- Khối schema 133: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_allowance_adjustments]  WITH CHECK ADD  CONSTRAINT [CK_ai_allowance_bonus] CHECK  (([bonus]>=(0) AND [bonus]<=(1000000)))
GO
-- Khối schema 134: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_allowance_adjustments] CHECK CONSTRAINT [CK_ai_allowance_bonus]
GO
-- Khối schema 135: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_allowance_baselines]  WITH CHECK ADD  CONSTRAINT [CK_ai_allowance_baseline] CHECK  (([daily_limit]>=(1) AND [daily_limit]<=(1000000)))
GO
-- Khối schema 136: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_allowance_baselines] CHECK CONSTRAINT [CK_ai_allowance_baseline]
GO
-- Khối schema 137: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_allowance_policies]  WITH CHECK ADD  CONSTRAINT [CK_ai_allowance_limit] CHECK  (([daily_limit] IS NULL OR [daily_limit]>=(0) AND [daily_limit]<=(1000000)))
GO
-- Khối schema 138: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_allowance_policies] CHECK CONSTRAINT [CK_ai_allowance_limit]
GO
-- Khối schema 139: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_allowance_policies]  WITH CHECK ADD  CONSTRAINT [CK_ai_allowance_plan] CHECK  (([plan]='PREMIUM' OR [plan]='FREE'))
GO
-- Khối schema 140: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_allowance_policies] CHECK CONSTRAINT [CK_ai_allowance_plan]
GO
-- Khối schema 141: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_call_events]  WITH CHECK ADD  CONSTRAINT [CK_ai_call_latency] CHECK  (([latency_ms]>=(0)))
GO
-- Khối schema 142: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_call_events] CHECK CONSTRAINT [CK_ai_call_latency]
GO
-- Khối schema 143: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_call_events]  WITH CHECK ADD  CONSTRAINT [CK_ai_call_outcome] CHECK  (([outcome]='PROVIDER_ERROR' OR [outcome]='INVALID_RESPONSE' OR [outcome]='TIMEOUT' OR [outcome]='RATE_LIMITED' OR [outcome]='AUTH_FAILED' OR [outcome]='SUCCESS'))
GO
-- Khối schema 144: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_call_events] CHECK CONSTRAINT [CK_ai_call_outcome]
GO
-- Khối schema 145: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_call_events]  WITH CHECK ADD  CONSTRAINT [CK_ai_call_task] CHECK  (([task]='speaking.text' OR [task]='vocabulary.word-lookup' OR [task]='vocabulary.context-reading' OR [task]='writing.grading' OR [task]='reading.explanation'))
GO
-- Khối schema 146: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_call_events] CHECK CONSTRAINT [CK_ai_call_task]
GO
-- Khối schema 147: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_connection_versions]  WITH CHECK ADD  CONSTRAINT [CK_ai_connection_capability] CHECK  (([capability]='LIVEKIT' OR [capability]='TTS_ELEVENLABS' OR [capability]='TTS_GEMINI' OR [capability]='AZURE_PRONUNCIATION' OR [capability]='REALTIME_GEMINI' OR [capability]='STT_OPENAI' OR [capability]='TEXT_LLM'))
GO
-- Khối schema 148: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_connection_versions] CHECK CONSTRAINT [CK_ai_connection_capability]
GO
-- Khối schema 149: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_registry_mutex]  WITH CHECK ADD CHECK  (([id]=(1)))
GO
-- Khối schema 150: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_runtime_heartbeats]  WITH CHECK ADD  CONSTRAINT [CK_ai_runtime_source] CHECK  (([source]='UNRESOLVED' OR [source]='MODULE' OR [source]='SHARED'))
GO
-- Khối schema 151: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_runtime_heartbeats] CHECK CONSTRAINT [CK_ai_runtime_source]
GO
-- Khối schema 152: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_runtime_heartbeats]  WITH CHECK ADD  CONSTRAINT [CK_ai_runtime_task] CHECK  (([task]='speaking.livekit' OR [task]='speaking.tts' OR [task]='speaking.voice-preview' OR [task]='speaking.realtime' OR [task]='shadowing.pronunciation' OR [task]='speaking.stt' OR [task]='shadowing.stt' OR [task]='dictation.stt' OR [task]='speaking.text' OR [task]='vocabulary.word-lookup' OR [task]='vocabulary.context-reading' OR [task]='writing.grading' OR [task]='reading.explanation'))
GO
-- Khối schema 153: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_runtime_heartbeats] CHECK CONSTRAINT [CK_ai_runtime_task]
GO
-- Khối schema 154: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_task_bindings]  WITH CHECK ADD  CONSTRAINT [CK_ai_binding_task] CHECK  (([task]='speaking.livekit' OR [task]='speaking.tts' OR [task]='speaking.voice-preview' OR [task]='speaking.realtime' OR [task]='shadowing.pronunciation' OR [task]='speaking.stt' OR [task]='shadowing.stt' OR [task]='dictation.stt' OR [task]='speaking.text' OR [task]='vocabulary.word-lookup' OR [task]='vocabulary.context-reading' OR [task]='writing.grading' OR [task]='reading.explanation'))
GO
-- Khối schema 155: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_task_bindings] CHECK CONSTRAINT [CK_ai_binding_task]
GO
-- Khối schema 156: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_voice_policies]  WITH CHECK ADD  CONSTRAINT [CK_ai_voice_policy_json] CHECK  ((isjson([voices_json])=(1)))
GO
-- Khối schema 157: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_voice_policies] CHECK CONSTRAINT [CK_ai_voice_policy_json]
GO
-- Khối schema 158: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_voice_policies]  WITH CHECK ADD  CONSTRAINT [CK_ai_voice_policy_revision] CHECK  (([revision]>(0)))
GO
-- Khối schema 159: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_voice_policies] CHECK CONSTRAINT [CK_ai_voice_policy_revision]
GO
-- Khối schema 160: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_voice_policies]  WITH CHECK ADD  CONSTRAINT [CK_ai_voice_policy_task] CHECK  (([task]='speaking.tts' OR [task]='speaking.voice-preview' OR [task]='speaking.realtime'))
GO
-- Khối schema 161: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_voice_policies] CHECK CONSTRAINT [CK_ai_voice_policy_task]
GO
-- Khối schema 162: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_voice_samples]  WITH CHECK ADD  CONSTRAINT [CK_ai_voice_sample_mime] CHECK  (([mime]='audio/mpeg' OR [mime]='audio/wav'))
GO
-- Khối schema 163: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_voice_samples] CHECK CONSTRAINT [CK_ai_voice_sample_mime]
GO
-- Khối schema 164: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_voice_samples]  WITH CHECK ADD  CONSTRAINT [CK_ai_voice_sample_size] CHECK  ((datalength([audio])>(44) AND datalength([audio])<=(2097152)))
GO
-- Khối schema 165: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[ai_voice_samples] CHECK CONSTRAINT [CK_ai_voice_sample_size]
GO
-- Khối schema 166: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[learning_active_sessions]  WITH CHECK ADD  CONSTRAINT [ck_learning_active_seconds] CHECK  (([active_seconds]>=(0) AND [active_seconds]<=(14400)))
GO
-- Khối schema 167: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[learning_active_sessions] CHECK CONSTRAINT [ck_learning_active_seconds]
GO
-- Khối schema 168: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[learning_active_sessions]  WITH CHECK ADD  CONSTRAINT [ck_learning_active_skill] CHECK  (([skill]='WRITING' OR [skill]='READING' OR [skill]='SPEAKING' OR [skill]='VOCABULARY' OR [skill]='SHADOWING' OR [skill]='DICTATION'))
GO
-- Khối schema 169: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[learning_active_sessions] CHECK CONSTRAINT [ck_learning_active_skill]
GO
-- Khối schema 170: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[learning_activity_cursors]  WITH CHECK ADD  CONSTRAINT [ck_learning_cursor_seconds] CHECK  (([processed_seconds]>=(0) AND [processed_seconds]<=(14400)))
GO
-- Khối schema 171: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[learning_activity_cursors] CHECK CONSTRAINT [ck_learning_cursor_seconds]
GO
-- Khối schema 172: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[premium_payments]  WITH CHECK ADD CHECK  (([package_type]='ONE_YEAR' OR [package_type]='THREE_MONTHS' OR [package_type]='ONE_MONTH'))
GO
-- Khối schema 173: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[premium_payments]  WITH CHECK ADD CHECK  (([status]='FAILED' OR [status]='PAID' OR [status]='PENDING'))
GO
-- Tạm tắt constraint của dbo.ai_allowance_adjustments trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[ai_allowance_adjustments] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.ai_allowance_audit trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[ai_allowance_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.ai_allowance_baselines trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[ai_allowance_baselines] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.ai_allowance_policies trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[ai_allowance_policies] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.ai_call_events trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[ai_call_events] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.ai_connection_versions trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[ai_connection_versions] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.ai_registry_audit trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[ai_registry_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.ai_registry_mutex trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[ai_registry_mutex] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.ai_runtime_heartbeats trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[ai_runtime_heartbeats] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.ai_task_bindings trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[ai_task_bindings] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.ai_voice_policies trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[ai_voice_policies] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.ai_voice_policy_audit trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[ai_voice_policy_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.ai_voice_samples trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[ai_voice_samples] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.categories trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[categories] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.learning_active_sessions trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[learning_active_sessions] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.learning_activity_cursors trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[learning_activity_cursors] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.learning_activity_windows trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[learning_activity_windows] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.premium_payments trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[premium_payments] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.topic_audit trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[topic_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.topic_revision trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[topic_revision] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.topics trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[topics] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.user_daily_activities trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[user_daily_activities] NOCHECK CONSTRAINT ALL;
GO
-- Seed dbo.ai_allowance_policies: 10 dòng SANITIZED; giữ ID nội dung, không mang dữ liệu người học/provider.
INSERT dbo.[ai_allowance_policies]([feature],[plan],[daily_limit],[revision],[updated_at]) VALUES(N'reading.explanation',N'FREE',NULL,0,N'2026-11-30T00:00:00.0000000');
INSERT dbo.[ai_allowance_policies]([feature],[plan],[daily_limit],[revision],[updated_at]) VALUES(N'reading.explanation',N'PREMIUM',NULL,0,N'2026-11-30T00:00:00.0000000');
INSERT dbo.[ai_allowance_policies]([feature],[plan],[daily_limit],[revision],[updated_at]) VALUES(N'speaking.practice',N'FREE',NULL,0,N'2026-11-30T00:00:00.0000000');
INSERT dbo.[ai_allowance_policies]([feature],[plan],[daily_limit],[revision],[updated_at]) VALUES(N'speaking.practice',N'PREMIUM',NULL,0,N'2026-11-30T00:00:00.0000000');
INSERT dbo.[ai_allowance_policies]([feature],[plan],[daily_limit],[revision],[updated_at]) VALUES(N'vocabulary.context-reading',N'FREE',NULL,0,N'2026-11-30T00:00:00.0000000');
INSERT dbo.[ai_allowance_policies]([feature],[plan],[daily_limit],[revision],[updated_at]) VALUES(N'vocabulary.context-reading',N'PREMIUM',NULL,0,N'2026-11-30T00:00:00.0000000');
INSERT dbo.[ai_allowance_policies]([feature],[plan],[daily_limit],[revision],[updated_at]) VALUES(N'vocabulary.word-lookup',N'FREE',NULL,0,N'2026-11-30T00:00:00.0000000');
INSERT dbo.[ai_allowance_policies]([feature],[plan],[daily_limit],[revision],[updated_at]) VALUES(N'vocabulary.word-lookup',N'PREMIUM',NULL,0,N'2026-11-30T00:00:00.0000000');
INSERT dbo.[ai_allowance_policies]([feature],[plan],[daily_limit],[revision],[updated_at]) VALUES(N'writing.grading',N'FREE',NULL,0,N'2026-11-30T00:00:00.0000000');
INSERT dbo.[ai_allowance_policies]([feature],[plan],[daily_limit],[revision],[updated_at]) VALUES(N'writing.grading',N'PREMIUM',NULL,0,N'2026-11-30T00:00:00.0000000');
GO
-- Seed dbo.ai_registry_mutex: 1 dòng SANITIZED; giữ ID nội dung, không mang dữ liệu người học/provider.
INSERT dbo.[ai_registry_mutex]([id]) VALUES(1);
GO
-- Seed dbo.categories: 4 dòng CATALOG; giữ ID nội dung, không mang dữ liệu người học/provider.
SET IDENTITY_INSERT dbo.[categories] ON;
INSERT dbo.[categories]([id],[created_at],[description],[display_order],[name],[slug],[updated_at]) VALUES(1,N'2026-10-25T00:08:41.4470440+07:00',N'Luyện nghe chép chính tả mỗi ngày, câu ngắn dễ theo.',1,N'Nghe chép chính tả hằng ngày',N'daily-dictation',N'2026-10-25T00:08:41.4470440+07:00');
INSERT dbo.[categories]([id],[created_at],[description],[display_order],[name],[slug],[updated_at]) VALUES(2,N'2026-10-25T00:08:41.4470440+07:00',N'Hội thoại đời thường: mua sắm, ăn uống, hỏi đường.',2,N'Hội thoại hằng ngày',N'hoi-thoai-hang-ngay',N'2026-10-25T00:08:41.4470440+07:00');
INSERT dbo.[categories]([id],[created_at],[description],[display_order],[name],[slug],[updated_at]) VALUES(3,N'2026-10-25T00:08:41.4470440+07:00',N'Câu hỏi và câu trả lời thường gặp khi phỏng vấn.',3,N'Phỏng vấn xin việc',N'phong-van-xin-viec',N'2026-10-25T00:08:41.4470440+07:00');
INSERT dbo.[categories]([id],[created_at],[description],[display_order],[name],[slug],[updated_at]) VALUES(4,N'2026-10-25T00:08:41.4470440+07:00',N'Chủ đề lớp học, học sinh - giáo viên.',4,N'Học tập & trường lớp',N'hoc-tap-truong-lop',N'2026-10-25T00:08:41.4470440+07:00');
SET IDENTITY_INSERT dbo.[categories] OFF;
GO
-- Seed dbo.topic_revision: 1 dòng CATALOG; giữ ID nội dung, không mang dữ liệu người học/provider.
INSERT dbo.[topic_revision]([id],[revision]) VALUES(1,5);
GO
-- Seed dbo.topics: 5 dòng CATALOG; giữ ID nội dung, không mang dữ liệu người học/provider.
SET IDENTITY_INSERT dbo.[topics] ON;
INSERT dbo.[topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES(1,N'Du lịch',N'Travel',N'du-lich-8eae3849c75540bcaa800e1fb5cd44a0',N'Sân bay, khách sạn và những chuyến đi.',1,4,N'2026-11-18T19:02:45.3100730+00:00');
INSERT dbo.[topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES(2,N'Đời sống',N'Daily Life',N'doi-song',N'Các tình huống giao tiếp hằng ngày: quán cà phê, mua sắm, sinh hoạt.',1,1,N'2026-11-26T13:46:10.1200440+07:00');
INSERT dbo.[topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES(3,N'Công việc',N'Work & Career',N'cong-viec',N'Phỏng vấn xin việc, họp nhóm, thuyết trình và cân bằng công việc.',1,1,N'2026-11-26T13:46:10.1206010+07:00');
INSERT dbo.[topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES(4,N'Sức khỏe',N'Health',N'suc-khoe',N'Khám bệnh, hiệu thuốc, lối sống lành mạnh và thể chất.',1,1,N'2026-11-26T13:46:10.1206010+07:00');
INSERT dbo.[topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES(5,N'Công nghệ & Xã hội',N'Technology & Society',N'cong-nghe',N'Trí tuệ nhân tạo, làm việc số và các thảo luận chuyên sâu.',1,1,N'2026-11-26T13:46:10.1206010+07:00');
SET IDENTITY_INSERT dbo.[topics] OFF;
GO
-- Xác minh FK/CHECK dbo.ai_allowance_adjustments trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[ai_allowance_adjustments] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.ai_allowance_audit trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[ai_allowance_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.ai_allowance_baselines trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[ai_allowance_baselines] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.ai_allowance_policies trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[ai_allowance_policies] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.ai_call_events trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[ai_call_events] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.ai_connection_versions trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[ai_connection_versions] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.ai_registry_audit trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[ai_registry_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.ai_registry_mutex trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[ai_registry_mutex] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.ai_runtime_heartbeats trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[ai_runtime_heartbeats] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.ai_task_bindings trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[ai_task_bindings] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.ai_voice_policies trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[ai_voice_policies] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.ai_voice_policy_audit trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[ai_voice_policy_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.ai_voice_samples trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[ai_voice_samples] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.categories trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[categories] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.learning_active_sessions trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[learning_active_sessions] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.learning_activity_cursors trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[learning_activity_cursors] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.learning_activity_windows trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[learning_activity_windows] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.premium_payments trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[premium_payments] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.topic_audit trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[topic_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.topic_revision trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[topic_revision] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.topics trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[topics] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.user_daily_activities trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[user_daily_activities] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh đầy đủ số bảng và số dòng trước khi xác nhận READY.
IF (SELECT COUNT_BIG(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation')<>22 THROW 51148,N'Số bảng bootstrap không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[ai_allowance_adjustments])<>0 THROW 51148,N'Số dòng ai_allowance_adjustments không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[ai_allowance_audit])<>0 THROW 51148,N'Số dòng ai_allowance_audit không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[ai_allowance_baselines])<>0 THROW 51148,N'Số dòng ai_allowance_baselines không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[ai_allowance_policies])<>10 THROW 51148,N'Số dòng ai_allowance_policies không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[ai_call_events])<>0 THROW 51148,N'Số dòng ai_call_events không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[ai_connection_versions])<>0 THROW 51148,N'Số dòng ai_connection_versions không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[ai_registry_audit])<>0 THROW 51148,N'Số dòng ai_registry_audit không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[ai_registry_mutex])<>1 THROW 51148,N'Số dòng ai_registry_mutex không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[ai_runtime_heartbeats])<>0 THROW 51148,N'Số dòng ai_runtime_heartbeats không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[ai_task_bindings])<>0 THROW 51148,N'Số dòng ai_task_bindings không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[ai_voice_policies])<>0 THROW 51148,N'Số dòng ai_voice_policies không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[ai_voice_policy_audit])<>0 THROW 51148,N'Số dòng ai_voice_policy_audit không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[ai_voice_samples])<>0 THROW 51148,N'Số dòng ai_voice_samples không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[categories])<>4 THROW 51148,N'Số dòng categories không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[learning_active_sessions])<>0 THROW 51148,N'Số dòng learning_active_sessions không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[learning_activity_cursors])<>0 THROW 51148,N'Số dòng learning_activity_cursors không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[learning_activity_windows])<>0 THROW 51148,N'Số dòng learning_activity_windows không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[premium_payments])<>0 THROW 51148,N'Số dòng premium_payments không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[topic_audit])<>0 THROW 51148,N'Số dòng topic_audit không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[topic_revision])<>1 THROW 51148,N'Số dòng topic_revision không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[topics])<>5 THROW 51148,N'Số dòng topics không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[user_daily_activities])<>0 THROW 51148,N'Số dòng user_daily_activities không khớp.',1;
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) THROW 51148,N'Constraint chưa trusted.',1;
UPDATE dbo.bootstrap_installation SET status=N'READY' WHERE package_id=N'tnenglish-clean-20261201_v3';
COMMIT TRANSACTION;
SELECT DB_NAME() AS database_name,package_id,status FROM dbo.bootstrap_installation;
GO
SET NOEXEC OFF;
GO
