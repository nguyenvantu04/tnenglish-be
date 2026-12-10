/* 233 - Bootstrap sạch tnenglish_listening, gói tnenglish-clean-20261210_v8.
Chỉ cho DB mới/rỗng hoặc marker READY đúng gói, không nâng cấp DB đang dùng.
Nguồn catalog allowlist v4 giữ nguyên, không seed tài khoản, lịch sử, thanh toán hoặc secret.
Rollback: lỗi đóng sqlcmd làm rollback DB đang xử lý; DB đã READY không tự xóa.
Muốn bỏ cài đặt: operator xác minh đúng DB mới, backup dữ liệu phát sinh rồi xử lý thủ công.
Không dùng snapshot này để khôi phục DB đã hoạt động. */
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
-- Chỉ tạo nếu DB chưa tồn tại, không sửa hoặc thay thế DB khác.
IF DB_ID(N'tnenglish_listening') IS NULL EXEC(N'CREATE DATABASE [tnenglish_listening] COLLATE SQL_Latin1_General_CP1_CI_AS');
GO
USE [tnenglish_listening];
GO
-- Fail closed khi có schema/dữ liệu hoặc marker không thuộc gói này.
IF OBJECT_ID(N'dbo.bootstrap_installation',N'U') IS NOT NULL
BEGIN
 DECLARE @ready bit=0;
 EXEC sys.sp_executesql N'SELECT @r=1 FROM dbo.bootstrap_installation WHERE package_id=N''tnenglish-clean-20261210_v8'' AND status=N''READY''',N'@r bit OUTPUT',@r=@ready OUTPUT;
 IF @ready<>1 THROW 51185,N'Marker không khớp v8; dùng migration cho DB hiện hữu.',1;
 PRINT N'BOOTSTRAP_SKIP_READY tnenglish_listening';
 SET NOEXEC ON;
END
ELSE IF EXISTS(SELECT 1 FROM sys.tables WHERE is_ms_shipped=0)
 THROW 51185,N'DB có bảng; không ghi đè bằng bootstrap.',1;
GO
BEGIN TRANSACTION;
GO
-- Marker cùng transaction với schema/seed, chỉ READY sau kiểm tra.
CREATE TABLE dbo.bootstrap_installation(package_id nvarchar(100) NOT NULL PRIMARY KEY,status nvarchar(20) NOT NULL CHECK(status IN(N'INSTALLING',N'READY')),installed_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME());
INSERT dbo.bootstrap_installation(package_id,status) VALUES(N'tnenglish-clean-20261210_v8',N'INSTALLING');
GO
-- Schema riêng dictation, tránh hợp nhất nhầm bảng trùng tên.
IF SCHEMA_ID(N'dictation') IS NULL EXEC(N'CREATE SCHEMA [dictation] AUTHORIZATION dbo');
GO
-- Schema riêng shadowing, tránh hợp nhất nhầm bảng trùng tên.
IF SCHEMA_ID(N'shadowing') IS NULL EXEC(N'CREATE SCHEMA [shadowing] AUTHORIZATION dbo');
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
CREATE TABLE [dictation].[audio_quality_reviews](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[lesson_id] [bigint] NOT NULL,
	[report_token] [varchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[reviewer] [nvarchar](255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[note] [nvarchar](1000) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[reviewed_at] [datetime2](7) NOT NULL,
	[revoked_at] [datetime2](7) NULL,
	[report_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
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
CREATE TABLE [dictation].[cefr_levels](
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
-- Khối schema 9: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 10: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 11: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [dictation].[content_classification_audit](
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
-- Khối schema 12: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 13: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 14: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [dictation].[content_classifications](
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
-- Khối schema 15: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 16: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 17: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [dictation].[content_learning_goals](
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
-- Khối schema 18: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 19: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 20: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [dictation].[dictation_lesson_topics](
	[lesson_id] [bigint] NOT NULL,
	[topic_id] [bigint] NULL,
	[version] [bigint] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[lesson_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 21: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 22: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 23: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [dictation].[dictation_lessons](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[title] [nvarchar](255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[description] [nvarchar](1000) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[youtube_url] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[audio_url] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[thumbnail_url] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[level] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[status] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[category_id] [bigint] NULL,
	[created_by] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[created_at] [datetimeoffset](6) NULL,
	[updated_at] [datetimeoffset](6) NULL,
	[audio_quality_report] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
 CONSTRAINT [PK_dictation_lessons] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 24: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 25: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 26: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [dictation].[dictation_results](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[user_id] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[sentence_id] [bigint] NOT NULL,
	[user_answer] [nvarchar](2000) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[accuracy] [float] NOT NULL,
	[assisted] [bit] NOT NULL,
	[completed_at] [datetimeoffset](6) NULL,
 CONSTRAINT [PK_dictation_results] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 27: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 28: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 29: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [dictation].[dictation_runtime_settings](
	[id] [int] NOT NULL,
	[stt_base_url] [nvarchar](300) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[stt_model] [nvarchar](120) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[stt_api_key] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[forced_alignment_enabled] [bit] NULL,
	[ytdlp_cookies_file] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[ytdlp_cookies_from_browser] [nvarchar](40) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[ytdlp_proxy] [nvarchar](300) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[ytdlp_pot_provider_url] [nvarchar](300) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[ytdlp_player_clients] [nvarchar](120) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[ytdlp_force_ipv4] [bit] NULL,
	[ytdlp_sleep_requests] [float] NULL,
	[updated_by] [nvarchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[updated_at] [datetimeoffset](6) NOT NULL,
	[row_version] [int] NOT NULL,
 CONSTRAINT [PK_dictation_runtime_settings] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 30: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 31: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 32: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [dictation].[dictation_sentences](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[lesson_id] [bigint] NOT NULL,
	[order_index] [int] NOT NULL,
	[start_time] [float] NOT NULL,
	[end_time] [float] NOT NULL,
	[audio_url] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[transcript] [nvarchar](2000) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[word_timings] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[created_at] [datetimeoffset](6) NULL,
 CONSTRAINT [PK_dictation_sentences] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 33: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 34: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 35: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [dictation].[dictation_settings_audit](
	[id] [uniqueidentifier] NOT NULL,
	[actor_id] [nvarchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[action] [nvarchar](60) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[detail] [nvarchar](1000) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[created_at] [datetimeoffset](6) NOT NULL,
 CONSTRAINT [PK_dictation_settings_audit] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 36: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 37: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 38: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [dictation].[learning_goals](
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
-- Khối schema 39: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 40: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 41: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [dictation].[module_topic_audit](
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
-- Khối schema 42: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 43: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 44: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [dictation].[module_topics](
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
-- Khối schema 45: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 46: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 47: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 48: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [dictation].[practice_content_links](
	[module] [varchar](12) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[lesson_id] [bigint] NOT NULL,
	[version_id] [uniqueidentifier] NOT NULL,
	[linked_at] [datetimeoffset](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[module] ASC,
	[lesson_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 49: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 50: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 51: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 52: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [dictation].[practice_content_mutex](
	[id] [int] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 53: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 54: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 55: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 56: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [dictation].[practice_content_versions](
	[id] [uniqueidentifier] NOT NULL,
	[content_id] [uniqueidentifier] NOT NULL,
	[version_number] [bigint] NOT NULL,
	[fingerprint] [varchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[audio_sha256] [varchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[payload] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[origin_module] [varchar](12) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[origin_lesson_id] [bigint] NOT NULL,
	[created_by] [nvarchar](128) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[created_at] [datetimeoffset](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
 CONSTRAINT [UQ_practice_content_fingerprint] UNIQUE NONCLUSTERED 
(
	[content_id] ASC,
	[fingerprint] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
 CONSTRAINT [UQ_practice_content_version] UNIQUE NONCLUSTERED 
(
	[content_id] ASC,
	[version_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 57: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 58: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 59: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 60: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [dictation].[topic_sync_state](
	[id] [int] NOT NULL,
	[revision] [bigint] NOT NULL,
	[last_success] [datetimeoffset](6) NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 61: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 62: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 63: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [dictation].[topics](
	[id] [bigint] NOT NULL,
	[name] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[name_en] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[slug] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[topic_version] [bigint] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 64: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE UNIQUE NONCLUSTERED INDEX [UX_audio_review_active] ON [dictation].[audio_quality_reviews]
(
	[lesson_id] ASC
)
WHERE ([revoked_at] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 65: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 66: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_dictation_lessons_status] ON [dictation].[dictation_lessons]
(
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 67: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [idx_dictation_results_sentence_id] ON [dictation].[dictation_results]
(
	[sentence_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 68: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 69: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [idx_dictation_results_user_id] ON [dictation].[dictation_results]
(
	[user_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 70: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_dictation_results_sentence_id] ON [dictation].[dictation_results]
(
	[sentence_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 71: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [idx_dictation_sentences_lesson_id] ON [dictation].[dictation_sentences]
(
	[lesson_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 72: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_dictation_sentences_lesson_id] ON [dictation].[dictation_sentences]
(
	[lesson_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 73: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_dictation_settings_audit_created_at] ON [dictation].[dictation_settings_audit]
(
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 74: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 75: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_practice_content_link_version] ON [dictation].[practice_content_links]
(
	[version_id] ASC,
	[module] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 76: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[content_classification_audit] ADD  DEFAULT (sysdatetimeoffset()) FOR [created_at]
GO
-- Khối schema 77: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[content_classifications] ADD  DEFAULT ((0)) FOR [classification_version]
GO
-- Khối schema 78: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[dictation_lesson_topics] ADD  DEFAULT ((0)) FOR [version]
GO
-- Khối schema 79: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[dictation_runtime_settings] ADD  CONSTRAINT [DF_dictation_runtime_settings_updated_at]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khối schema 80: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[dictation_runtime_settings] ADD  CONSTRAINT [DF_dictation_runtime_settings_row_version]  DEFAULT ((0)) FOR [row_version]
GO
-- Khối schema 81: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[dictation_settings_audit] ADD  CONSTRAINT [DF_dictation_settings_audit_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 82: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[module_topics] ADD  CONSTRAINT [DF_module_topics_active]  DEFAULT ((1)) FOR [is_active]
GO
-- Khối schema 83: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[module_topics] ADD  CONSTRAINT [DF_module_topics_version]  DEFAULT ((0)) FOR [topic_version]
GO
-- Khối schema 84: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[module_topics] ADD  CONSTRAINT [DF_module_topics_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 85: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[practice_content_links] ADD  DEFAULT (sysdatetimeoffset()) FOR [linked_at]
GO
-- Khối schema 86: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[practice_content_versions] ADD  DEFAULT (sysdatetimeoffset()) FOR [created_at]
GO
-- Khối schema 87: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[content_learning_goals]  WITH CHECK ADD FOREIGN KEY([goal_code])
REFERENCES [dictation].[learning_goals] ([code])
GO
-- Khối schema 88: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[dictation_lesson_topics]  WITH CHECK ADD  CONSTRAINT [FK_lesson_module_topic] FOREIGN KEY([topic_id])
REFERENCES [dictation].[module_topics] ([id])
GO
-- Khối schema 89: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[dictation_lesson_topics] CHECK CONSTRAINT [FK_lesson_module_topic]
GO
-- Khối schema 90: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[dictation_lesson_topics]  WITH CHECK ADD  CONSTRAINT [FK_lesson_topic_lesson] FOREIGN KEY([lesson_id])
REFERENCES [dictation].[dictation_lessons] ([id])
ON DELETE CASCADE
GO
-- Khối schema 91: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[dictation_lesson_topics] CHECK CONSTRAINT [FK_lesson_topic_lesson]
GO
-- Khối schema 92: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[dictation_results]  WITH CHECK ADD  CONSTRAINT [FK_dictation_results_sentence] FOREIGN KEY([sentence_id])
REFERENCES [dictation].[dictation_sentences] ([id])
GO
-- Khối schema 93: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[dictation_results] CHECK CONSTRAINT [FK_dictation_results_sentence]
GO
-- Khối schema 94: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[dictation_sentences]  WITH CHECK ADD  CONSTRAINT [FK_dictation_sentences_lesson] FOREIGN KEY([lesson_id])
REFERENCES [dictation].[dictation_lessons] ([id])
GO
-- Khối schema 95: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[dictation_sentences] CHECK CONSTRAINT [FK_dictation_sentences_lesson]
GO
-- Khối schema 96: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[practice_content_links]  WITH CHECK ADD  CONSTRAINT [FK_practice_content_link_version] FOREIGN KEY([version_id])
REFERENCES [dictation].[practice_content_versions] ([id])
GO
-- Khối schema 97: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[practice_content_links] CHECK CONSTRAINT [FK_practice_content_link_version]
GO
-- Khối schema 98: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[cefr_levels]  WITH CHECK ADD CHECK  (([code]='C2' OR [code]='C1' OR [code]='B2' OR [code]='B1' OR [code]='A2' OR [code]='A1'))
GO
-- Khối schema 99: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[content_classifications]  WITH CHECK ADD CHECK  (([classification_version]>=(0)))
GO
-- Khối schema 100: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[content_classifications]  WITH CHECK ADD CHECK  (([level_basis]='CONFLICT' OR [level_basis]='NOT_APPLICABLE' OR [level_basis]='UNSPECIFIED' OR [level_basis]='UNREVIEWED' OR [level_basis]='EDITORIAL' OR [level_basis]='SOURCE'))
GO
-- Khối schema 101: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[dictation_runtime_settings]  WITH CHECK ADD  CONSTRAINT [CK_dictation_runtime_settings_singleton] CHECK  (([id]=(1)))
GO
-- Khối schema 102: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[dictation_runtime_settings] CHECK CONSTRAINT [CK_dictation_runtime_settings_singleton]
GO
-- Khối schema 103: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[dictation_runtime_settings]  WITH CHECK ADD  CONSTRAINT [CK_dictation_runtime_settings_sleep] CHECK  (([ytdlp_sleep_requests] IS NULL OR [ytdlp_sleep_requests]>=(0) AND [ytdlp_sleep_requests]<=(10)))
GO
-- Khối schema 104: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[dictation_runtime_settings] CHECK CONSTRAINT [CK_dictation_runtime_settings_sleep]
GO
-- Khối schema 105: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[practice_content_links]  WITH CHECK ADD  CONSTRAINT [CK_practice_content_link_module] CHECK  (([module]='shadowing' OR [module]='dictation'))
GO
-- Khối schema 106: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[practice_content_links] CHECK CONSTRAINT [CK_practice_content_link_module]
GO
-- Khối schema 107: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[practice_content_mutex]  WITH CHECK ADD  CONSTRAINT [CK_practice_content_mutex] CHECK  (([id]=(1)))
GO
-- Khối schema 108: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[practice_content_mutex] CHECK CONSTRAINT [CK_practice_content_mutex]
GO
-- Khối schema 109: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[practice_content_versions]  WITH CHECK ADD  CONSTRAINT [CK_practice_content_json] CHECK  ((isjson([payload])=(1)))
GO
-- Khối schema 110: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[practice_content_versions] CHECK CONSTRAINT [CK_practice_content_json]
GO
-- Khối schema 111: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[practice_content_versions]  WITH CHECK ADD  CONSTRAINT [CK_practice_content_module] CHECK  (([origin_module]='shadowing' OR [origin_module]='dictation'))
GO
-- Khối schema 112: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dictation].[practice_content_versions] CHECK CONSTRAINT [CK_practice_content_module]
GO
-- Tạm tắt constraint của dictation.audio_quality_reviews trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dictation.[audio_quality_reviews] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dictation.cefr_levels trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dictation.[cefr_levels] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dictation.content_classification_audit trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dictation.[content_classification_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dictation.content_classifications trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dictation.[content_classifications] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dictation.content_learning_goals trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dictation.[content_learning_goals] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dictation.dictation_lesson_topics trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dictation.[dictation_lesson_topics] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dictation.dictation_lessons trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dictation.[dictation_lessons] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dictation.dictation_results trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dictation.[dictation_results] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dictation.dictation_runtime_settings trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dictation.[dictation_runtime_settings] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dictation.dictation_sentences trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dictation.[dictation_sentences] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dictation.dictation_settings_audit trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dictation.[dictation_settings_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dictation.learning_goals trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dictation.[learning_goals] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dictation.module_topic_audit trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dictation.[module_topic_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dictation.module_topics trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dictation.[module_topics] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dictation.practice_content_links trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dictation.[practice_content_links] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dictation.practice_content_mutex trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dictation.[practice_content_mutex] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dictation.practice_content_versions trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dictation.[practice_content_versions] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dictation.topic_sync_state trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dictation.[topic_sync_state] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dictation.topics trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dictation.[topics] NOCHECK CONSTRAINT ALL;
GO
-- Seed dictation.cefr_levels: 6 dòng CATALOG; giữ ID nội dung, không mang dữ liệu người học/provider.
INSERT dictation.[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES(N'A1',1,N'Sơ cấp',N'Beginner',N'Hiểu và dùng các cách diễn đạt rất cơ bản trong tình huống quen thuộc.',N'Understands and uses very basic expressions in familiar situations.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
INSERT dictation.[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES(N'A2',2,N'Cơ bản',N'Elementary',N'Giao tiếp đơn giản về nhu cầu trực tiếp và các hoạt động thường ngày.',N'Communicates simply about immediate needs and routine activities.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
INSERT dictation.[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES(N'B1',3,N'Trung cấp',N'Intermediate',N'Hiểu ý chính và xử lý nhiều tình huống quen thuộc trong học tập, công việc và đời sống.',N'Understands main points and handles many familiar study, work and everyday situations.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
INSERT dictation.[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES(N'B2',4,N'Trung cấp cao',N'Upper-intermediate',N'Hiểu nội dung phức tạp và tương tác tương đối tự nhiên, trình bày quan điểm rõ ràng.',N'Understands complex content, interacts with relative fluency and explains viewpoints clearly.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
INSERT dictation.[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES(N'C1',5,N'Nâng cao',N'Advanced',N'Sử dụng ngôn ngữ linh hoạt, hiệu quả với nội dung dài, phức tạp và hàm ý.',N'Uses language flexibly and effectively with extended, complex and implicit content.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
INSERT dictation.[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES(N'C2',6,N'Thành thạo',N'Proficient',N'Hiểu gần như mọi nội dung và diễn đạt chính xác các sắc thái tinh tế.',N'Understands virtually all content and expresses fine shades of meaning precisely.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
GO
-- Seed dictation.learning_goals: 5 dòng CATALOG; giữ ID nội dung, không mang dữ liệu người học/provider.
INSERT dictation.[learning_goals]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en]) VALUES(N'COMMUNICATION',2,N'Giao tiếp',N'Communication',N'Luyện giao tiếp trong các tình huống thực tế.',N'Practises communication in real-life situations.');
INSERT dictation.[learning_goals]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en]) VALUES(N'GENERAL',1,N'Tiếng Anh tổng quát',N'General English',N'Phát triển tiếng Anh nền tảng theo kỹ năng.',N'Develops general English across language skills.');
INSERT dictation.[learning_goals]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en]) VALUES(N'IELTS',5,N'IELTS',N'IELTS',N'Nội dung hướng tới IELTS; không tự gán band điểm hoặc mức CEFR.',N'IELTS-oriented content; no automatic band or CEFR assignment.');
INSERT dictation.[learning_goals]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en]) VALUES(N'TOEIC',4,N'TOEIC',N'TOEIC',N'Nội dung hướng tới TOEIC; không tự quy đổi sang CEFR hoặc điểm mục tiêu.',N'TOEIC-oriented content; no automatic CEFR or target-score conversion.');
INSERT dictation.[learning_goals]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en]) VALUES(N'WORKPLACE',3,N'Tiếng Anh công việc',N'Workplace English',N'Tiếng Anh phục vụ công việc và môi trường nghề nghiệp.',N'English for work and professional situations.');
GO
-- Seed dictation.module_topics: 3 dòng CATALOG; giữ ID nội dung, không mang dữ liệu người học/provider.
SET IDENTITY_INSERT dictation.[module_topics] ON;
INSERT dictation.[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES(1,N'Du lịch',N'Travel',N'du-lich-8eae3849c75540bcaa800e1fb5cd44a0',N'Sân bay, khách sạn và những chuyến đi.',1,0,N'2026-11-26T17:39:18.3898650+00:00');
INSERT dictation.[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES(3,N'Thiên nhiên và môi trường',N'Nature and environment',N'thien-nhien-moi-truong',N'Thiên nhiên, làm vườn, dã ngoại và bảo vệ môi trường.',1,0,N'2026-11-28T03:35:09.7959070+07:00');
INSERT dictation.[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES(4,N'Công việc',N'Work',N'cong-viec',N'Phỏng vấn, tuyển dụng và giao tiếp trong công việc.',1,0,N'2026-11-28T03:35:09.7959070+07:00');
SET IDENTITY_INSERT dictation.[module_topics] OFF;
GO
-- Seed dictation.practice_content_mutex: 1 dòng SANITIZED; giữ ID nội dung, không mang dữ liệu người học/provider.
INSERT dictation.[practice_content_mutex]([id]) VALUES(1);
GO
-- Seed dictation.topic_sync_state: 1 dòng CATALOG; giữ ID nội dung, không mang dữ liệu người học/provider.
INSERT dictation.[topic_sync_state]([id],[revision],[last_success]) VALUES(1,1,N'2026-11-19T00:24:41.4570640+00:00');
GO
-- Seed dictation.topics: 1 dòng CATALOG; giữ ID nội dung, không mang dữ liệu người học/provider.
INSERT dictation.[topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version]) VALUES(1,N'Du lịch',N'Travel',N'du-lich-8eae3849c75540bcaa800e1fb5cd44a0',N'Sân bay, khách sạn và những chuyến đi.',1,0);
GO
-- Xác minh FK/CHECK dictation.audio_quality_reviews trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dictation.[audio_quality_reviews] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dictation.cefr_levels trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dictation.[cefr_levels] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dictation.content_classification_audit trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dictation.[content_classification_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dictation.content_classifications trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dictation.[content_classifications] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dictation.content_learning_goals trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dictation.[content_learning_goals] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dictation.dictation_lesson_topics trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dictation.[dictation_lesson_topics] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dictation.dictation_lessons trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dictation.[dictation_lessons] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dictation.dictation_results trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dictation.[dictation_results] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dictation.dictation_runtime_settings trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dictation.[dictation_runtime_settings] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dictation.dictation_sentences trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dictation.[dictation_sentences] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dictation.dictation_settings_audit trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dictation.[dictation_settings_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dictation.learning_goals trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dictation.[learning_goals] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dictation.module_topic_audit trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dictation.[module_topic_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dictation.module_topics trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dictation.[module_topics] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dictation.practice_content_links trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dictation.[practice_content_links] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dictation.practice_content_mutex trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dictation.[practice_content_mutex] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dictation.practice_content_versions trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dictation.[practice_content_versions] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dictation.topic_sync_state trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dictation.[topic_sync_state] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dictation.topics trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dictation.[topics] WITH CHECK CHECK CONSTRAINT ALL;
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
CREATE TABLE [shadowing].[audio_quality_reviews](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[lesson_id] [bigint] NOT NULL,
	[report_token] [varchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[reviewer] [nvarchar](255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[note] [nvarchar](1000) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[reviewed_at] [datetime2](7) NOT NULL,
	[revoked_at] [datetime2](7) NULL,
	[report_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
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
CREATE TABLE [shadowing].[cefr_levels](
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
-- Khối schema 9: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 10: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 11: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [shadowing].[content_classification_audit](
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
-- Khối schema 12: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 13: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 14: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [shadowing].[content_classifications](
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
-- Khối schema 15: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 16: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 17: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [shadowing].[content_learning_goals](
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
-- Khối schema 18: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 19: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 20: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [shadowing].[learning_goals](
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
-- Khối schema 21: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 22: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 23: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [shadowing].[module_topic_audit](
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
-- Khối schema 24: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 25: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 26: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [shadowing].[module_topics](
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
-- Khối schema 27: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 28: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 29: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 30: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [shadowing].[personal_media](
	[id] [uniqueidentifier] NOT NULL,
	[user_id] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[title] [nvarchar](255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[source_kind] [varchar](12) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[youtube_id] [varchar](11) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[state] [varchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[source_name] [nvarchar](120) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[source_type] [varchar](80) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[source_bytes] [bigint] NOT NULL,
	[storage_bytes] [bigint] NOT NULL,
	[duration_seconds] [float] NOT NULL,
	[version] [int] NOT NULL,
	[revision] [bigint] NOT NULL,
	[error_code] [varchar](80) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[lease_token] [uniqueidentifier] NULL,
	[lease_until] [datetime2](7) NULL,
	[created_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NOT NULL,
	[cover_name] [varchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[cover_auto_attempted] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 31: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 32: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 33: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 34: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 35: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [shadowing].[personal_media_attempts](
	[id] [uniqueidentifier] NOT NULL,
	[media_id] [uniqueidentifier] NOT NULL,
	[user_id] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[version] [int] NOT NULL,
	[sentence_index] [int] NOT NULL,
	[mode] [varchar](12) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[state] [varchar](12) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[answer] [nvarchar](2000) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[scorer] [varchar](12) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[audio_name] [varchar](80) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[result_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 36: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 37: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 38: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 39: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 40: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [shadowing].[personal_media_operations](
	[user_id] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[operation_key] [varchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[action] [varchar](30) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[body_hash] [char](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[receipt_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[media_id] [uniqueidentifier] NULL,
 CONSTRAINT [PK_personal_media_operations] PRIMARY KEY CLUSTERED 
(
	[user_id] ASC,
	[operation_key] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 41: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 42: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 43: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 44: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 45: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [shadowing].[personal_media_progress](
	[media_id] [uniqueidentifier] NOT NULL,
	[version] [int] NOT NULL,
	[mode] [varchar](12) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[sentence_index] [int] NOT NULL,
	[completed_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[updated_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_personal_media_progress] PRIMARY KEY CLUSTERED 
(
	[media_id] ASC,
	[version] ASC,
	[mode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 46: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 47: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 48: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 49: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 50: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [shadowing].[personal_media_tickets](
	[token_hash] [char](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[media_id] [uniqueidentifier] NOT NULL,
	[user_id] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[asset] [varchar](12) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[expires_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[token_hash] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 51: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 52: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 53: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 54: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 55: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [shadowing].[personal_media_usage](
	[id] [uniqueidentifier] NOT NULL,
	[user_id] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[media_id] [uniqueidentifier] NOT NULL,
	[month_utc] [char](7) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[seconds] [int] NOT NULL,
	[state] [varchar](12) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 56: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 57: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 58: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 59: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 60: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [shadowing].[personal_media_versions](
	[media_id] [uniqueidentifier] NOT NULL,
	[version] [int] NOT NULL,
	[sentences_json] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[origin] [varchar](12) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_personal_media_versions] PRIMARY KEY CLUSTERED 
(
	[media_id] ASC,
	[version] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 61: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 62: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 63: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 64: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [shadowing].[shadowing_attempts](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[accuracy_score] [float] NULL,
	[audio_url] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[completeness_score] [float] NULL,
	[created_at] [datetimeoffset](6) NULL,
	[duration_ms] [int] NULL,
	[error_message] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[fluency_score] [float] NULL,
	[lesson_id] [bigint] NOT NULL,
	[mime_type] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[prosody_score] [float] NULL,
	[scored_at] [datetimeoffset](6) NULL,
	[scorer] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[sentence_id] [bigint] NOT NULL,
	[status] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[transcribed_text] [nvarchar](2000) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[updated_at] [datetimeoffset](6) NULL,
	[user_id] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[word_details] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
 CONSTRAINT [PK_shadowing_attempts] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 65: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 66: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 67: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [shadowing].[shadowing_catalog_audit](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[lesson_id] [bigint] NOT NULL,
	[actor] [nvarchar](200) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[action] [nvarchar](40) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[content_version] [bigint] NOT NULL,
	[created_at] [datetimeoffset](6) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 68: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 69: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 70: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [shadowing].[shadowing_lessons](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[title] [nvarchar](255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[description] [nvarchar](1000) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[youtube_url] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[audio_url] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[thumbnail_url] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[level] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[status] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[topic_id] [bigint] NULL,
	[content_version] [bigint] NOT NULL,
	[source_dictation_id] [bigint] NULL,
	[created_at] [datetimeoffset](6) NOT NULL,
	[updated_at] [datetimeoffset](6) NOT NULL,
	[error_message] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[audio_quality_report] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
 CONSTRAINT [PK_shadowing_lessons] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 71: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 72: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 73: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [shadowing].[shadowing_runtime_settings](
	[id] [int] NOT NULL,
	[azure_region] [nvarchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[azure_speech_key] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[stt_base_url] [nvarchar](300) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[stt_model] [nvarchar](120) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[stt_api_key] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[forced_alignment_enabled] [bit] NULL,
	[ytdlp_cookies_file] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[ytdlp_cookies_from_browser] [nvarchar](40) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[ytdlp_proxy] [nvarchar](300) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[ytdlp_pot_provider_url] [nvarchar](300) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[ytdlp_force_ipv4] [bit] NULL,
	[updated_by] [nvarchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[updated_at] [datetimeoffset](6) NOT NULL,
	[row_version] [int] NOT NULL,
 CONSTRAINT [PK_shadowing_runtime_settings] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 74: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 75: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 76: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [shadowing].[shadowing_sentences](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[lesson_id] [bigint] NOT NULL,
	[order_index] [int] NOT NULL,
	[start_time] [float] NOT NULL,
	[end_time] [float] NOT NULL,
	[audio_url] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[transcript] [nvarchar](2000) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[word_timings] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[archived] [bit] NOT NULL,
	[created_at] [datetimeoffset](6) NOT NULL,
 CONSTRAINT [PK_shadowing_sentences] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 77: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 78: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 79: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [shadowing].[shadowing_settings_audit](
	[id] [uniqueidentifier] NOT NULL,
	[actor_id] [nvarchar](64) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[action] [nvarchar](60) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[detail] [nvarchar](1000) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[created_at] [datetimeoffset](6) NOT NULL,
 CONSTRAINT [PK_shadowing_settings_audit] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khối schema 80: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE UNIQUE NONCLUSTERED INDEX [UX_audio_review_active] ON [shadowing].[audio_quality_reviews]
(
	[lesson_id] ASC
)
WHERE ([revoked_at] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 81: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 82: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_personal_media_jobs] ON [shadowing].[personal_media]
(
	[state] ASC,
	[created_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 83: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 84: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_personal_media_owner] ON [shadowing].[personal_media]
(
	[user_id] ASC,
	[state] ASC,
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 85: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 86: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_personal_attempt_owner] ON [shadowing].[personal_media_attempts]
(
	[user_id] ASC,
	[media_id] ASC,
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 87: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 88: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_personal_operations_media] ON [shadowing].[personal_media_operations]
(
	[user_id] ASC,
	[media_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 89: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 90: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_personal_usage_owner_month] ON [shadowing].[personal_media_usage]
(
	[user_id] ASC,
	[month_utc] ASC,
	[state] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 91: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 92: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_shadowing_attempts_status_created] ON [shadowing].[shadowing_attempts]
(
	[status] ASC,
	[created_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 93: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 94: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_shadowing_attempts_user_sentence] ON [shadowing].[shadowing_attempts]
(
	[user_id] ASC,
	[sentence_id] ASC
)
INCLUDE([created_at],[status],[accuracy_score]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 95: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 96: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_shadowing_lesson_catalog] ON [shadowing].[shadowing_lessons]
(
	[status] ASC,
	[topic_id] ASC,
	[updated_at] DESC,
	[id] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 97: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_shadowing_sentence_lesson] ON [shadowing].[shadowing_sentences]
(
	[lesson_id] ASC,
	[archived] ASC,
	[order_index] ASC,
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 98: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_shadowing_settings_audit_created_at] ON [shadowing].[shadowing_settings_audit]
(
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 99: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[content_classification_audit] ADD  DEFAULT (sysdatetimeoffset()) FOR [created_at]
GO
-- Khối schema 100: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[content_classifications] ADD  DEFAULT ((0)) FOR [classification_version]
GO
-- Khối schema 101: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[module_topics] ADD  CONSTRAINT [DF_module_topics_active]  DEFAULT ((1)) FOR [is_active]
GO
-- Khối schema 102: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[module_topics] ADD  CONSTRAINT [DF_module_topics_version]  DEFAULT ((0)) FOR [topic_version]
GO
-- Khối schema 103: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[module_topics] ADD  CONSTRAINT [DF_module_topics_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 104: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media] ADD  DEFAULT ((0)) FOR [source_bytes]
GO
-- Khối schema 105: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media] ADD  DEFAULT ((0)) FOR [storage_bytes]
GO
-- Khối schema 106: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media] ADD  DEFAULT ((0)) FOR [duration_seconds]
GO
-- Khối schema 107: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media] ADD  DEFAULT ((0)) FOR [version]
GO
-- Khối schema 108: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media] ADD  DEFAULT ((1)) FOR [revision]
GO
-- Khối schema 109: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 110: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khối schema 111: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media] ADD  CONSTRAINT [DF_personal_media_cover_auto_attempted]  DEFAULT ((0)) FOR [cover_auto_attempted]
GO
-- Khối schema 112: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media_attempts] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 113: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media_attempts] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khối schema 114: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media_operations] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 115: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media_progress] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khối schema 116: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media_usage] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 117: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media_versions] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 118: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[shadowing_lessons] ADD  CONSTRAINT [DF_shadowing_lesson_status]  DEFAULT (N'DRAFT') FOR [status]
GO
-- Khối schema 119: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[shadowing_lessons] ADD  CONSTRAINT [DF_shadowing_lesson_version]  DEFAULT ((0)) FOR [content_version]
GO
-- Khối schema 120: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[shadowing_runtime_settings] ADD  CONSTRAINT [DF_shadowing_runtime_settings_updated_at]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khối schema 121: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[shadowing_runtime_settings] ADD  CONSTRAINT [DF_shadowing_runtime_settings_row_version]  DEFAULT ((0)) FOR [row_version]
GO
-- Khối schema 122: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[shadowing_sentences] ADD  CONSTRAINT [DF_shadowing_sentence_archived]  DEFAULT ((0)) FOR [archived]
GO
-- Khối schema 123: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[shadowing_settings_audit] ADD  CONSTRAINT [DF_shadowing_settings_audit_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 124: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[content_learning_goals]  WITH CHECK ADD FOREIGN KEY([goal_code])
REFERENCES [shadowing].[learning_goals] ([code])
GO
-- Khối schema 125: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media_attempts]  WITH CHECK ADD  CONSTRAINT [FK_personal_attempt_version] FOREIGN KEY([media_id], [version])
REFERENCES [shadowing].[personal_media_versions] ([media_id], [version])
GO
-- Khối schema 126: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media_attempts] CHECK CONSTRAINT [FK_personal_attempt_version]
GO
-- Khối schema 127: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media_progress]  WITH CHECK ADD  CONSTRAINT [FK_personal_progress_version] FOREIGN KEY([media_id], [version])
REFERENCES [shadowing].[personal_media_versions] ([media_id], [version])
GO
-- Khối schema 128: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media_progress] CHECK CONSTRAINT [FK_personal_progress_version]
GO
-- Khối schema 129: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media_tickets]  WITH CHECK ADD  CONSTRAINT [FK_personal_ticket_media] FOREIGN KEY([media_id])
REFERENCES [shadowing].[personal_media] ([id])
GO
-- Khối schema 130: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media_tickets] CHECK CONSTRAINT [FK_personal_ticket_media]
GO
-- Khối schema 131: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media_versions]  WITH CHECK ADD  CONSTRAINT [FK_personal_media_versions_media] FOREIGN KEY([media_id])
REFERENCES [shadowing].[personal_media] ([id])
GO
-- Khối schema 132: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media_versions] CHECK CONSTRAINT [FK_personal_media_versions_media]
GO
-- Khối schema 133: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[shadowing_lessons]  WITH CHECK ADD  CONSTRAINT [FK_shadowing_lesson_topic] FOREIGN KEY([topic_id])
REFERENCES [shadowing].[module_topics] ([id])
GO
-- Khối schema 134: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[shadowing_lessons] CHECK CONSTRAINT [FK_shadowing_lesson_topic]
GO
-- Khối schema 135: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[shadowing_sentences]  WITH CHECK ADD  CONSTRAINT [FK_shadowing_sentence_lesson] FOREIGN KEY([lesson_id])
REFERENCES [shadowing].[shadowing_lessons] ([id])
GO
-- Khối schema 136: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[shadowing_sentences] CHECK CONSTRAINT [FK_shadowing_sentence_lesson]
GO
-- Khối schema 137: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[cefr_levels]  WITH CHECK ADD CHECK  (([code]='C2' OR [code]='C1' OR [code]='B2' OR [code]='B1' OR [code]='A2' OR [code]='A1'))
GO
-- Khối schema 138: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[content_classifications]  WITH CHECK ADD CHECK  (([classification_version]>=(0)))
GO
-- Khối schema 139: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[content_classifications]  WITH CHECK ADD CHECK  (([level_basis]='CONFLICT' OR [level_basis]='NOT_APPLICABLE' OR [level_basis]='UNSPECIFIED' OR [level_basis]='UNREVIEWED' OR [level_basis]='EDITORIAL' OR [level_basis]='SOURCE'))
GO
-- Khối schema 140: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media]  WITH CHECK ADD  CONSTRAINT [CK_personal_media_source] CHECK  (([source_kind]='YOUTUBE' OR [source_kind]='VIDEO' OR [source_kind]='AUDIO'))
GO
-- Khối schema 141: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media] CHECK CONSTRAINT [CK_personal_media_source]
GO
-- Khối schema 142: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media]  WITH CHECK ADD  CONSTRAINT [CK_personal_media_state] CHECK  (([state]='DELETED' OR [state]='FAILED' OR [state]='READY' OR [state]='REVIEW' OR [state]='TRANSCRIBING' OR [state]='PROCESSING' OR [state]='QUEUED'))
GO
-- Khối schema 143: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media] CHECK CONSTRAINT [CK_personal_media_state]
GO
-- Khối schema 144: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media_usage]  WITH CHECK ADD  CONSTRAINT [CK_personal_usage_seconds] CHECK  (([seconds]>(0)))
GO
-- Khối schema 145: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media_usage] CHECK CONSTRAINT [CK_personal_usage_seconds]
GO
-- Khối schema 146: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media_usage]  WITH CHECK ADD  CONSTRAINT [CK_personal_usage_state] CHECK  (([state]='RELEASED' OR [state]='CONSUMED' OR [state]='RESERVED'))
GO
-- Khối schema 147: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[personal_media_usage] CHECK CONSTRAINT [CK_personal_usage_state]
GO
-- Khối schema 148: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[shadowing_lessons]  WITH CHECK ADD  CONSTRAINT [CK_shadowing_lesson_status] CHECK  (([status]=N'FAILED' OR [status]=N'PROCESSING' OR [status]=N'ARCHIVED' OR [status]=N'PUBLISHED' OR [status]=N'DRAFT'))
GO
-- Khối schema 149: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[shadowing_lessons] CHECK CONSTRAINT [CK_shadowing_lesson_status]
GO
-- Khối schema 150: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[shadowing_runtime_settings]  WITH CHECK ADD  CONSTRAINT [CK_shadowing_runtime_settings_singleton] CHECK  (([id]=(1)))
GO
-- Khối schema 151: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[shadowing_runtime_settings] CHECK CONSTRAINT [CK_shadowing_runtime_settings_singleton]
GO
-- Khối schema 152: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[shadowing_sentences]  WITH CHECK ADD  CONSTRAINT [CK_shadowing_sentence_times] CHECK  (([start_time]>=(0) AND [end_time]>[start_time]))
GO
-- Khối schema 153: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [shadowing].[shadowing_sentences] CHECK CONSTRAINT [CK_shadowing_sentence_times]
GO
-- Tạm tắt constraint của shadowing.audio_quality_reviews trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE shadowing.[audio_quality_reviews] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của shadowing.cefr_levels trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE shadowing.[cefr_levels] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của shadowing.content_classification_audit trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE shadowing.[content_classification_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của shadowing.content_classifications trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE shadowing.[content_classifications] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của shadowing.content_learning_goals trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE shadowing.[content_learning_goals] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của shadowing.learning_goals trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE shadowing.[learning_goals] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của shadowing.module_topic_audit trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE shadowing.[module_topic_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của shadowing.module_topics trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE shadowing.[module_topics] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của shadowing.personal_media trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE shadowing.[personal_media] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của shadowing.personal_media_attempts trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE shadowing.[personal_media_attempts] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của shadowing.personal_media_operations trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE shadowing.[personal_media_operations] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của shadowing.personal_media_progress trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE shadowing.[personal_media_progress] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của shadowing.personal_media_tickets trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE shadowing.[personal_media_tickets] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của shadowing.personal_media_usage trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE shadowing.[personal_media_usage] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của shadowing.personal_media_versions trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE shadowing.[personal_media_versions] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của shadowing.shadowing_attempts trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE shadowing.[shadowing_attempts] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của shadowing.shadowing_catalog_audit trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE shadowing.[shadowing_catalog_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của shadowing.shadowing_lessons trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE shadowing.[shadowing_lessons] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của shadowing.shadowing_runtime_settings trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE shadowing.[shadowing_runtime_settings] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của shadowing.shadowing_sentences trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE shadowing.[shadowing_sentences] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của shadowing.shadowing_settings_audit trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE shadowing.[shadowing_settings_audit] NOCHECK CONSTRAINT ALL;
GO
-- Seed shadowing.cefr_levels: 6 dòng CATALOG; giữ ID nội dung, không mang dữ liệu người học/provider.
INSERT shadowing.[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES(N'A1',1,N'Sơ cấp',N'Beginner',N'Hiểu và dùng các cách diễn đạt rất cơ bản trong tình huống quen thuộc.',N'Understands and uses very basic expressions in familiar situations.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
INSERT shadowing.[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES(N'A2',2,N'Cơ bản',N'Elementary',N'Giao tiếp đơn giản về nhu cầu trực tiếp và các hoạt động thường ngày.',N'Communicates simply about immediate needs and routine activities.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
INSERT shadowing.[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES(N'B1',3,N'Trung cấp',N'Intermediate',N'Hiểu ý chính và xử lý nhiều tình huống quen thuộc trong học tập, công việc và đời sống.',N'Understands main points and handles many familiar study, work and everyday situations.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
INSERT shadowing.[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES(N'B2',4,N'Trung cấp cao',N'Upper-intermediate',N'Hiểu nội dung phức tạp và tương tác tương đối tự nhiên, trình bày quan điểm rõ ràng.',N'Understands complex content, interacts with relative fluency and explains viewpoints clearly.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
INSERT shadowing.[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES(N'C1',5,N'Nâng cao',N'Advanced',N'Sử dụng ngôn ngữ linh hoạt, hiệu quả với nội dung dài, phức tạp và hàm ý.',N'Uses language flexibly and effectively with extended, complex and implicit content.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
INSERT shadowing.[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES(N'C2',6,N'Thành thạo',N'Proficient',N'Hiểu gần như mọi nội dung và diễn đạt chính xác các sắc thái tinh tế.',N'Understands virtually all content and expresses fine shades of meaning precisely.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
GO
-- Seed shadowing.learning_goals: 5 dòng CATALOG; giữ ID nội dung, không mang dữ liệu người học/provider.
INSERT shadowing.[learning_goals]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en]) VALUES(N'COMMUNICATION',2,N'Giao tiếp',N'Communication',N'Luyện giao tiếp trong các tình huống thực tế.',N'Practises communication in real-life situations.');
INSERT shadowing.[learning_goals]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en]) VALUES(N'GENERAL',1,N'Tiếng Anh tổng quát',N'General English',N'Phát triển tiếng Anh nền tảng theo kỹ năng.',N'Develops general English across language skills.');
INSERT shadowing.[learning_goals]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en]) VALUES(N'IELTS',5,N'IELTS',N'IELTS',N'Nội dung hướng tới IELTS; không tự gán band điểm hoặc mức CEFR.',N'IELTS-oriented content; no automatic band or CEFR assignment.');
INSERT shadowing.[learning_goals]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en]) VALUES(N'TOEIC',4,N'TOEIC',N'TOEIC',N'Nội dung hướng tới TOEIC; không tự quy đổi sang CEFR hoặc điểm mục tiêu.',N'TOEIC-oriented content; no automatic CEFR or target-score conversion.');
INSERT shadowing.[learning_goals]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en]) VALUES(N'WORKPLACE',3,N'Tiếng Anh công việc',N'Workplace English',N'Tiếng Anh phục vụ công việc và môi trường nghề nghiệp.',N'English for work and professional situations.');
GO
-- Seed shadowing.module_topics: 2 dòng CATALOG; giữ ID nội dung, không mang dữ liệu người học/provider.
SET IDENTITY_INSERT shadowing.[module_topics] ON;
INSERT shadowing.[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES(1,N'Du lịch',N'Travel',N'du-lich-8eae3849c75540bcaa800e1fb5cd44a0',N'Sân bay, khách sạn và những chuyến đi.',1,4,N'2026-11-26T17:39:18.5415510+00:00');
INSERT shadowing.[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES(3,N'Thiên nhiên và môi trường',N'Nature and environment',N'thien-nhien-moi-truong',N'Thiên nhiên, làm vườn, dã ngoại và bảo vệ môi trường.',1,0,N'2026-11-28T03:35:09.7974100+07:00');
SET IDENTITY_INSERT shadowing.[module_topics] OFF;
GO
-- Xác minh FK/CHECK shadowing.audio_quality_reviews trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE shadowing.[audio_quality_reviews] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK shadowing.cefr_levels trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE shadowing.[cefr_levels] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK shadowing.content_classification_audit trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE shadowing.[content_classification_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK shadowing.content_classifications trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE shadowing.[content_classifications] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK shadowing.content_learning_goals trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE shadowing.[content_learning_goals] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK shadowing.learning_goals trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE shadowing.[learning_goals] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK shadowing.module_topic_audit trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE shadowing.[module_topic_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK shadowing.module_topics trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE shadowing.[module_topics] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK shadowing.personal_media trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE shadowing.[personal_media] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK shadowing.personal_media_attempts trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE shadowing.[personal_media_attempts] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK shadowing.personal_media_operations trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE shadowing.[personal_media_operations] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK shadowing.personal_media_progress trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE shadowing.[personal_media_progress] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK shadowing.personal_media_tickets trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE shadowing.[personal_media_tickets] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK shadowing.personal_media_usage trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE shadowing.[personal_media_usage] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK shadowing.personal_media_versions trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE shadowing.[personal_media_versions] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK shadowing.shadowing_attempts trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE shadowing.[shadowing_attempts] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK shadowing.shadowing_catalog_audit trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE shadowing.[shadowing_catalog_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK shadowing.shadowing_lessons trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE shadowing.[shadowing_lessons] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK shadowing.shadowing_runtime_settings trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE shadowing.[shadowing_runtime_settings] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK shadowing.shadowing_sentences trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE shadowing.[shadowing_sentences] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK shadowing.shadowing_settings_audit trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE shadowing.[shadowing_settings_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Schema v8 bổ sung; dữ liệu cá nhân/receipt/usage bắt đầu rỗng.
-- Ledger không FK tới lịch sử attempt: xóa bản ghi học/ghi âm không hoàn lại lượt đã nhận.
IF OBJECT_ID(N'shadowing.scoring_usage',N'U') IS NULL
BEGIN
 CREATE TABLE shadowing.scoring_usage(
  user_id nvarchar(36) NOT NULL,
  source varchar(10) NOT NULL,
  operation_id varchar(100) NOT NULL,
  created_at datetime2(7) NOT NULL CONSTRAINT DF_scoring_usage_created DEFAULT SYSUTCDATETIME(),
  CONSTRAINT PK_scoring_usage PRIMARY KEY(user_id,source,operation_id),
  CONSTRAINT CK_scoring_usage_source CHECK(source IN('CATALOG','PERSONAL'))
 );
 CREATE INDEX IX_scoring_usage_user_created ON shadowing.scoring_usage(user_id,created_at);
END;
GO
GO
-- Bổ sung catalog được owner cho phép; bài1 cũ không nằm trong gói này.
-- Catalog dictation.module_topics: 1 dòng mới có phạm vi; không tài khoản/lịch sử/provider.
SET IDENTITY_INSERT [dictation].[module_topics] ON;
INSERT dictation.[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES(5,N'Daily Dictation A1',N'Daily Dictation A1',N'daily-dictation-a1-easy-learning-english',N'Easy Learning English - Daily Dictation A1. Owner confirmed separate permission for TNEnglish use; authorization not independently verified.',1,1,N'2026-12-10T16:51:07.371666Z');
SET IDENTITY_INSERT [dictation].[module_topics] OFF;

-- Catalog shadowing.module_topics: 1 dòng mới có phạm vi; không tài khoản/lịch sử/provider.
SET IDENTITY_INSERT [shadowing].[module_topics] ON;
INSERT shadowing.[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES(4,N'Daily Dictation A1',N'Daily Dictation A1',N'daily-dictation-a1-easy-learning-english',N'Easy Learning English - Daily Dictation A1. Owner confirmed separate permission for TNEnglish use; authorization not independently verified.',1,1,N'2026-12-10T16:51:07.372665Z');
SET IDENTITY_INSERT [shadowing].[module_topics] OFF;

-- Catalog dictation.dictation_lessons: 9 dòng mới có phạm vi; không tài khoản/lịch sử/provider.
SET IDENTITY_INSERT [dictation].[dictation_lessons] ON;
INSERT dictation.[dictation_lessons]([id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[category_id],[created_by],[created_at],[updated_at],[audio_quality_report]) VALUES(53,N'Daily Dictation 2 - A1 - Easy Learning English',NULL,N'https://www.youtube.com/watch?v=63jF7oHSAhU',N'dictation/53/shared-30dabf92-1b8a-4f6f-86fe-eb0f16b44305.mp3',N'dictation/53/thumbnail-3c7f3538a024.jpg',N'A1',N'PUBLISHED',NULL,N'bootstrap',N'2026-12-10T23:56:21.177295+07:00',N'2026-12-10T17:30:03.485217Z',N'{"algorithm":"spoken-acoustic-v1","contentHash":"1cd6b772cf7ccdb89f14e15860be5751884805153f8036f60478c69d17311331","mediaSha256":"e32f123738e96088761dd638610fefa09f5856a161894bbcfbd93d0ad36f8351","checkedAt":"2026-12-10T16:59:02.684460100Z","status":"NEEDS_REVIEW","issues":[{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 1 Hi,"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"JOINT_READING_SEARCH_REQUIRES_REVIEW"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 5 cents"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 8 cents."},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"DISCONTINUOUS_EXPRESSION_ALIGNMENT: sentence 9 No,"},{"sentence":9,"code":"ACTIVE_AUDIO_AT_START","detail":"Điểm bắt đầu chưa nằm trong vùng nhỏ tiếng liên tục"}]}');
INSERT dictation.[dictation_lessons]([id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[category_id],[created_by],[created_at],[updated_at],[audio_quality_report]) VALUES(54,N'Daily Dictation 3 - A1 - Easy Learning English',NULL,N'https://www.youtube.com/watch?v=pae_jccWYnA',N'dictation/54/shared-7e8b3efc-8f6e-4bab-bf91-038a4788d569.mp3',N'dictation/54/thumbnail-b8fb259e35d6.jpg',N'A1',N'PUBLISHED',NULL,N'bootstrap',N'2026-12-10T23:56:27.409651+07:00',N'2026-12-10T17:30:07.541881Z',N'{"algorithm":"spoken-acoustic-v1","contentHash":"00d2f95117999074b3f9522a1ff6dac534849e311aa2604d61bbd6dd2ebad4b3","mediaSha256":"3164a5c8ccc77b36c1df790e67f2b59741cefaba2c1f22cf273342b6d701e542","checkedAt":"2026-12-10T16:59:25.089152700Z","status":"NEEDS_REVIEW","issues":[{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 5 see."},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 5 healthy?"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 6 have"}]}');
INSERT dictation.[dictation_lessons]([id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[category_id],[created_by],[created_at],[updated_at],[audio_quality_report]) VALUES(55,N'Daily Dictation 4 - A1 - Easy Learning English',NULL,N'https://www.youtube.com/watch?v=FJEMYPdPXKM',N'dictation/55/shared-11f92d5c-9c0f-4db1-9cca-9d8e2b75921e.mp3',N'dictation/55/thumbnail-feeac40ec1a2.jpg',N'A1',N'PUBLISHED',NULL,N'bootstrap',N'2026-12-10T23:56:34.293699+07:00',N'2026-12-10T17:30:11.807133Z',N'{"algorithm":"spoken-acoustic-v1","contentHash":"44f5a9a5529307338282c44a9825dc9ffc71de1c04042f3450c6b6e13ffa6fd9","mediaSha256":"1e2e2d2bf5b19faecdb650a49b66f8c07f434834b94b290205d0acb35f5b0c77","checkedAt":"2026-12-10T16:59:50.162735300Z","status":"NEEDS_REVIEW","issues":[{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 10 if"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"DISCONTINUOUS_EXPRESSION_ALIGNMENT: sentence 18 songs."}]}');
INSERT dictation.[dictation_lessons]([id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[category_id],[created_by],[created_at],[updated_at],[audio_quality_report]) VALUES(56,N'Daily Dictation 5 - A1 - Easy Learning English',NULL,N'https://www.youtube.com/watch?v=JK-3QW9NJfc',N'dictation/56/shared-96d5cda4-d190-468b-9a2c-060fe1c21ef6.mp3',N'dictation/56/thumbnail-eaf7c029af82.jpg',N'A1',N'PUBLISHED',NULL,N'bootstrap',N'2026-12-10T23:56:40.560565+07:00',N'2026-12-10T17:30:16.057241Z',N'{"algorithm":"spoken-acoustic-v1","contentHash":"9317d7fd48a56e7fe56e3dbcd1d64e6a86353692598302724edd13c08ef19164","mediaSha256":"df6fc5b75ced88c68b3ff35bdfd9cc6a273234d271e56a47bdc2600b3764dc36","checkedAt":"2026-12-10T17:27:18.825086700Z","status":"NEEDS_REVIEW","issues":[{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"JOINT_READING_SEARCH_REQUIRES_REVIEW"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 We"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 should"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 all"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 take"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 care"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 of"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WINDOW_CUTS_ALIGNED_CONTENT: sentence 18 forests."},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 forests."},{"sentence":18,"code":"WORD_TIMING_MISSING","detail":"Không có mốc từ"}]}');
INSERT dictation.[dictation_lessons]([id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[category_id],[created_by],[created_at],[updated_at],[audio_quality_report]) VALUES(57,N'Daily Dictation 6 - A1 - Easy Learning English',NULL,N'https://www.youtube.com/watch?v=kmLcLxJ6SNE',N'dictation/57/shared-54e4c79f-e04c-41ba-86c7-822c8eef4225.mp3',N'dictation/57/thumbnail-f68a701f21eb.jpg',N'A1',N'PUBLISHED',NULL,N'bootstrap',N'2026-12-10T23:56:47.757452+07:00',N'2026-12-10T17:30:20.123343Z',N'{"algorithm":"spoken-acoustic-v1","contentHash":"ea136ef4d72c2e94b48ae06330a86a8bd28218f33ab675886da736a73d410013","mediaSha256":"18d485a97ae01b758fa4d4536ea414864a18861e360e0d6d9f8ba11f0b143356","checkedAt":"2026-12-10T17:00:30.121688500Z","status":"NEEDS_REVIEW","issues":[{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"UNSUPPORTED_EXPRESSION: sentence 2 MP3"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 1 Steve!"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"DISCONTINUOUS_EXPRESSION_ALIGNMENT: sentence 1 Steve!"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 2 player!"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"DISCONTINUOUS_EXPRESSION_ALIGNMENT: sentence 2 player!"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"DISCONTINUOUS_EXPRESSION_ALIGNMENT: sentence 3 Wow!"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 4 website."},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"UNALIGNED_EXPRESSION: sentence 2 MP3"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 11 course,"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 11 hurry,"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 11 faster."},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 2 player!"},{"sentence":2,"code":"INCOMPLETE_TEXT_COVERAGE","detail":"Mốc từ không phủ đầy đủ transcript đang hiển thị"},{"sentence":2,"code":"UNSUPPORTED_EXPRESSION","detail":"MP3"}]}');
INSERT dictation.[dictation_lessons]([id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[category_id],[created_by],[created_at],[updated_at],[audio_quality_report]) VALUES(58,N'Daily Dictation 7 - A1 - Easy Learning English',NULL,N'https://www.youtube.com/watch?v=o144w5b11nA',N'dictation/58/shared-2bd8ff45-c8bf-4849-bff2-3d718ae4c771.mp3',N'dictation/58/thumbnail-2c7d371b0c9a.jpg',N'A1',N'PUBLISHED',NULL,N'bootstrap',N'2026-12-10T23:56:55.516517+07:00',N'2026-12-10T17:30:24.232463Z',N'{"algorithm":"spoken-acoustic-v1","contentHash":"f1620a2e3629f3ebaebe92fb3455e73404c688ce3526bf0909500c93ca5b224c","mediaSha256":"1a7ff288f68342a83a21f0414012e1008a4728321f3291736ee48eff68b2efd3","checkedAt":"2026-12-10T17:00:48.603561700Z","status":"NEEDS_REVIEW","issues":[{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 2 freeway."},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 4 cell"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 4 phone"}]}');
INSERT dictation.[dictation_lessons]([id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[category_id],[created_by],[created_at],[updated_at],[audio_quality_report]) VALUES(59,N'Daily Dictation 8 - A1 - Easy Learning English',NULL,N'https://www.youtube.com/watch?v=rQClkcugl9M',N'dictation/59/shared-8b6d5b7d-eb52-4466-b6d5-adc7a58715cd.mp3',N'dictation/59/thumbnail-3a1490309ba4.jpg',N'A1',N'PUBLISHED',NULL,N'bootstrap',N'2026-12-10T23:57:02.324548+07:00',N'2026-12-10T17:30:28.565422Z',N'{"algorithm":"spoken-acoustic-v1","contentHash":"22fd397cdef6b2bae82e81ef851f8036445f73b0582af499e647ea257cc3cfa9","mediaSha256":"e3a116323c1355db88efa4a7cfb5b02c50696a2409d9c49d4fec0562b8c21fef","checkedAt":"2026-12-10T17:01:06.838869200Z","status":"NEEDS_REVIEW","issues":[{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 7 lighter"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 11 same"}]}');
INSERT dictation.[dictation_lessons]([id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[category_id],[created_by],[created_at],[updated_at],[audio_quality_report]) VALUES(60,N'Daily Dictation 9 - A1 - Easy Learning English',NULL,N'https://www.youtube.com/watch?v=Q-fOAxUPZ1k',N'dictation/60/shared-f9907e4a-6fbe-4d7b-ab0b-e242a97037dc.mp3',N'dictation/60/thumbnail-64ca9be8ae6b.jpg',N'A1',N'PUBLISHED',NULL,N'bootstrap',N'2026-12-10T23:57:09.874892+07:00',N'2026-12-10T17:30:33.436885Z',N'{"algorithm":"spoken-acoustic-v1","contentHash":"0146ece71d59274ed724d6695b57a5f79e5543519c312430e77f3388c7aaa19a","mediaSha256":"996ff5794117f642e1c4721927ce9cb2e9f528664f34ab1bbb90ea1cb1072d8d","checkedAt":"2026-12-10T17:26:41.864440500Z","status":"NEEDS_REVIEW","issues":[{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 2 good"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 2 science."},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 4 explain"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 5 through"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 5 waves."},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 8 molecules."},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 9 molecules."},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 12 scatter"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 13 this"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 13 leaves"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 17 shirt"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 12 waves"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 Now"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 I"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 understand"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 why"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 the"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 sky"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 is"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 blue."},{"sentence":18,"code":"WORD_TIMING_MISSING","detail":"Không có mốc từ"}]}');
INSERT dictation.[dictation_lessons]([id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[category_id],[created_by],[created_at],[updated_at],[audio_quality_report]) VALUES(61,N'Daily Dictation 10 - A1 - Easy Learning English',NULL,N'https://www.youtube.com/watch?v=EuiOS_NvFwE',N'dictation/61/shared-c977f614-e08f-4435-bc37-65aa26500892.mp3',N'dictation/61/thumbnail-8bcacd781826.jpg',N'A1',N'PUBLISHED',NULL,N'bootstrap',N'2026-12-10T23:57:15.872130+07:00',N'2026-12-10T17:30:37.986824Z',N'{"algorithm":"spoken-acoustic-v1","contentHash":"0efe5cc93d07e67fc2d413c2ef8869161054891036940f64bc325190f84f7456","mediaSha256":"e11ecb02ac5aa2e203a6839123500ea137f69ae86611352a5769330e65a110e8","checkedAt":"2026-12-10T17:01:42.393640400Z","status":"PASS","issues":[]}');
SET IDENTITY_INSERT [dictation].[dictation_lessons] OFF;

-- Catalog shadowing.shadowing_lessons: 9 dòng mới có phạm vi; không tài khoản/lịch sử/provider.
SET IDENTITY_INSERT [shadowing].[shadowing_lessons] ON;
INSERT shadowing.[shadowing_lessons]([id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[topic_id],[content_version],[source_dictation_id],[created_at],[updated_at],[error_message],[audio_quality_report]) VALUES(52,N'Daily Dictation 2 - A1 - Easy Learning English',NULL,N'https://www.youtube.com/watch?v=63jF7oHSAhU',N'/shadowing/catalog-media/lesson-52/full.mp3',N'/shadowing/catalog-media/lesson-52/thumbnail.jpg',N'A1',N'PUBLISHED',4,2,NULL,N'2026-12-10T16:51:18.164340Z',N'2026-12-10T17:30:01.181448Z',NULL,N'{"algorithm":"spoken-acoustic-v1","contentHash":"1cd6b772cf7ccdb89f14e15860be5751884805153f8036f60478c69d17311331","mediaSha256":"e32f123738e96088761dd638610fefa09f5856a161894bbcfbd93d0ad36f8351","checkedAt":"2026-12-10T16:51:44.613878800Z","status":"NEEDS_REVIEW","issues":[{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 1 Hi,"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"JOINT_READING_SEARCH_REQUIRES_REVIEW"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 7 cup."},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"DISCONTINUOUS_EXPRESSION_ALIGNMENT: sentence 9 No,"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 13 recycle."},{"sentence":9,"code":"ACTIVE_AUDIO_AT_START","detail":"Điểm bắt đầu chưa nằm trong vùng nhỏ tiếng liên tục"}]}');
INSERT shadowing.[shadowing_lessons]([id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[topic_id],[content_version],[source_dictation_id],[created_at],[updated_at],[error_message],[audio_quality_report]) VALUES(53,N'Daily Dictation 3 - A1 - Easy Learning English',NULL,N'https://www.youtube.com/watch?v=pae_jccWYnA',N'/shadowing/catalog-media/lesson-53/full.mp3',N'/shadowing/catalog-media/lesson-53/thumbnail.jpg',N'A1',N'PUBLISHED',4,2,NULL,N'2026-12-10T16:51:20.159371Z',N'2026-12-10T17:30:05.464257Z',NULL,N'{"algorithm":"spoken-acoustic-v1","contentHash":"00d2f95117999074b3f9522a1ff6dac534849e311aa2604d61bbd6dd2ebad4b3","mediaSha256":"3164a5c8ccc77b36c1df790e67f2b59741cefaba2c1f22cf273342b6d701e542","checkedAt":"2026-12-10T16:52:15.882990700Z","status":"NEEDS_REVIEW","issues":[{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 5 see."},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 6 have"}]}');
INSERT shadowing.[shadowing_lessons]([id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[topic_id],[content_version],[source_dictation_id],[created_at],[updated_at],[error_message],[audio_quality_report]) VALUES(54,N'Daily Dictation 4 - A1 - Easy Learning English',NULL,N'https://www.youtube.com/watch?v=FJEMYPdPXKM',N'/shadowing/catalog-media/lesson-54/full.mp3',N'/shadowing/catalog-media/lesson-54/thumbnail.jpg',N'A1',N'PUBLISHED',4,2,NULL,N'2026-12-10T16:51:21.874079Z',N'2026-12-10T17:30:09.458019Z',NULL,N'{"algorithm":"spoken-acoustic-v1","contentHash":"44f5a9a5529307338282c44a9825dc9ffc71de1c04042f3450c6b6e13ffa6fd9","mediaSha256":"1e2e2d2bf5b19faecdb650a49b66f8c07f434834b94b290205d0acb35f5b0c77","checkedAt":"2026-12-10T16:52:43.533262200Z","status":"NEEDS_REVIEW","issues":[{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 10 if"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"DISCONTINUOUS_EXPRESSION_ALIGNMENT: sentence 18 songs."}]}');
INSERT shadowing.[shadowing_lessons]([id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[topic_id],[content_version],[source_dictation_id],[created_at],[updated_at],[error_message],[audio_quality_report]) VALUES(55,N'Daily Dictation 5 - A1 - Easy Learning English',NULL,N'https://www.youtube.com/watch?v=JK-3QW9NJfc',N'/shadowing/catalog-media/lesson-55/full.mp3',N'/shadowing/catalog-media/lesson-55/thumbnail.jpg',N'A1',N'PUBLISHED',4,3,NULL,N'2026-12-10T16:51:23.556676Z',N'2026-12-10T17:30:13.849578Z',NULL,N'{"algorithm":"spoken-acoustic-v1","contentHash":"9317d7fd48a56e7fe56e3dbcd1d64e6a86353692598302724edd13c08ef19164","mediaSha256":"df6fc5b75ced88c68b3ff35bdfd9cc6a273234d271e56a47bdc2600b3764dc36","checkedAt":"2026-12-10T17:27:00.437916800Z","status":"NEEDS_REVIEW","issues":[{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"JOINT_READING_SEARCH_REQUIRES_REVIEW"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 We"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 should"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 all"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 take"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 care"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 of"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WINDOW_CUTS_ALIGNED_CONTENT: sentence 18 forests."},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 forests."},{"sentence":18,"code":"WORD_TIMING_MISSING","detail":"Không có mốc từ"}]}');
INSERT shadowing.[shadowing_lessons]([id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[topic_id],[content_version],[source_dictation_id],[created_at],[updated_at],[error_message],[audio_quality_report]) VALUES(56,N'Daily Dictation 6 - A1 - Easy Learning English',NULL,N'https://www.youtube.com/watch?v=kmLcLxJ6SNE',N'/shadowing/catalog-media/lesson-56/full.mp3',N'/shadowing/catalog-media/lesson-56/thumbnail.jpg',N'A1',N'PUBLISHED',4,2,NULL,N'2026-12-10T16:51:25.299753Z',N'2026-12-10T17:30:17.999923Z',NULL,N'{"algorithm":"spoken-acoustic-v1","contentHash":"ea136ef4d72c2e94b48ae06330a86a8bd28218f33ab675886da736a73d410013","mediaSha256":"18d485a97ae01b758fa4d4536ea414864a18861e360e0d6d9f8ba11f0b143356","checkedAt":"2026-12-10T16:53:38.611725900Z","status":"NEEDS_REVIEW","issues":[{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"UNSUPPORTED_EXPRESSION: sentence 2 MP3"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 1 Steve!"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"DISCONTINUOUS_EXPRESSION_ALIGNMENT: sentence 1 Steve!"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 2 player!"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"DISCONTINUOUS_EXPRESSION_ALIGNMENT: sentence 2 player!"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"DISCONTINUOUS_EXPRESSION_ALIGNMENT: sentence 3 Wow!"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"UNALIGNED_EXPRESSION: sentence 2 MP3"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 10 week"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 11 hurry,"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 11 sent"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 11 faster."},{"sentence":2,"code":"INCOMPLETE_TEXT_COVERAGE","detail":"Mốc từ không phủ đầy đủ transcript đang hiển thị"},{"sentence":2,"code":"UNSUPPORTED_EXPRESSION","detail":"MP3"}]}');
INSERT shadowing.[shadowing_lessons]([id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[topic_id],[content_version],[source_dictation_id],[created_at],[updated_at],[error_message],[audio_quality_report]) VALUES(57,N'Daily Dictation 7 - A1 - Easy Learning English',NULL,N'https://www.youtube.com/watch?v=o144w5b11nA',N'/shadowing/catalog-media/lesson-57/full.mp3',N'/shadowing/catalog-media/lesson-57/thumbnail.jpg',N'A1',N'PUBLISHED',4,2,NULL,N'2026-12-10T16:51:27.107510Z',N'2026-12-10T17:30:22.096008Z',NULL,N'{"algorithm":"spoken-acoustic-v1","contentHash":"f1620a2e3629f3ebaebe92fb3455e73404c688ce3526bf0909500c93ca5b224c","mediaSha256":"1a7ff288f68342a83a21f0414012e1008a4728321f3291736ee48eff68b2efd3","checkedAt":"2026-12-10T16:54:04.044756600Z","status":"NEEDS_REVIEW","issues":[{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 2 freeway."},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 4 cell"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 4 phone"}]}');
INSERT shadowing.[shadowing_lessons]([id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[topic_id],[content_version],[source_dictation_id],[created_at],[updated_at],[error_message],[audio_quality_report]) VALUES(58,N'Daily Dictation 8 - A1 - Easy Learning English',NULL,N'https://www.youtube.com/watch?v=rQClkcugl9M',N'/shadowing/catalog-media/lesson-58/full.mp3',N'/shadowing/catalog-media/lesson-58/thumbnail.jpg',N'A1',N'PUBLISHED',4,2,NULL,N'2026-12-10T16:51:28.919318Z',N'2026-12-10T17:30:26.237209Z',NULL,N'{"algorithm":"spoken-acoustic-v1","contentHash":"22fd397cdef6b2bae82e81ef851f8036445f73b0582af499e647ea257cc3cfa9","mediaSha256":"e3a116323c1355db88efa4a7cfb5b02c50696a2409d9c49d4fec0562b8c21fef","checkedAt":"2026-12-10T16:54:31.972114100Z","status":"NEEDS_REVIEW","issues":[{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 3 liquid."},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 7 lighter"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 11 same"}]}');
INSERT shadowing.[shadowing_lessons]([id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[topic_id],[content_version],[source_dictation_id],[created_at],[updated_at],[error_message],[audio_quality_report]) VALUES(59,N'Daily Dictation 9 - A1 - Easy Learning English',NULL,N'https://www.youtube.com/watch?v=Q-fOAxUPZ1k',N'/shadowing/catalog-media/lesson-59/full.mp3',N'/shadowing/catalog-media/lesson-59/thumbnail.jpg',N'A1',N'PUBLISHED',4,3,NULL,N'2026-12-10T16:51:30.654903Z',N'2026-12-10T17:30:31.203627Z',NULL,N'{"algorithm":"spoken-acoustic-v1","contentHash":"0146ece71d59274ed724d6695b57a5f79e5543519c312430e77f3388c7aaa19a","mediaSha256":"996ff5794117f642e1c4721927ce9cb2e9f528664f34ab1bbb90ea1cb1072d8d","checkedAt":"2026-12-10T17:26:22.930775300Z","status":"NEEDS_REVIEW","issues":[{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 2 good"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 2 science."},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 4 explain"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 5 through"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 5 waves."},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 8 molecules."},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 9 molecules."},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 12 scatter"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 13 this"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 13 leaves"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"WEAK_EXPRESSION_ALIGNMENT: sentence 17 shirt"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 12 waves"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 Now"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 I"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 understand"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 why"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 the"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 sky"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 is"},{"sentence":0,"code":"ALIGNMENT_REVIEW","detail":"STORED_WORD_TIMING_INCOMPLETE: sentence 18 blue."},{"sentence":18,"code":"WORD_TIMING_MISSING","detail":"Không có mốc từ"}]}');
INSERT shadowing.[shadowing_lessons]([id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[topic_id],[content_version],[source_dictation_id],[created_at],[updated_at],[error_message],[audio_quality_report]) VALUES(60,N'Daily Dictation 10 - A1 - Easy Learning English',NULL,N'https://www.youtube.com/watch?v=EuiOS_NvFwE',N'/shadowing/catalog-media/lesson-60/full.mp3',N'/shadowing/catalog-media/lesson-60/thumbnail.jpg',N'A1',N'PUBLISHED',4,2,NULL,N'2026-12-10T16:51:32.393743Z',N'2026-12-10T17:30:35.389310Z',NULL,N'{"algorithm":"spoken-acoustic-v1","contentHash":"0efe5cc93d07e67fc2d413c2ef8869161054891036940f64bc325190f84f7456","mediaSha256":"e11ecb02ac5aa2e203a6839123500ea137f69ae86611352a5769330e65a110e8","checkedAt":"2026-12-10T16:55:36.671939400Z","status":"PASS","issues":[]}');
SET IDENTITY_INSERT [shadowing].[shadowing_lessons] OFF;

-- Catalog dictation.dictation_sentences: 144 dòng mới có phạm vi; không tài khoản/lịch sử/provider.
SET IDENTITY_INSERT [dictation].[dictation_sentences] ON;
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(761,53,0,0,10.6,N'dictation/53/shared-30dabf92-1b8a-4f6f-86fe-eb0f16b44305.mp3',N'Unit 2. Let''s Recycle Hi, Jane.',N'[{"text":"Unit","start":6.36,"end":6.58},{"text":"2.","start":6.66,"end":6.821},{"text":"Let''s","start":7.501,"end":7.721},{"text":"Recycle","start":7.801,"end":8.281},{"text":"Hi,","start":9.922,"end":10.042},{"text":"Jane.","start":10.162,"end":10.422}]',N'2026-12-10T23:56:21.190795+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(762,53,1,10.78,14.17,N'dictation/53/shared-30dabf92-1b8a-4f6f-86fe-eb0f16b44305.mp3',N'Have you heard about the new laws to help people recycle?',N'[{"text":"Have","start":10.862,"end":11.002},{"text":"you","start":11.042,"end":11.162},{"text":"heard","start":11.342,"end":11.523},{"text":"about","start":11.583,"end":11.783},{"text":"the","start":11.883,"end":11.983},{"text":"new","start":12.063,"end":12.183},{"text":"laws","start":12.283,"end":12.623},{"text":"to","start":12.723,"end":12.843},{"text":"help","start":12.943,"end":13.083},{"text":"people","start":13.163,"end":13.443},{"text":"recycle?","start":13.523,"end":14.024}]',N'2026-12-10T23:56:21.191795+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(763,53,2,14.35,19.37,N'dictation/53/shared-30dabf92-1b8a-4f6f-86fe-eb0f16b44305.mp3',N'I heard about them on the news last night. I don''t think I like them.',N'[{"text":"I","start":14.544,"end":14.564},{"text":"heard","start":14.704,"end":14.904},{"text":"about","start":14.984,"end":15.264},{"text":"them","start":15.324,"end":15.504},{"text":"on","start":15.664,"end":15.744},{"text":"the","start":15.824,"end":15.924},{"text":"news","start":16.004,"end":16.245},{"text":"last","start":16.365,"end":16.605},{"text":"night.","start":16.705,"end":16.965},{"text":"I","start":17.605,"end":17.625},{"text":"don''t","start":17.725,"end":17.945},{"text":"think","start":18.045,"end":18.225},{"text":"I","start":18.425,"end":18.445},{"text":"like","start":18.626,"end":18.826},{"text":"them.","start":18.926,"end":19.126}]',N'2026-12-10T23:56:21.191795+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(764,53,3,19.59,27.65,N'dictation/53/shared-30dabf92-1b8a-4f6f-86fe-eb0f16b44305.mp3',N'The government wants to keep the environment clean by recycling paper, metal, and glass instead of throwing these things away.',N'[{"text":"The","start":19.766,"end":19.846},{"text":"government","start":19.966,"end":20.426},{"text":"wants","start":20.526,"end":20.746},{"text":"to","start":20.826,"end":20.927},{"text":"keep","start":21.007,"end":21.167},{"text":"the","start":21.307,"end":21.387},{"text":"environment","start":21.447,"end":22.007},{"text":"clean","start":22.167,"end":22.447},{"text":"by","start":22.907,"end":23.027},{"text":"recycling","start":23.107,"end":23.648},{"text":"paper,","start":23.788,"end":24.188},{"text":"metal,","start":24.448,"end":24.708},{"text":"and","start":24.908,"end":24.988},{"text":"glass","start":25.048,"end":25.428},{"text":"instead","start":25.689,"end":26.009},{"text":"of","start":26.049,"end":26.089},{"text":"throwing","start":26.229,"end":26.569},{"text":"these","start":26.629,"end":26.809},{"text":"things","start":26.889,"end":27.129},{"text":"away.","start":27.229,"end":27.489}]',N'2026-12-10T23:56:21.191795+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(765,53,4,27.82,33.36,N'dictation/53/shared-30dabf92-1b8a-4f6f-86fe-eb0f16b44305.mp3',N'But who wants to pay an extra 50 cents each time you buy a cup of coffee?',N'[{"text":"But","start":27.96,"end":28.12},{"text":"who","start":28.2,"end":28.32},{"text":"wants","start":28.46,"end":28.72},{"text":"to","start":28.8,"end":28.88},{"text":"pay","start":28.96,"end":29.16},{"text":"an","start":29.24,"end":29.3},{"text":"extra","start":29.42,"end":29.741},{"text":"50","start":29.901,"end":30.261},{"text":"cents","start":30.481,"end":30.801},{"text":"each","start":31.121,"end":31.281},{"text":"time","start":31.381,"end":31.601},{"text":"you","start":31.681,"end":31.802},{"text":"buy","start":31.902,"end":32.062},{"text":"a","start":32.202,"end":32.222},{"text":"cup","start":32.322,"end":32.482},{"text":"of","start":32.602,"end":32.642},{"text":"coffee?","start":32.742,"end":33.162}]',N'2026-12-10T23:56:21.191795+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(766,53,5,33.66,35.23,N'dictation/53/shared-30dabf92-1b8a-4f6f-86fe-eb0f16b44305.mp3',N'That''s a lot of money.',N'[{"text":"That''s","start":33.762,"end":33.982},{"text":"a","start":34.083,"end":34.103},{"text":"lot","start":34.223,"end":34.463},{"text":"of","start":34.523,"end":34.563},{"text":"money.","start":34.683,"end":34.983}]',N'2026-12-10T23:56:21.191795+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(767,53,6,35.46,39.92,N'dictation/53/shared-30dabf92-1b8a-4f6f-86fe-eb0f16b44305.mp3',N'50 cents? It''s only 5 cents extra for a paper cup.',N'[{"text":"50","start":35.643,"end":35.983},{"text":"cents?","start":36.123,"end":36.484},{"text":"It''s","start":36.924,"end":37.064},{"text":"only","start":37.224,"end":37.424},{"text":"5","start":37.564,"end":37.864},{"text":"cents","start":37.944,"end":38.204},{"text":"extra","start":38.364,"end":38.745},{"text":"for","start":38.845,"end":38.965},{"text":"a","start":39.025,"end":39.045},{"text":"paper","start":39.125,"end":39.405},{"text":"cup.","start":39.485,"end":39.625}]',N'2026-12-10T23:56:21.192797+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(768,53,7,39.977,42.224,N'dictation/53/shared-30dabf92-1b8a-4f6f-86fe-eb0f16b44305.mp3',N'I thought it was 50 cents.',N'[{"text":"I","start":40.205,"end":40.225},{"text":"thought","start":40.365,"end":40.625},{"text":"it","start":40.705,"end":40.745},{"text":"was","start":40.846,"end":40.986},{"text":"50","start":41.146,"end":41.546},{"text":"cents.","start":41.666,"end":41.946}]',N'2026-12-10T23:56:21.192797+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(769,53,8,42.236,45.65,N'dictation/53/shared-30dabf92-1b8a-4f6f-86fe-eb0f16b44305.mp3',N'No, it''s only 5 cents. Don''t worry.',N'[{"text":"No,","start":42.446,"end":42.726},{"text":"it''s","start":42.946,"end":43.067},{"text":"only","start":43.227,"end":43.427},{"text":"5","start":43.587,"end":43.887},{"text":"cents.","start":43.987,"end":44.327},{"text":"Don''t","start":44.907,"end":45.087},{"text":"worry.","start":45.147,"end":45.428}]',N'2026-12-10T23:56:21.192797+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(770,53,9,45.733,49.009,N'dictation/53/shared-30dabf92-1b8a-4f6f-86fe-eb0f16b44305.mp3',N'And you can get your money back when you return the cup.',N'[{"text":"And","start":45.908,"end":45.988},{"text":"you","start":46.108,"end":46.208},{"text":"can","start":46.288,"end":46.388},{"text":"get","start":46.468,"end":46.588},{"text":"your","start":46.648,"end":46.808},{"text":"money","start":46.888,"end":47.108},{"text":"back","start":47.208,"end":47.448},{"text":"when","start":47.589,"end":47.709},{"text":"you","start":47.749,"end":47.829},{"text":"return","start":47.929,"end":48.289},{"text":"the","start":48.409,"end":48.489},{"text":"cup.","start":48.549,"end":48.789}]',N'2026-12-10T23:56:21.192797+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(771,53,10,49.051,53.34,N'dictation/53/shared-30dabf92-1b8a-4f6f-86fe-eb0f16b44305.mp3',N'That''s fair. Well, maybe the government is right after all.',N'[{"text":"That''s","start":49.181,"end":49.462},{"text":"fair.","start":49.582,"end":49.842},{"text":"Well,","start":50.403,"end":50.683},{"text":"maybe","start":50.823,"end":51.124},{"text":"the","start":51.204,"end":51.284},{"text":"government","start":51.404,"end":51.925},{"text":"is","start":52.025,"end":52.085},{"text":"right","start":52.225,"end":52.485},{"text":"after","start":52.646,"end":52.906},{"text":"all.","start":53.106,"end":53.206}]',N'2026-12-10T23:56:21.192797+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(772,53,11,53.74,58.02,N'dictation/53/shared-30dabf92-1b8a-4f6f-86fe-eb0f16b44305.mp3',N'I''ll return all the paper coffee cups I use from now on.',N'[{"text":"I''ll","start":53.907,"end":54.067},{"text":"return","start":54.147,"end":54.508},{"text":"all","start":54.828,"end":54.949},{"text":"the","start":55.049,"end":55.129},{"text":"paper","start":55.189,"end":55.529},{"text":"coffee","start":55.649,"end":56.01},{"text":"cups","start":56.09,"end":56.37},{"text":"I","start":56.531,"end":56.551},{"text":"use","start":56.811,"end":56.971},{"text":"from","start":57.071,"end":57.211},{"text":"now","start":57.332,"end":57.512},{"text":"on.","start":57.772,"end":57.832}]',N'2026-12-10T23:56:21.192797+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(773,53,12,58.17,63.19,N'dictation/53/shared-30dabf92-1b8a-4f6f-86fe-eb0f16b44305.mp3',N'Good. We all need to recycle. It helps to keep the environment clean.',N'[{"text":"Good.","start":58.373,"end":58.613},{"text":"We","start":59.094,"end":59.174},{"text":"all","start":59.454,"end":59.614},{"text":"need","start":59.735,"end":59.935},{"text":"to","start":60.015,"end":60.135},{"text":"recycle.","start":60.215,"end":60.596},{"text":"It","start":61.176,"end":61.217},{"text":"helps","start":61.277,"end":61.557},{"text":"to","start":61.617,"end":61.697},{"text":"keep","start":61.777,"end":61.957},{"text":"the","start":62.038,"end":62.118},{"text":"environment","start":62.178,"end":62.678},{"text":"clean.","start":62.758,"end":63.019}]',N'2026-12-10T23:56:21.192797+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(774,54,0,0,11.08,N'dictation/54/shared-7e8b3efc-8f6e-4bab-bf91-038a4788d569.mp3',N'Unit 3. Growing Roses',N'[{"text":"Unit","start":8.86,"end":9.08},{"text":"3.","start":9.14,"end":9.32},{"text":"Growing","start":9.941,"end":10.301},{"text":"Roses","start":10.401,"end":10.881}]',N'2026-12-10T23:56:27.422720+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(775,54,1,12.36,13.95,N'dictation/54/shared-7e8b3efc-8f6e-4bab-bf91-038a4788d569.mp3',N'Excuse me, ma''am.',N'[{"text":"Excuse","start":12.762,"end":13.182},{"text":"me,","start":13.282,"end":13.382},{"text":"ma''am.","start":13.482,"end":13.742}]',N'2026-12-10T23:56:27.422720+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(776,54,2,14.17,16.88,N'dictation/54/shared-7e8b3efc-8f6e-4bab-bf91-038a4788d569.mp3',N'I have a problem with my rose bush.',N'[{"text":"I","start":14.343,"end":14.363},{"text":"have","start":14.463,"end":14.683},{"text":"a","start":14.843,"end":14.863},{"text":"problem","start":14.963,"end":15.483},{"text":"with","start":15.643,"end":15.783},{"text":"my","start":15.903,"end":16.003},{"text":"rose","start":16.123,"end":16.403},{"text":"bush.","start":16.463,"end":16.684}]',N'2026-12-10T23:56:27.422720+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(777,54,3,17.11,23.49,N'dictation/54/shared-7e8b3efc-8f6e-4bab-bf91-038a4788d569.mp3',N'It used to produce a lot of pink roses, but now it doesn''t produce any flowers at all.',N'[{"text":"It","start":17.244,"end":17.284},{"text":"used","start":17.504,"end":17.664},{"text":"to","start":17.744,"end":17.844},{"text":"produce","start":17.984,"end":18.324},{"text":"a","start":18.584,"end":18.624},{"text":"lot","start":18.724,"end":18.905},{"text":"of","start":19.005,"end":19.045},{"text":"pink","start":19.185,"end":19.385},{"text":"roses,","start":19.485,"end":19.865},{"text":"but","start":20.405,"end":20.585},{"text":"now","start":20.725,"end":20.925},{"text":"it","start":21.045,"end":21.085},{"text":"doesn''t","start":21.185,"end":21.506},{"text":"produce","start":21.606,"end":21.966},{"text":"any","start":22.126,"end":22.306},{"text":"flowers","start":22.406,"end":22.846},{"text":"at","start":23.006,"end":23.046},{"text":"all.","start":23.186,"end":23.306}]',N'2026-12-10T23:56:27.422720+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(778,54,4,23.58,29.67,N'dictation/54/shared-7e8b3efc-8f6e-4bab-bf91-038a4788d569.mp3',N'I see. That does seem like a problem. Do the leaves on the plant look healthy?',N'[{"text":"I","start":23.787,"end":23.807},{"text":"see.","start":24.047,"end":24.267},{"text":"That","start":24.807,"end":24.987},{"text":"does","start":25.107,"end":25.327},{"text":"seem","start":25.487,"end":25.687},{"text":"like","start":25.827,"end":26.008},{"text":"a","start":26.088,"end":26.128},{"text":"problem.","start":26.188,"end":26.668},{"text":"Do","start":27.228,"end":27.328},{"text":"the","start":27.468,"end":27.548},{"text":"leaves","start":27.648,"end":27.988},{"text":"on","start":28.128,"end":28.188},{"text":"the","start":28.288,"end":28.369},{"text":"plant","start":28.429,"end":28.729},{"text":"look","start":28.849,"end":29.009},{"text":"healthy?","start":29.069,"end":29.469}]',N'2026-12-10T23:56:27.422720+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(779,54,5,29.82,36.99,N'dictation/54/shared-7e8b3efc-8f6e-4bab-bf91-038a4788d569.mp3',N'Not really. The leaves used to be very green. Now most of them have turned brown.',N'[{"text":"Not","start":30.06,"end":30.32},{"text":"really.","start":30.46,"end":30.82},{"text":"The","start":31.541,"end":31.641},{"text":"leaves","start":31.701,"end":32.001},{"text":"used","start":32.321,"end":32.481},{"text":"to","start":32.541,"end":32.661},{"text":"be","start":32.801,"end":32.921},{"text":"very","start":33.161,"end":33.421},{"text":"green.","start":33.501,"end":33.781},{"text":"Now","start":34.402,"end":34.662},{"text":"most","start":34.922,"end":35.162},{"text":"of","start":35.262,"end":35.302},{"text":"them","start":35.382,"end":35.522},{"text":"have","start":35.702,"end":36.022},{"text":"turned","start":36.062,"end":36.323},{"text":"brown.","start":36.443,"end":36.723}]',N'2026-12-10T23:56:27.422720+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(780,54,6,37.08,40.98,N'dictation/54/shared-7e8b3efc-8f6e-4bab-bf91-038a4788d569.mp3',N'Well, I think your rose bush needs some fertilizer.',N'[{"text":"Well,","start":37.283,"end":37.563},{"text":"I","start":37.843,"end":37.863},{"text":"think","start":38.023,"end":38.223},{"text":"your","start":38.303,"end":38.464},{"text":"rose","start":38.564,"end":38.864},{"text":"bush","start":38.964,"end":39.204},{"text":"needs","start":39.344,"end":39.624},{"text":"some","start":39.704,"end":39.864},{"text":"fertilizer.","start":39.984,"end":40.744}]',N'2026-12-10T23:56:27.422720+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(781,54,7,41.15,45.25,N'dictation/54/shared-7e8b3efc-8f6e-4bab-bf91-038a4788d569.mp3',N'OK. What sort of fertilizer do you think I should use?',N'[{"text":"OK.","start":41.305,"end":41.405},{"text":"What","start":42.265,"end":42.425},{"text":"sort","start":42.545,"end":42.745},{"text":"of","start":42.845,"end":42.885},{"text":"fertilizer","start":43.005,"end":43.626},{"text":"do","start":43.846,"end":43.926},{"text":"you","start":44.026,"end":44.106},{"text":"think","start":44.186,"end":44.346},{"text":"I","start":44.486,"end":44.526},{"text":"should","start":44.606,"end":44.786},{"text":"use?","start":44.926,"end":45.086}]',N'2026-12-10T23:56:27.422720+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(782,54,8,45.46,51.83,N'dictation/54/shared-7e8b3efc-8f6e-4bab-bf91-038a4788d569.mp3',N'This liquid fertilizer is very good. It will help make your rose leaves green again.',N'[{"text":"This","start":45.627,"end":45.767},{"text":"liquid","start":45.987,"end":46.367},{"text":"fertilizer","start":46.467,"end":47.207},{"text":"is","start":47.347,"end":47.407},{"text":"very","start":47.547,"end":47.848},{"text":"good.","start":47.948,"end":48.228},{"text":"It","start":48.908,"end":48.968},{"text":"will","start":49.048,"end":49.248},{"text":"help","start":49.308,"end":49.508},{"text":"make","start":49.668,"end":49.888},{"text":"your","start":49.928,"end":50.089},{"text":"rose","start":50.189,"end":50.469},{"text":"leaves","start":50.589,"end":50.889},{"text":"green","start":50.989,"end":51.269},{"text":"again.","start":51.349,"end":51.609}]',N'2026-12-10T23:56:27.422720+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(783,54,9,52.24,59.09,N'dictation/54/shared-7e8b3efc-8f6e-4bab-bf91-038a4788d569.mp3',N'Then the plant should produce roses quite soon. The fertilizer costs about $10.',N'[{"text":"Then","start":52.401,"end":52.581},{"text":"the","start":52.682,"end":52.762},{"text":"plant","start":52.842,"end":53.142},{"text":"should","start":53.262,"end":53.502},{"text":"produce","start":53.582,"end":53.963},{"text":"roses","start":54.083,"end":54.523},{"text":"quite","start":54.664,"end":54.924},{"text":"soon.","start":55.044,"end":55.304},{"text":"The","start":55.945,"end":56.065},{"text":"fertilizer","start":56.165,"end":56.966},{"text":"costs","start":57.106,"end":57.487},{"text":"about","start":57.607,"end":57.887},{"text":"$10.","start":58.007,"end":58.828}]',N'2026-12-10T23:56:27.422720+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(784,54,10,59.3,62.67,N'dictation/54/shared-7e8b3efc-8f6e-4bab-bf91-038a4788d569.mp3',N'How long will it take for my rose bush to recover?',N'[{"text":"How","start":59.469,"end":59.609},{"text":"long","start":59.709,"end":59.969},{"text":"will","start":60.089,"end":60.249},{"text":"it","start":60.329,"end":60.39},{"text":"take","start":60.47,"end":60.71},{"text":"for","start":60.85,"end":61.03},{"text":"my","start":61.13,"end":61.27},{"text":"rose","start":61.371,"end":61.591},{"text":"bush","start":61.651,"end":61.851},{"text":"to","start":61.931,"end":62.031},{"text":"recover?","start":62.111,"end":62.512}]',N'2026-12-10T23:56:27.422720+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(785,54,11,62.77,64.8,N'dictation/54/shared-7e8b3efc-8f6e-4bab-bf91-038a4788d569.mp3',N'About two weeks, I think.',N'[{"text":"About","start":62.952,"end":63.252},{"text":"two","start":63.373,"end":63.553},{"text":"weeks,","start":63.713,"end":64.033},{"text":"I","start":64.193,"end":64.213},{"text":"think.","start":64.334,"end":64.554}]',N'2026-12-10T23:56:27.422720+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(786,54,12,64.883,68.986,N'dictation/54/shared-7e8b3efc-8f6e-4bab-bf91-038a4788d569.mp3',N'Great! I''ll take it. Thank you so much for your help.',N'[{"text":"Great!","start":65.014,"end":65.375},{"text":"I''ll","start":65.975,"end":66.155},{"text":"take","start":66.216,"end":66.436},{"text":"it.","start":66.536,"end":66.576},{"text":"Thank","start":67.096,"end":67.257},{"text":"you","start":67.337,"end":67.437},{"text":"so","start":67.637,"end":67.757},{"text":"much","start":67.917,"end":68.117},{"text":"for","start":68.238,"end":68.358},{"text":"your","start":68.418,"end":68.558},{"text":"help.","start":68.618,"end":68.798}]',N'2026-12-10T23:56:27.422720+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(787,54,13,69.024,70.1,N'dictation/54/shared-7e8b3efc-8f6e-4bab-bf91-038a4788d569.mp3',N'You''re welcome.',N'[{"text":"You''re","start":69.119,"end":69.359},{"text":"welcome.","start":69.419,"end":69.939}]',N'2026-12-10T23:56:27.422720+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(788,55,0,0,14.73,N'dictation/55/shared-11f92d5c-9c0f-4db1-9cca-9d8e2b75921e.mp3',N'Unit 4. Birdwatching I want to go birdwatching tomorrow.',N'[{"text":"Unit","start":8.74,"end":8.94},{"text":"4.","start":9.04,"end":9.221},{"text":"Birdwatching","start":9.821,"end":10.561},{"text":"I","start":12.362,"end":12.382},{"text":"want","start":12.522,"end":12.722},{"text":"to","start":12.782,"end":12.862},{"text":"go","start":12.922,"end":13.022},{"text":"birdwatching","start":13.202,"end":13.923},{"text":"tomorrow.","start":14.003,"end":14.523}]',N'2026-12-10T23:56:34.302209+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(789,55,1,15.12,17.7,N'dictation/55/shared-11f92d5c-9c0f-4db1-9cca-9d8e2b75921e.mp3',N'Do you know a good area for birds?',N'[{"text":"Do","start":15.203,"end":15.303},{"text":"you","start":15.383,"end":15.503},{"text":"know","start":15.623,"end":15.783},{"text":"a","start":15.883,"end":15.903},{"text":"good","start":16.004,"end":16.224},{"text":"area","start":16.404,"end":16.704},{"text":"for","start":16.804,"end":16.924},{"text":"birds?","start":17.024,"end":17.484}]',N'2026-12-10T23:56:34.303214+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(790,55,2,18.44,20.83,N'dictation/55/shared-11f92d5c-9c0f-4db1-9cca-9d8e2b75921e.mp3',N'There is a quiet park near here.',N'[{"text":"There","start":18.525,"end":18.765},{"text":"is","start":18.785,"end":18.885},{"text":"a","start":18.965,"end":18.985},{"text":"quiet","start":19.205,"end":19.585},{"text":"park","start":19.745,"end":19.985},{"text":"near","start":20.165,"end":20.345},{"text":"here.","start":20.485,"end":20.706}]',N'2026-12-10T23:56:34.303214+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(791,55,3,21.12,24.41,N'dictation/55/shared-11f92d5c-9c0f-4db1-9cca-9d8e2b75921e.mp3',N'There are always many beautiful birds there.',N'[{"text":"There","start":21.206,"end":21.386},{"text":"are","start":21.486,"end":21.566},{"text":"always","start":21.806,"end":22.166},{"text":"many","start":22.366,"end":22.606},{"text":"beautiful","start":22.766,"end":23.347},{"text":"birds","start":23.507,"end":23.847},{"text":"there.","start":23.967,"end":24.247}]',N'2026-12-10T23:56:34.303214+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(792,55,4,24.92,28.93,N'dictation/55/shared-11f92d5c-9c0f-4db1-9cca-9d8e2b75921e.mp3',N'Will I be able to see different types of birds in this area?',N'[{"text":"Will","start":25.047,"end":25.268},{"text":"I","start":25.408,"end":25.428},{"text":"be","start":25.568,"end":25.688},{"text":"able","start":25.828,"end":26.028},{"text":"to","start":26.088,"end":26.188},{"text":"see","start":26.248,"end":26.388},{"text":"different","start":26.528,"end":26.888},{"text":"types","start":26.948,"end":27.208},{"text":"of","start":27.308,"end":27.348},{"text":"birds","start":27.468,"end":27.829},{"text":"in","start":27.909,"end":27.949},{"text":"this","start":28.049,"end":28.209},{"text":"area?","start":28.369,"end":28.689}]',N'2026-12-10T23:56:34.303214+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(793,55,5,29.36,31.06,N'dictation/55/shared-11f92d5c-9c0f-4db1-9cca-9d8e2b75921e.mp3',N'Yes, I think so.',N'[{"text":"Yes,","start":29.54,"end":29.8},{"text":"I","start":30.24,"end":30.26},{"text":"think","start":30.38,"end":30.58},{"text":"so.","start":30.72,"end":30.86}]',N'2026-12-10T23:56:34.303214+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(794,55,6,31.39,37.07,N'dictation/55/shared-11f92d5c-9c0f-4db1-9cca-9d8e2b75921e.mp3',N'If you use binoculars, you can see the birds even if they are far away.',N'[{"text":"If","start":31.561,"end":31.601},{"text":"you","start":31.701,"end":31.801},{"text":"use","start":32.021,"end":32.181},{"text":"binoculars,","start":32.261,"end":33.101},{"text":"you","start":33.622,"end":33.742},{"text":"can","start":33.842,"end":34.002},{"text":"see","start":34.202,"end":34.362},{"text":"the","start":34.462,"end":34.562},{"text":"birds","start":34.642,"end":35.002},{"text":"even","start":35.442,"end":35.662},{"text":"if","start":35.743,"end":35.783},{"text":"they","start":35.883,"end":36.003},{"text":"are","start":36.043,"end":36.143},{"text":"far","start":36.223,"end":36.423},{"text":"away.","start":36.543,"end":36.843}]',N'2026-12-10T23:56:34.303214+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(795,55,7,37.56,38.37,N'dictation/55/shared-11f92d5c-9c0f-4db1-9cca-9d8e2b75921e.mp3',N'Great!',N'[{"text":"Great!","start":37.663,"end":38.084}]',N'2026-12-10T23:56:34.303214+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(796,55,8,38.78,42.66,N'dictation/55/shared-11f92d5c-9c0f-4db1-9cca-9d8e2b75921e.mp3',N'I have a book about all the different types of birds.',N'[{"text":"I","start":39.044,"end":39.064},{"text":"have","start":39.184,"end":39.364},{"text":"a","start":39.424,"end":39.444},{"text":"book","start":39.604,"end":39.864},{"text":"about","start":40.164,"end":40.405},{"text":"all","start":40.685,"end":40.805},{"text":"the","start":40.885,"end":40.965},{"text":"different","start":41.045,"end":41.385},{"text":"types","start":41.465,"end":41.765},{"text":"of","start":41.845,"end":41.885},{"text":"birds.","start":41.985,"end":42.445}]',N'2026-12-10T23:56:34.303214+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(797,55,9,43.16,46.67,N'dictation/55/shared-11f92d5c-9c0f-4db1-9cca-9d8e2b75921e.mp3',N'It seems as if you really like birdwatching.',N'[{"text":"It","start":43.346,"end":43.386},{"text":"seems","start":43.606,"end":43.926},{"text":"as","start":44.106,"end":44.166},{"text":"if","start":44.326,"end":44.366},{"text":"you","start":44.506,"end":44.626},{"text":"really","start":44.826,"end":45.187},{"text":"like","start":45.307,"end":45.547},{"text":"birdwatching.","start":45.687,"end":46.507}]',N'2026-12-10T23:56:34.303214+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(798,55,10,47.02,48.38,N'dictation/55/shared-11f92d5c-9c0f-4db1-9cca-9d8e2b75921e.mp3',N'Yes, I do.',N'[{"text":"Yes,","start":47.187,"end":47.528},{"text":"I","start":47.708,"end":47.748},{"text":"do.","start":47.868,"end":48.068}]',N'2026-12-10T23:56:34.303214+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(799,55,11,48.92,51.37,N'dictation/55/shared-11f92d5c-9c0f-4db1-9cca-9d8e2b75921e.mp3',N'Would you like to come with me tomorrow?',N'[{"text":"Would","start":49.028,"end":49.208},{"text":"you","start":49.248,"end":49.368},{"text":"like","start":49.488,"end":49.648},{"text":"to","start":49.728,"end":49.809},{"text":"come","start":49.949,"end":50.149},{"text":"with","start":50.189,"end":50.309},{"text":"me","start":50.409,"end":50.489},{"text":"tomorrow?","start":50.589,"end":51.149}]',N'2026-12-10T23:56:34.303214+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(800,55,12,51.78,53.06,N'dictation/55/shared-11f92d5c-9c0f-4db1-9cca-9d8e2b75921e.mp3',N'No, thank you.',N'[{"text":"No,","start":52.0,"end":52.14},{"text":"thank","start":52.32,"end":52.54},{"text":"you.","start":52.64,"end":52.9}]',N'2026-12-10T23:56:34.303214+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(801,55,13,53.28,55.82,N'dictation/55/shared-11f92d5c-9c0f-4db1-9cca-9d8e2b75921e.mp3',N'I think birdwatching is boring.',N'[{"text":"I","start":53.481,"end":53.501},{"text":"think","start":53.661,"end":53.841},{"text":"birdwatching","start":54.001,"end":54.841},{"text":"is","start":54.941,"end":54.981},{"text":"boring.","start":55.182,"end":55.582}]',N'2026-12-10T23:56:34.303214+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(802,55,14,56.27,57.74,N'dictation/55/shared-11f92d5c-9c0f-4db1-9cca-9d8e2b75921e.mp3',N'That''s not true.',N'[{"text":"That''s","start":56.502,"end":56.782},{"text":"not","start":56.862,"end":57.042},{"text":"true.","start":57.162,"end":57.483}]',N'2026-12-10T23:56:34.303214+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(803,55,15,57.99,60.2,N'dictation/55/shared-11f92d5c-9c0f-4db1-9cca-9d8e2b75921e.mp3',N'Birds are very interesting.',N'[{"text":"Birds","start":58.223,"end":58.543},{"text":"are","start":58.623,"end":58.683},{"text":"very","start":58.823,"end":59.183},{"text":"interesting.","start":59.384,"end":59.984}]',N'2026-12-10T23:56:34.303214+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(804,55,16,60.71,63.1,N'dictation/55/shared-11f92d5c-9c0f-4db1-9cca-9d8e2b75921e.mp3',N'Some birds have colorful feathers.',N'[{"text":"Some","start":60.904,"end":61.184},{"text":"birds","start":61.244,"end":61.525},{"text":"have","start":61.585,"end":61.745},{"text":"colorful","start":61.865,"end":62.325},{"text":"feathers.","start":62.445,"end":62.925}]',N'2026-12-10T23:56:34.303214+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(805,55,17,63.62,66.01,N'dictation/55/shared-11f92d5c-9c0f-4db1-9cca-9d8e2b75921e.mp3',N'Some birds sing beautiful songs.',N'[{"text":"Some","start":63.826,"end":64.086},{"text":"birds","start":64.126,"end":64.386},{"text":"sing","start":64.426,"end":64.586},{"text":"beautiful","start":64.686,"end":65.166},{"text":"songs.","start":65.286,"end":65.827}]',N'2026-12-10T23:56:34.303214+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(806,55,18,66.7,70.47,N'dictation/55/shared-11f92d5c-9c0f-4db1-9cca-9d8e2b75921e.mp3',N'Some birds make special nests to lay eggs in.',N'[{"text":"Some","start":66.887,"end":67.127},{"text":"birds","start":67.207,"end":67.467},{"text":"make","start":67.527,"end":67.687},{"text":"special","start":67.767,"end":68.168},{"text":"nests","start":68.288,"end":68.728},{"text":"to","start":69.108,"end":69.228},{"text":"lay","start":69.288,"end":69.468},{"text":"eggs","start":69.728,"end":69.948},{"text":"in.","start":70.129,"end":70.209}]',N'2026-12-10T23:56:34.304208+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(807,55,19,70.94,75.78,N'dictation/55/shared-11f92d5c-9c0f-4db1-9cca-9d8e2b75921e.mp3',N'Really? Maybe I will go birdwatching one day after all.',N'[{"text":"Really?","start":71.165,"end":71.586},{"text":"Maybe","start":72.268,"end":72.629},{"text":"I","start":72.749,"end":72.769},{"text":"will","start":72.95,"end":73.231},{"text":"go","start":73.311,"end":73.431},{"text":"birdwatching","start":73.552,"end":74.294},{"text":"one","start":74.494,"end":74.615},{"text":"day","start":74.675,"end":74.855},{"text":"after","start":75.016,"end":75.257},{"text":"all.","start":75.477,"end":75.678}]',N'2026-12-10T23:56:34.304208+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(826,57,0,0,12.79,N'dictation/57/shared-54e4c79f-e04c-41ba-86c7-822c8eef4225.mp3',N'An Easy Way to Shop Hey, Steve!',N'[{"text":"An","start":8.56,"end":8.6},{"text":"Easy","start":8.8,"end":9.061},{"text":"Way","start":9.161,"end":9.341},{"text":"to","start":9.461,"end":9.581},{"text":"Shop","start":9.661,"end":9.881},{"text":"Hey,","start":11.782,"end":12.162},{"text":"Steve!","start":12.222,"end":12.642}]',N'2026-12-10T23:56:47.773853+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(827,57,1,12.91,15.32,N'dictation/57/shared-54e4c79f-e04c-41ba-86c7-822c8eef4225.mp3',N'Look at my new MP3 player!',N'[{"text":"Look","start":13.062,"end":13.242},{"text":"at","start":13.362,"end":13.402},{"text":"my","start":13.502,"end":13.602},{"text":"new","start":13.742,"end":13.883},{"text":"player!","start":13.963,"end":14.523}]',N'2026-12-10T23:56:47.773853+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(828,57,2,15.54,19.23,N'dictation/57/shared-54e4c79f-e04c-41ba-86c7-822c8eef4225.mp3',N'Wow! It looks cool! Where did you buy it?',N'[{"text":"Wow!","start":15.763,"end":16.123},{"text":"It","start":16.444,"end":16.484},{"text":"looks","start":16.544,"end":16.784},{"text":"cool!","start":16.944,"end":17.304},{"text":"Where","start":17.884,"end":18.084},{"text":"did","start":18.144,"end":18.264},{"text":"you","start":18.304,"end":18.404},{"text":"buy","start":18.504,"end":18.744},{"text":"it?","start":18.945,"end":19.005}]',N'2026-12-10T23:56:47.775357+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(829,57,3,19.6,23.17,N'dictation/57/shared-54e4c79f-e04c-41ba-86c7-822c8eef4225.mp3',N'I bought it online at an electronics website.',N'[{"text":"I","start":19.765,"end":19.785},{"text":"bought","start":19.965,"end":20.225},{"text":"it","start":20.325,"end":20.365},{"text":"online","start":20.605,"end":21.125},{"text":"at","start":21.386,"end":21.446},{"text":"an","start":21.526,"end":21.586},{"text":"electronics","start":21.666,"end":22.386},{"text":"website.","start":22.466,"end":23.006}]',N'2026-12-10T23:56:47.775357+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(830,57,4,23.71,29.57,N'dictation/57/shared-54e4c79f-e04c-41ba-86c7-822c8eef4225.mp3',N'I''m not very good at using a computer. Is it hard to buy things online?',N'[{"text":"I''m","start":23.967,"end":24.087},{"text":"not","start":24.187,"end":24.347},{"text":"very","start":24.467,"end":24.727},{"text":"good","start":24.887,"end":25.087},{"text":"at","start":25.147,"end":25.187},{"text":"using","start":25.427,"end":25.687},{"text":"a","start":25.787,"end":25.807},{"text":"computer.","start":25.867,"end":26.488},{"text":"Is","start":27.248,"end":27.328},{"text":"it","start":27.448,"end":27.488},{"text":"hard","start":27.648,"end":27.888},{"text":"to","start":27.968,"end":28.068},{"text":"buy","start":28.148,"end":28.328},{"text":"things","start":28.468,"end":28.729},{"text":"online?","start":28.869,"end":29.389}]',N'2026-12-10T23:56:47.775357+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(831,57,5,30.29,37.55,N'dictation/57/shared-54e4c79f-e04c-41ba-86c7-822c8eef4225.mp3',N'It''s really easy. All you do is go to the website and choose the item you want to look at.',N'[{"text":"It''s","start":30.459,"end":30.619},{"text":"really","start":30.78,"end":31.16},{"text":"easy.","start":31.4,"end":31.7},{"text":"All","start":32.48,"end":32.6},{"text":"you","start":32.66,"end":32.781},{"text":"do","start":32.961,"end":33.141},{"text":"is","start":33.301,"end":33.421},{"text":"go","start":33.561,"end":33.701},{"text":"to","start":33.821,"end":33.921},{"text":"the","start":34.001,"end":34.081},{"text":"website","start":34.161,"end":34.742},{"text":"and","start":35.142,"end":35.222},{"text":"choose","start":35.322,"end":35.622},{"text":"the","start":35.682,"end":35.782},{"text":"item","start":35.962,"end":36.162},{"text":"you","start":36.242,"end":36.342},{"text":"want","start":36.462,"end":36.663},{"text":"to","start":36.723,"end":36.843},{"text":"look","start":36.903,"end":37.083},{"text":"at.","start":37.323,"end":37.383}]',N'2026-12-10T23:56:47.775357+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(832,57,6,37.94,41.59,N'dictation/57/shared-54e4c79f-e04c-41ba-86c7-822c8eef4225.mp3',N'There are so many items to choose from on the website.',N'[{"text":"There","start":38.023,"end":38.183},{"text":"are","start":38.263,"end":38.343},{"text":"so","start":38.543,"end":38.704},{"text":"many","start":38.844,"end":39.044},{"text":"items","start":39.304,"end":39.604},{"text":"to","start":39.684,"end":39.784},{"text":"choose","start":39.904,"end":40.224},{"text":"from","start":40.324,"end":40.504},{"text":"on","start":40.645,"end":40.705},{"text":"the","start":40.785,"end":40.865},{"text":"website.","start":40.925,"end":41.485}]',N'2026-12-10T23:56:47.775357+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(833,57,7,42.15,46.98,N'dictation/57/shared-54e4c79f-e04c-41ba-86c7-822c8eef4225.mp3',N'After you choose what you want to buy, you click on the checkout button.',N'[{"text":"After","start":42.345,"end":42.585},{"text":"you","start":42.646,"end":42.766},{"text":"choose","start":42.906,"end":43.226},{"text":"what","start":43.306,"end":43.426},{"text":"you","start":43.526,"end":43.606},{"text":"want","start":43.706,"end":43.906},{"text":"to","start":43.966,"end":44.046},{"text":"buy,","start":44.126,"end":44.366},{"text":"you","start":44.927,"end":45.027},{"text":"click","start":45.187,"end":45.407},{"text":"on","start":45.567,"end":45.607},{"text":"the","start":45.707,"end":45.787},{"text":"checkout","start":45.907,"end":46.347},{"text":"button.","start":46.467,"end":46.788}]',N'2026-12-10T23:56:47.775357+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(834,57,8,47.87,49.77,N'dictation/57/shared-54e4c79f-e04c-41ba-86c7-822c8eef4225.mp3',N'That does seem easy.',N'[{"text":"That","start":48.028,"end":48.228},{"text":"does","start":48.388,"end":48.689},{"text":"seem","start":48.789,"end":49.029},{"text":"easy.","start":49.189,"end":49.529}]',N'2026-12-10T23:56:47.775357+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(835,57,9,50.08,55.08,N'dictation/57/shared-54e4c79f-e04c-41ba-86c7-822c8eef4225.mp3',N'Yes, it is. It only takes about a week for your item to come.',N'[{"text":"Yes,","start":50.24,"end":50.501},{"text":"it","start":50.701,"end":50.741},{"text":"is.","start":50.921,"end":51.001},{"text":"It","start":51.702,"end":51.762},{"text":"only","start":51.902,"end":52.122},{"text":"takes","start":52.282,"end":52.563},{"text":"about","start":52.703,"end":53.023},{"text":"a","start":53.063,"end":53.083},{"text":"week","start":53.243,"end":53.424},{"text":"for","start":53.644,"end":53.764},{"text":"your","start":53.824,"end":53.964},{"text":"item","start":54.124,"end":54.325},{"text":"to","start":54.425,"end":54.485},{"text":"come.","start":54.605,"end":54.885}]',N'2026-12-10T23:56:47.775357+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(836,57,10,55.39,60.65,N'dictation/57/shared-54e4c79f-e04c-41ba-86c7-822c8eef4225.mp3',N'Of course, if you are in a hurry, you can pay more to get it sent faster.',N'[{"text":"Of","start":55.546,"end":55.586},{"text":"course,","start":55.666,"end":55.946},{"text":"if","start":56.467,"end":56.507},{"text":"you","start":56.587,"end":56.687},{"text":"are","start":56.807,"end":56.907},{"text":"in","start":57.007,"end":57.047},{"text":"a","start":57.128,"end":57.148},{"text":"hurry,","start":57.248,"end":57.528},{"text":"you","start":57.968,"end":58.089},{"text":"can","start":58.149,"end":58.289},{"text":"pay","start":58.389,"end":58.569},{"text":"more","start":58.709,"end":59.03},{"text":"to","start":59.17,"end":59.25},{"text":"get","start":59.31,"end":59.45},{"text":"it","start":59.51,"end":59.55},{"text":"sent","start":59.69,"end":59.89},{"text":"faster.","start":59.991,"end":60.291}]',N'2026-12-10T23:56:47.775357+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(837,57,11,61.31,64.12,N'dictation/57/shared-54e4c79f-e04c-41ba-86c7-822c8eef4225.mp3',N'Do you pay for the item when it comes?',N'[{"text":"Do","start":61.492,"end":61.592},{"text":"you","start":61.672,"end":61.772},{"text":"pay","start":61.892,"end":62.093},{"text":"for","start":62.213,"end":62.333},{"text":"the","start":62.433,"end":62.513},{"text":"item","start":62.733,"end":62.954},{"text":"when","start":63.034,"end":63.174},{"text":"it","start":63.254,"end":63.294},{"text":"comes?","start":63.454,"end":63.875}]',N'2026-12-10T23:56:47.775357+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(838,57,12,64.38,68.49,N'dictation/57/shared-54e4c79f-e04c-41ba-86c7-822c8eef4225.mp3',N'No, you have to pay for it online with a credit card.',N'[{"text":"No,","start":64.615,"end":64.796},{"text":"you","start":65.256,"end":65.356},{"text":"have","start":65.476,"end":65.656},{"text":"to","start":65.736,"end":65.797},{"text":"pay","start":65.957,"end":66.197},{"text":"for","start":66.297,"end":66.437},{"text":"it","start":66.537,"end":66.577},{"text":"online","start":66.818,"end":67.298},{"text":"with","start":67.378,"end":67.518},{"text":"a","start":67.558,"end":67.578},{"text":"credit","start":67.679,"end":67.959},{"text":"card.","start":68.059,"end":68.279}]',N'2026-12-10T23:56:47.775357+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(839,58,0,0,13.706,N'dictation/58/shared-2bd8ff45-c8bf-4849-bff2-3d718ae4c771.mp3',N'Cell Phone Messages I need to check my messages.',N'[{"text":"Cell","start":8.5,"end":8.72},{"text":"Phone","start":8.821,"end":9.061},{"text":"Messages","start":9.141,"end":9.641},{"text":"I","start":11.562,"end":11.582},{"text":"need","start":11.722,"end":11.942},{"text":"to","start":12.042,"end":12.142},{"text":"check","start":12.262,"end":12.482},{"text":"my","start":12.602,"end":12.722},{"text":"messages.","start":12.842,"end":13.423}]',N'2026-12-10T23:56:55.525350+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(840,58,1,13.754,18.14,N'dictation/58/shared-2bd8ff45-c8bf-4849-bff2-3d718ae4c771.mp3',N'How are you going to do that? We are in the middle of the freeway.',N'[{"text":"How","start":13.843,"end":14.043},{"text":"are","start":14.243,"end":14.323},{"text":"you","start":14.383,"end":14.463},{"text":"going","start":14.563,"end":14.843},{"text":"to","start":14.903,"end":15.003},{"text":"do","start":15.144,"end":15.264},{"text":"that?","start":15.384,"end":15.584},{"text":"We","start":16.084,"end":16.184},{"text":"are","start":16.344,"end":16.424},{"text":"in","start":16.524,"end":16.564},{"text":"the","start":16.644,"end":16.724},{"text":"middle","start":16.824,"end":17.104},{"text":"of","start":17.224,"end":17.265},{"text":"the","start":17.365,"end":17.445},{"text":"freeway.","start":17.525,"end":17.965}]',N'2026-12-10T23:56:55.525350+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(841,58,2,18.223,22.89,N'dictation/58/shared-2bd8ff45-c8bf-4849-bff2-3d718ae4c771.mp3',N'I''m going to use my cell phone. Haven''t you ever done that?',N'[{"text":"I''m","start":18.385,"end":18.485},{"text":"going","start":18.605,"end":18.945},{"text":"to","start":19.005,"end":19.105},{"text":"use","start":19.345,"end":19.546},{"text":"my","start":19.606,"end":19.706},{"text":"cell","start":19.886,"end":20.126},{"text":"phone.","start":20.226,"end":20.546},{"text":"Haven''t","start":21.006,"end":21.346},{"text":"you","start":21.406,"end":21.506},{"text":"ever","start":21.767,"end":21.967},{"text":"done","start":22.087,"end":22.307},{"text":"that?","start":22.387,"end":22.667}]',N'2026-12-10T23:56:55.526357+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(842,58,3,23.06,27.45,N'dictation/58/shared-2bd8ff45-c8bf-4849-bff2-3d718ae4c771.mp3',N'No, I just use my cell phone to talk to other people.',N'[{"text":"No,","start":23.367,"end":23.547},{"text":"I","start":24.208,"end":24.228},{"text":"just","start":24.368,"end":24.608},{"text":"use","start":24.868,"end":25.028},{"text":"my","start":25.148,"end":25.268},{"text":"cell","start":25.368,"end":25.588},{"text":"phone","start":25.668,"end":25.869},{"text":"to","start":25.989,"end":26.109},{"text":"talk","start":26.249,"end":26.449},{"text":"to","start":26.549,"end":26.649},{"text":"other","start":26.769,"end":26.929},{"text":"people.","start":26.969,"end":27.269}]',N'2026-12-10T23:56:55.526357+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(843,58,4,27.59,33.62,N'dictation/58/shared-2bd8ff45-c8bf-4849-bff2-3d718ae4c771.mp3',N'Now you can also use a cell phone to send and receive short text messages.',N'[{"text":"Now","start":27.78,"end":28.06},{"text":"you","start":28.2,"end":28.32},{"text":"can","start":28.4,"end":28.52},{"text":"also","start":28.78,"end":29.1},{"text":"use","start":29.34,"end":29.48},{"text":"a","start":29.621,"end":29.641},{"text":"cell","start":29.741,"end":29.981},{"text":"phone","start":30.081,"end":30.381},{"text":"to","start":30.661,"end":30.781},{"text":"send","start":30.961,"end":31.281},{"text":"and","start":31.401,"end":31.481},{"text":"receive","start":31.561,"end":32.002},{"text":"short","start":32.122,"end":32.382},{"text":"text","start":32.502,"end":32.782},{"text":"messages.","start":32.882,"end":33.382}]',N'2026-12-10T23:56:55.526357+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(844,58,5,33.87,35.48,N'dictation/58/shared-2bd8ff45-c8bf-4849-bff2-3d718ae4c771.mp3',N'It''s very useful.',N'[{"text":"It''s","start":34.022,"end":34.183},{"text":"very","start":34.363,"end":34.703},{"text":"useful.","start":34.903,"end":35.283}]',N'2026-12-10T23:56:55.526357+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(845,58,6,35.68,38.16,N'dictation/58/shared-2bd8ff45-c8bf-4849-bff2-3d718ae4c771.mp3',N'How do you send a message that way?',N'[{"text":"How","start":35.823,"end":36.003},{"text":"do","start":36.143,"end":36.243},{"text":"you","start":36.323,"end":36.424},{"text":"send","start":36.564,"end":36.784},{"text":"a","start":36.904,"end":36.924},{"text":"message","start":37.024,"end":37.404},{"text":"that","start":37.504,"end":37.704},{"text":"way?","start":37.784,"end":37.964}]',N'2026-12-10T23:56:55.526357+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(846,58,7,38.34,42.59,N'dictation/58/shared-2bd8ff45-c8bf-4849-bff2-3d718ae4c771.mp3',N'I just use the keys on the phone to type a short message.',N'[{"text":"I","start":38.544,"end":38.564},{"text":"just","start":38.705,"end":38.945},{"text":"use","start":39.165,"end":39.325},{"text":"the","start":39.445,"end":39.545},{"text":"keys","start":39.645,"end":39.985},{"text":"on","start":40.105,"end":40.145},{"text":"the","start":40.225,"end":40.305},{"text":"phone","start":40.385,"end":40.705},{"text":"to","start":40.885,"end":41.006},{"text":"type","start":41.106,"end":41.386},{"text":"a","start":41.486,"end":41.506},{"text":"short","start":41.586,"end":41.826},{"text":"message.","start":41.966,"end":42.406}]',N'2026-12-10T23:56:55.526357+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(847,58,8,42.95,44.98,N'dictation/58/shared-2bd8ff45-c8bf-4849-bff2-3d718ae4c771.mp3',N'Then I press the send button.',N'[{"text":"Then","start":43.106,"end":43.307},{"text":"I","start":43.447,"end":43.467},{"text":"press","start":43.587,"end":43.807},{"text":"the","start":43.927,"end":44.007},{"text":"send","start":44.087,"end":44.387},{"text":"button.","start":44.487,"end":44.767}]',N'2026-12-10T23:56:55.526357+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(848,58,9,45.35,47.94,N'dictation/58/shared-2bd8ff45-c8bf-4849-bff2-3d718ae4c771.mp3',N'It''s cheaper than making a phone call.',N'[{"text":"It''s","start":45.508,"end":45.648},{"text":"cheaper","start":45.808,"end":46.228},{"text":"than","start":46.308,"end":46.448},{"text":"making","start":46.568,"end":46.928},{"text":"a","start":47.048,"end":47.068},{"text":"phone","start":47.148,"end":47.408},{"text":"call.","start":47.508,"end":47.789}]',N'2026-12-10T23:56:55.526357+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(849,58,10,48.07,49.92,N'dictation/58/shared-2bd8ff45-c8bf-4849-bff2-3d718ae4c771.mp3',N'That''s a great idea.',N'[{"text":"That''s","start":48.209,"end":48.469},{"text":"a","start":48.709,"end":48.729},{"text":"great","start":48.809,"end":49.169},{"text":"idea.","start":49.349,"end":49.689}]',N'2026-12-10T23:56:55.526357+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(850,58,11,50.06,53.25,N'dictation/58/shared-2bd8ff45-c8bf-4849-bff2-3d718ae4c771.mp3',N'You can save both time and money that way.',N'[{"text":"You","start":50.181,"end":50.281},{"text":"can","start":50.361,"end":50.482},{"text":"save","start":50.622,"end":50.882},{"text":"both","start":51.142,"end":51.363},{"text":"time","start":51.643,"end":51.943},{"text":"and","start":52.123,"end":52.244},{"text":"money","start":52.384,"end":52.584},{"text":"that","start":52.664,"end":52.844},{"text":"way.","start":52.924,"end":53.085}]',N'2026-12-10T23:56:55.526357+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(851,58,12,53.35,58.32,N'dictation/58/shared-2bd8ff45-c8bf-4849-bff2-3d718ae4c771.mp3',N'Right. All my friends usually send me text messages now.',N'[{"text":"Right.","start":53.525,"end":53.845},{"text":"All","start":54.566,"end":54.686},{"text":"my","start":54.767,"end":54.907},{"text":"friends","start":55.067,"end":55.447},{"text":"usually","start":55.688,"end":56.148},{"text":"send","start":56.288,"end":56.549},{"text":"me","start":56.629,"end":56.729},{"text":"text","start":56.869,"end":57.169},{"text":"messages","start":57.289,"end":57.79},{"text":"now.","start":57.91,"end":58.13}]',N'2026-12-10T23:56:55.526357+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(852,58,13,58.61,62.23,N'dictation/58/shared-2bd8ff45-c8bf-4849-bff2-3d718ae4c771.mp3',N'Thanks for telling me about this. I''ll have to try it.',N'[{"text":"Thanks","start":58.711,"end":58.971},{"text":"for","start":59.051,"end":59.192},{"text":"telling","start":59.312,"end":59.632},{"text":"me","start":59.692,"end":59.772},{"text":"about","start":59.872,"end":60.133},{"text":"this.","start":60.233,"end":60.433},{"text":"I''ll","start":60.974,"end":61.134},{"text":"have","start":61.194,"end":61.394},{"text":"to","start":61.474,"end":61.554},{"text":"try","start":61.634,"end":61.875},{"text":"it.","start":61.955,"end":61.995}]',N'2026-12-10T23:56:55.526357+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(853,58,14,62.281,65.97,N'dictation/58/shared-2bd8ff45-c8bf-4849-bff2-3d718ae4c771.mp3',N'You''re welcome. I think you''ll find it useful.',N'[{"text":"You''re","start":62.395,"end":62.676},{"text":"welcome.","start":62.816,"end":63.356},{"text":"I","start":63.917,"end":63.937},{"text":"think","start":64.077,"end":64.298},{"text":"you''ll","start":64.358,"end":64.658},{"text":"find","start":64.758,"end":65.018},{"text":"it","start":65.139,"end":65.179},{"text":"useful.","start":65.419,"end":65.799}]',N'2026-12-10T23:56:55.526357+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(854,59,0,0,10.29,N'dictation/59/shared-8b6d5b7d-eb52-4466-b6d5-adc7a58715cd.mp3',N'Bubbles in Boiling Water',N'[{"text":"Bubbles","start":8.48,"end":8.901},{"text":"in","start":9.121,"end":9.161},{"text":"Boiling","start":9.341,"end":9.761},{"text":"Water","start":9.841,"end":10.101}]',N'2026-12-10T23:57:02.334658+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(855,59,1,11.56,15.44,N'dictation/59/shared-8b6d5b7d-eb52-4466-b6d5-adc7a58715cd.mp3',N'Where do the bubbles come from when you boil water?',N'[{"text":"Where","start":12.002,"end":12.242},{"text":"do","start":12.282,"end":12.442},{"text":"the","start":12.502,"end":12.562},{"text":"bubbles","start":12.702,"end":13.102},{"text":"come","start":13.302,"end":13.502},{"text":"from","start":13.642,"end":13.863},{"text":"when","start":14.043,"end":14.163},{"text":"you","start":14.223,"end":14.323},{"text":"boil","start":14.443,"end":14.743},{"text":"water?","start":14.863,"end":15.263}]',N'2026-12-10T23:57:02.335658+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(856,59,2,16.06,17.51,N'dictation/59/shared-8b6d5b7d-eb52-4466-b6d5-adc7a58715cd.mp3',N'Water is a liquid.',N'[{"text":"Water","start":16.264,"end":16.624},{"text":"is","start":16.684,"end":16.744},{"text":"a","start":16.844,"end":16.864},{"text":"liquid.","start":16.944,"end":17.284}]',N'2026-12-10T23:57:02.335658+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(857,59,3,17.89,22.02,N'dictation/59/shared-8b6d5b7d-eb52-4466-b6d5-adc7a58715cd.mp3',N'When it is heated, it moves around faster and faster.',N'[{"text":"When","start":17.984,"end":18.124},{"text":"it","start":18.264,"end":18.304},{"text":"is","start":18.444,"end":18.504},{"text":"heated,","start":18.624,"end":18.965},{"text":"it","start":19.425,"end":19.465},{"text":"moves","start":19.605,"end":19.905},{"text":"around","start":20.005,"end":20.365},{"text":"faster","start":20.545,"end":21.025},{"text":"and","start":21.126,"end":21.206},{"text":"faster.","start":21.346,"end":21.826}]',N'2026-12-10T23:57:02.335658+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(858,59,4,22.62,26.84,N'dictation/59/shared-8b6d5b7d-eb52-4466-b6d5-adc7a58715cd.mp3',N'When it starts to boil, the liquid turns into a gas.',N'[{"text":"When","start":22.726,"end":22.866},{"text":"it","start":22.946,"end":22.986},{"text":"starts","start":23.126,"end":23.446},{"text":"to","start":23.547,"end":23.627},{"text":"boil,","start":23.787,"end":24.087},{"text":"the","start":24.587,"end":24.687},{"text":"liquid","start":24.787,"end":25.187},{"text":"turns","start":25.307,"end":25.647},{"text":"into","start":25.767,"end":26.028},{"text":"a","start":26.128,"end":26.148},{"text":"gas.","start":26.228,"end":26.568}]',N'2026-12-10T23:57:02.335658+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(859,59,5,27.43,29.97,N'dictation/59/shared-8b6d5b7d-eb52-4466-b6d5-adc7a58715cd.mp3',N'This gas is called water vapor.',N'[{"text":"This","start":27.528,"end":27.708},{"text":"gas","start":27.908,"end":28.228},{"text":"is","start":28.388,"end":28.449},{"text":"called","start":28.569,"end":28.849},{"text":"water","start":29.009,"end":29.309},{"text":"vapor.","start":29.389,"end":29.769}]',N'2026-12-10T23:57:02.335658+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(860,59,6,30.66,33.86,N'dictation/59/shared-8b6d5b7d-eb52-4466-b6d5-adc7a58715cd.mp3',N'This gas is lighter than the water around it.',N'[{"text":"This","start":30.74,"end":30.92},{"text":"gas","start":31.1,"end":31.4},{"text":"is","start":31.54,"end":31.64},{"text":"lighter","start":31.781,"end":32.141},{"text":"than","start":32.281,"end":32.421},{"text":"the","start":32.501,"end":32.581},{"text":"water","start":32.681,"end":33.041},{"text":"around","start":33.181,"end":33.501},{"text":"it.","start":33.621,"end":33.661}]',N'2026-12-10T23:57:02.335658+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(861,59,7,34.22,35.95,N'dictation/59/shared-8b6d5b7d-eb52-4466-b6d5-adc7a58715cd.mp3',N'It rises to the top.',N'[{"text":"It","start":34.362,"end":34.402},{"text":"rises","start":34.562,"end":35.022},{"text":"to","start":35.142,"end":35.222},{"text":"the","start":35.302,"end":35.362},{"text":"top.","start":35.442,"end":35.762}]',N'2026-12-10T23:57:02.335658+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(862,59,8,36.4,38.83,N'dictation/59/shared-8b6d5b7d-eb52-4466-b6d5-adc7a58715cd.mp3',N'Then it disappears into the air.',N'[{"text":"Then","start":36.542,"end":36.743},{"text":"it","start":36.843,"end":36.883},{"text":"disappears","start":37.043,"end":37.763},{"text":"into","start":38.003,"end":38.203},{"text":"the","start":38.263,"end":38.363},{"text":"air.","start":38.543,"end":38.643}]',N'2026-12-10T23:57:02.335658+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(863,59,9,39.64,45.45,N'dictation/59/shared-8b6d5b7d-eb52-4466-b6d5-adc7a58715cd.mp3',N'As the water gets hotter and hotter, it starts turning into gas very quickly.',N'[{"text":"As","start":39.784,"end":39.844},{"text":"the","start":39.964,"end":40.044},{"text":"water","start":40.164,"end":40.504},{"text":"gets","start":40.584,"end":40.804},{"text":"hotter","start":40.924,"end":41.284},{"text":"and","start":41.365,"end":41.445},{"text":"hotter,","start":41.525,"end":41.885},{"text":"it","start":42.545,"end":42.585},{"text":"starts","start":42.725,"end":43.105},{"text":"turning","start":43.245,"end":43.625},{"text":"into","start":43.725,"end":43.926},{"text":"gas","start":44.026,"end":44.326},{"text":"very","start":44.526,"end":44.746},{"text":"quickly.","start":44.866,"end":45.266}]',N'2026-12-10T23:57:02.335658+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(864,59,10,46,48.87,N'dictation/59/shared-8b6d5b7d-eb52-4466-b6d5-adc7a58715cd.mp3',N'A lot of bubbles form at the same time.',N'[{"text":"A","start":46.146,"end":46.166},{"text":"lot","start":46.287,"end":46.527},{"text":"of","start":46.567,"end":46.607},{"text":"bubbles","start":46.727,"end":47.127},{"text":"form","start":47.287,"end":47.607},{"text":"at","start":47.747,"end":47.787},{"text":"the","start":47.867,"end":47.947},{"text":"same","start":48.007,"end":48.247},{"text":"time.","start":48.327,"end":48.668}]',N'2026-12-10T23:57:02.335658+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(865,59,11,49.45,52.4,N'dictation/59/shared-8b6d5b7d-eb52-4466-b6d5-adc7a58715cd.mp3',N'All these bubbles try to escape at once.',N'[{"text":"All","start":49.628,"end":49.768},{"text":"these","start":49.848,"end":49.988},{"text":"bubbles","start":50.128,"end":50.508},{"text":"try","start":50.688,"end":50.868},{"text":"to","start":50.988,"end":51.089},{"text":"escape","start":51.209,"end":51.629},{"text":"at","start":51.729,"end":51.769},{"text":"once.","start":51.989,"end":52.129}]',N'2026-12-10T23:57:02.335658+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(866,59,12,53.08,57.23,N'dictation/59/shared-8b6d5b7d-eb52-4466-b6d5-adc7a58715cd.mp3',N'The bubbles push the water out of the way and jump out.',N'[{"text":"The","start":53.161,"end":53.261},{"text":"bubbles","start":53.341,"end":53.742},{"text":"push","start":53.902,"end":54.142},{"text":"the","start":54.262,"end":54.342},{"text":"water","start":54.422,"end":54.723},{"text":"out","start":54.963,"end":55.043},{"text":"of","start":55.103,"end":55.143},{"text":"the","start":55.223,"end":55.283},{"text":"way","start":55.363,"end":55.563},{"text":"and","start":56.064,"end":56.164},{"text":"jump","start":56.444,"end":56.685},{"text":"out.","start":56.925,"end":57.045}]',N'2026-12-10T23:57:02.335658+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(867,59,13,57.66,60.19,N'dictation/59/shared-8b6d5b7d-eb52-4466-b6d5-adc7a58715cd.mp3',N'This is what we call boiling water.',N'[{"text":"This","start":57.806,"end":57.986},{"text":"is","start":58.086,"end":58.166},{"text":"what","start":58.246,"end":58.366},{"text":"we","start":58.446,"end":58.546},{"text":"call","start":58.626,"end":58.887},{"text":"boiling","start":59.187,"end":59.587},{"text":"water.","start":59.687,"end":60.008}]',N'2026-12-10T23:57:02.335658+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(868,59,14,60.85,63.68,N'dictation/59/shared-8b6d5b7d-eb52-4466-b6d5-adc7a58715cd.mp3',N'More and more water turns into gas.',N'[{"text":"More","start":61.029,"end":61.289},{"text":"and","start":61.369,"end":61.449},{"text":"more","start":61.549,"end":61.769},{"text":"water","start":61.889,"end":62.25},{"text":"turns","start":62.45,"end":62.79},{"text":"into","start":62.87,"end":63.05},{"text":"gas.","start":63.131,"end":63.431}]',N'2026-12-10T23:57:02.335658+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(869,59,15,64.22,66.87,N'dictation/59/shared-8b6d5b7d-eb52-4466-b6d5-adc7a58715cd.mp3',N'More of it disappears into the air.',N'[{"text":"More","start":64.412,"end":64.652},{"text":"of","start":64.732,"end":64.772},{"text":"it","start":64.892,"end":64.932},{"text":"disappears","start":65.052,"end":65.753},{"text":"into","start":66.013,"end":66.213},{"text":"the","start":66.273,"end":66.374},{"text":"air.","start":66.594,"end":66.694}]',N'2026-12-10T23:57:02.335658+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(870,59,16,67.24,71.03,N'dictation/59/shared-8b6d5b7d-eb52-4466-b6d5-adc7a58715cd.mp3',N'After a while, every drop of the water will be gone.',N'[{"text":"After","start":67.455,"end":67.675},{"text":"a","start":67.755,"end":67.775},{"text":"while,","start":67.875,"end":68.195},{"text":"every","start":68.676,"end":68.896},{"text":"drop","start":69.016,"end":69.296},{"text":"of","start":69.436,"end":69.476},{"text":"the","start":69.577,"end":69.637},{"text":"water","start":69.757,"end":70.077},{"text":"will","start":70.157,"end":70.337},{"text":"be","start":70.377,"end":70.437},{"text":"gone.","start":70.537,"end":70.878}]',N'2026-12-10T23:57:02.335658+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(871,59,17,71.36,72.79,N'dictation/59/shared-8b6d5b7d-eb52-4466-b6d5-adc7a58715cd.mp3',N'Try it and see!',N'[{"text":"Try","start":71.498,"end":71.739},{"text":"it","start":71.899,"end":71.939},{"text":"and","start":72.119,"end":72.199},{"text":"see!","start":72.339,"end":72.679}]',N'2026-12-10T23:57:02.335658+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(890,61,0,0,9.53,N'dictation/61/shared-c977f614-e08f-4435-bc37-65aa26500892.mp3',N'A new camera.',N'[{"text":"A","start":8.58,"end":8.6},{"text":"new","start":8.7,"end":8.841},{"text":"camera.","start":8.961,"end":9.361}]',N'2026-12-10T23:57:15.882529+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(891,61,1,10.79,13.59,N'dictation/61/shared-c977f614-e08f-4435-bc37-65aa26500892.mp3',N'I just bought a digital camera.',N'[{"text":"I","start":11.122,"end":11.142},{"text":"just","start":11.322,"end":11.622},{"text":"bought","start":11.822,"end":12.082},{"text":"a","start":12.282,"end":12.302},{"text":"digital","start":12.462,"end":12.862},{"text":"camera.","start":13.002,"end":13.403}]',N'2026-12-10T23:57:15.883626+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(892,61,2,13.75,16.22,N'dictation/61/shared-c977f614-e08f-4435-bc37-65aa26500892.mp3',N'What is wrong with your old camera?',N'[{"text":"What","start":13.943,"end":14.143},{"text":"is","start":14.263,"end":14.323},{"text":"wrong","start":14.463,"end":14.743},{"text":"with","start":14.843,"end":15.003},{"text":"your","start":15.063,"end":15.243},{"text":"old","start":15.343,"end":15.503},{"text":"camera?","start":15.603,"end":16.044}]',N'2026-12-10T23:57:15.883626+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(893,61,3,16.43,22.12,N'dictation/61/shared-c977f614-e08f-4435-bc37-65aa26500892.mp3',N'Nothing. I bought this one because I want to store my pictures on my computer.',N'[{"text":"Nothing.","start":16.624,"end":16.984},{"text":"I","start":17.584,"end":17.604},{"text":"bought","start":17.704,"end":17.945},{"text":"this","start":18.045,"end":18.205},{"text":"one","start":18.385,"end":18.485},{"text":"because","start":18.625,"end":18.965},{"text":"I","start":19.205,"end":19.225},{"text":"want","start":19.325,"end":19.505},{"text":"to","start":19.585,"end":19.685},{"text":"store","start":19.785,"end":20.125},{"text":"my","start":20.206,"end":20.326},{"text":"pictures","start":20.446,"end":20.906},{"text":"on","start":21.266,"end":21.306},{"text":"my","start":21.386,"end":21.486},{"text":"computer.","start":21.566,"end":21.986}]',N'2026-12-10T23:57:15.883626+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(894,61,4,22.177,23.23,N'dictation/61/shared-c977f614-e08f-4435-bc37-65aa26500892.mp3',N'I see.',N'[{"text":"I","start":22.366,"end":22.386},{"text":"see.","start":22.627,"end":22.887}]',N'2026-12-10T23:57:15.883626+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(895,61,5,23.41,28.96,N'dictation/61/shared-c977f614-e08f-4435-bc37-65aa26500892.mp3',N'I can also delete pictures that are not very good. I don''t have to print them.',N'[{"text":"I","start":23.587,"end":23.607},{"text":"can","start":23.687,"end":23.807},{"text":"also","start":24.007,"end":24.287},{"text":"delete","start":24.467,"end":24.868},{"text":"pictures","start":24.968,"end":25.428},{"text":"that","start":25.528,"end":25.648},{"text":"are","start":25.868,"end":25.948},{"text":"not","start":26.088,"end":26.308},{"text":"very","start":26.428,"end":26.648},{"text":"good.","start":26.748,"end":26.948},{"text":"I","start":27.569,"end":27.589},{"text":"don''t","start":27.689,"end":27.909},{"text":"have","start":27.969,"end":28.129},{"text":"to","start":28.209,"end":28.289},{"text":"print","start":28.369,"end":28.589},{"text":"them.","start":28.629,"end":28.769}]',N'2026-12-10T23:57:15.883626+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(896,61,6,29.11,34.31,N'dictation/61/shared-c977f614-e08f-4435-bc37-65aa26500892.mp3',N'I like to print all my photos. That''s why I like the old cameras.',N'[{"text":"I","start":29.32,"end":29.34},{"text":"like","start":29.52,"end":29.76},{"text":"to","start":29.86,"end":29.96},{"text":"print","start":30.08,"end":30.34},{"text":"all","start":30.46,"end":30.58},{"text":"my","start":30.64,"end":30.78},{"text":"photos.","start":30.94,"end":31.421},{"text":"That''s","start":31.961,"end":32.221},{"text":"why","start":32.281,"end":32.441},{"text":"I","start":32.621,"end":32.641},{"text":"like","start":32.781,"end":32.981},{"text":"the","start":33.101,"end":33.222},{"text":"old","start":33.342,"end":33.462},{"text":"cameras.","start":33.582,"end":34.102}]',N'2026-12-10T23:57:15.883626+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(897,61,7,34.46,39.74,N'dictation/61/shared-c977f614-e08f-4435-bc37-65aa26500892.mp3',N'Oh, you can print digital photos too. Many shops will print them for you.',N'[{"text":"Oh,","start":34.642,"end":34.722},{"text":"you","start":34.902,"end":35.022},{"text":"can","start":35.102,"end":35.242},{"text":"print","start":35.423,"end":35.723},{"text":"digital","start":35.923,"end":36.303},{"text":"photos","start":36.403,"end":36.823},{"text":"too.","start":36.923,"end":37.103},{"text":"Many","start":37.624,"end":37.904},{"text":"shops","start":38.044,"end":38.404},{"text":"will","start":38.504,"end":38.684},{"text":"print","start":38.744,"end":38.944},{"text":"them","start":38.964,"end":39.124},{"text":"for","start":39.224,"end":39.384},{"text":"you.","start":39.444,"end":39.564}]',N'2026-12-10T23:57:15.883626+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(898,61,8,39.87,40.68,N'dictation/61/shared-c977f614-e08f-4435-bc37-65aa26500892.mp3',N'Really?',N'[{"text":"Really?","start":40.045,"end":40.465}]',N'2026-12-10T23:57:15.883626+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(899,61,9,40.83,45.4,N'dictation/61/shared-c977f614-e08f-4435-bc37-65aa26500892.mp3',N'Yes. You can even buy a good printer and do it from home.',N'[{"text":"Yes.","start":40.945,"end":41.245},{"text":"You","start":41.705,"end":41.806},{"text":"can","start":41.866,"end":42.026},{"text":"even","start":42.266,"end":42.486},{"text":"buy","start":42.586,"end":42.846},{"text":"a","start":43.086,"end":43.106},{"text":"good","start":43.206,"end":43.386},{"text":"printer","start":43.486,"end":43.846},{"text":"and","start":44.147,"end":44.227},{"text":"do","start":44.427,"end":44.527},{"text":"it","start":44.627,"end":44.687},{"text":"from","start":44.747,"end":44.887},{"text":"home.","start":44.987,"end":45.207}]',N'2026-12-10T23:57:15.883626+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(900,61,10,45.5,50.11,N'dictation/61/shared-c977f614-e08f-4435-bc37-65aa26500892.mp3',N'That seems easy. How do you store these digital pictures?',N'[{"text":"That","start":45.667,"end":45.847},{"text":"seems","start":45.987,"end":46.268},{"text":"easy.","start":46.428,"end":46.748},{"text":"How","start":47.328,"end":47.508},{"text":"do","start":47.608,"end":47.708},{"text":"you","start":47.788,"end":47.908},{"text":"store","start":48.028,"end":48.369},{"text":"these","start":48.469,"end":48.649},{"text":"digital","start":48.769,"end":49.189},{"text":"pictures?","start":49.289,"end":49.849}]',N'2026-12-10T23:57:15.883626+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(901,61,11,50.28,55.43,N'dictation/61/shared-c977f614-e08f-4435-bc37-65aa26500892.mp3',N'You can store the pictures on your computer, but you might run out of space.',N'[{"text":"You","start":50.381,"end":50.502},{"text":"can","start":50.562,"end":50.682},{"text":"store","start":50.782,"end":51.082},{"text":"the","start":51.202,"end":51.302},{"text":"pictures","start":51.362,"end":51.823},{"text":"on","start":52.043,"end":52.083},{"text":"your","start":52.163,"end":52.303},{"text":"computer,","start":52.383,"end":52.824},{"text":"but","start":53.264,"end":53.525},{"text":"you","start":53.645,"end":53.765},{"text":"might","start":53.965,"end":54.185},{"text":"run","start":54.285,"end":54.446},{"text":"out","start":54.606,"end":54.706},{"text":"of","start":54.766,"end":54.806},{"text":"space.","start":54.926,"end":55.246}]',N'2026-12-10T23:57:15.883626+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(902,61,12,55.79,59.44,N'dictation/61/shared-c977f614-e08f-4435-bc37-65aa26500892.mp3',N'I save all the pictures I like on compact discs.',N'[{"text":"I","start":56.047,"end":56.067},{"text":"save","start":56.227,"end":56.428},{"text":"all","start":56.648,"end":56.768},{"text":"the","start":56.828,"end":56.888},{"text":"pictures","start":56.948,"end":57.329},{"text":"I","start":57.549,"end":57.569},{"text":"like","start":57.649,"end":57.869},{"text":"on","start":58.189,"end":58.229},{"text":"compact","start":58.41,"end":58.83},{"text":"discs.","start":58.89,"end":59.13}]',N'2026-12-10T23:57:15.883626+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(903,61,13,59.78,63.83,N'dictation/61/shared-c977f614-e08f-4435-bc37-65aa26500892.mp3',N'You can store more than 700 photos on one CD.',N'[{"text":"You","start":59.891,"end":59.971},{"text":"can","start":60.031,"end":60.131},{"text":"store","start":60.231,"end":60.532},{"text":"more","start":60.692,"end":60.872},{"text":"than","start":60.932,"end":61.052},{"text":"700","start":61.253,"end":61.993},{"text":"photos","start":62.133,"end":62.534},{"text":"on","start":62.794,"end":62.834},{"text":"one","start":63.074,"end":63.174},{"text":"CD.","start":63.235,"end":63.475}]',N'2026-12-10T23:57:15.883626+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(904,61,14,64.01,68.09,N'dictation/61/shared-c977f614-e08f-4435-bc37-65aa26500892.mp3',N'Great! Maybe I should get a digital camera too.',N'[{"text":"Great!","start":64.196,"end":64.636},{"text":"Maybe","start":65.177,"end":65.497},{"text":"I","start":65.697,"end":65.717},{"text":"should","start":65.837,"end":66.037},{"text":"get","start":66.118,"end":66.298},{"text":"a","start":66.398,"end":66.418},{"text":"digital","start":66.538,"end":66.958},{"text":"camera","start":67.038,"end":67.419},{"text":"too.","start":67.559,"end":67.999}]',N'2026-12-10T23:57:15.883626+07:00');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(905,60,0,0,16.56,N'dictation/60/shared-f9907e4a-6fbe-4d7b-ab0b-e242a97037dc.mp3',N'The Blue Sky Joe asked me something about science just now, but I didn''t know the answer.',N'[{"text":"The","start":8.52,"end":8.62},{"text":"Blue","start":8.7,"end":8.941},{"text":"Sky","start":9.021,"end":9.221},{"text":"Joe","start":11.221,"end":11.542},{"text":"asked","start":11.782,"end":11.942},{"text":"me","start":11.982,"end":12.082},{"text":"something","start":12.202,"end":12.602},{"text":"about","start":12.682,"end":12.922},{"text":"science","start":13.062,"end":13.482},{"text":"just","start":13.562,"end":13.803},{"text":"now,","start":13.903,"end":14.143},{"text":"but","start":14.743,"end":14.863},{"text":"I","start":14.943,"end":14.963},{"text":"didn''t","start":15.083,"end":15.363},{"text":"know","start":15.423,"end":15.563},{"text":"the","start":15.663,"end":15.783},{"text":"answer.","start":15.943,"end":16.264}]',N'2026-12-10T17:26:25.448689Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(906,60,1,17.07,19.62,N'dictation/60/shared-f9907e4a-6fbe-4d7b-ab0b-e242a97037dc.mp3',N'I''m good at science. Ask me.',N'[{"text":"I''m","start":17.224,"end":17.404},{"text":"good","start":17.564,"end":17.704},{"text":"at","start":17.784,"end":17.824},{"text":"science.","start":17.884,"end":18.364},{"text":"Ask","start":18.865,"end":18.985},{"text":"me.","start":19.145,"end":19.285}]',N'2026-12-10T17:26:25.465001Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(907,60,2,19.91,23.28,N'dictation/60/shared-f9907e4a-6fbe-4d7b-ab0b-e242a97037dc.mp3',N'Okay. Why is the sky blue?',N'[{"text":"Okay.","start":20.285,"end":20.665},{"text":"Why","start":21.526,"end":21.706},{"text":"is","start":21.866,"end":21.926},{"text":"the","start":21.986,"end":22.086},{"text":"sky","start":22.166,"end":22.466},{"text":"blue?","start":22.626,"end":22.986}]',N'2026-12-10T17:26:25.466002Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(908,60,3,23.86,26.25,N'dictation/60/shared-f9907e4a-6fbe-4d7b-ab0b-e242a97037dc.mp3',N'I''ll explain it in a simple way.',N'[{"text":"I''ll","start":24.087,"end":24.227},{"text":"explain","start":24.267,"end":24.827},{"text":"it","start":24.947,"end":24.987},{"text":"in","start":25.127,"end":25.167},{"text":"a","start":25.267,"end":25.287},{"text":"simple","start":25.467,"end":25.787},{"text":"way.","start":25.867,"end":26.008}]',N'2026-12-10T17:26:25.467001Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(909,60,4,26.72,30.17,N'dictation/60/shared-f9907e4a-6fbe-4d7b-ab0b-e242a97037dc.mp3',N'Light comes through the air from the sun in waves.',N'[{"text":"Light","start":26.908,"end":27.128},{"text":"comes","start":27.308,"end":27.588},{"text":"through","start":27.788,"end":27.988},{"text":"the","start":28.188,"end":28.248},{"text":"air","start":28.288,"end":28.369},{"text":"from","start":28.549,"end":28.649},{"text":"the","start":28.729,"end":28.809},{"text":"sun","start":28.949,"end":29.149},{"text":"in","start":29.369,"end":29.429},{"text":"waves.","start":29.549,"end":29.829}]',N'2026-12-10T17:26:25.468001Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(910,60,5,30.56,33.41,N'dictation/60/shared-f9907e4a-6fbe-4d7b-ab0b-e242a97037dc.mp3',N'The light is in many colors, right?',N'[{"text":"The","start":30.8,"end":30.9},{"text":"light","start":30.98,"end":31.22},{"text":"is","start":31.42,"end":31.48},{"text":"in","start":31.581,"end":31.641},{"text":"many","start":31.761,"end":31.981},{"text":"colors,","start":32.101,"end":32.541},{"text":"right?","start":32.841,"end":33.141}]',N'2026-12-10T17:26:25.468321Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(911,60,6,33.56,34.13,N'dictation/60/shared-f9907e4a-6fbe-4d7b-ab0b-e242a97037dc.mp3',N'Right.',N'[{"text":"Right.","start":33.782,"end":34.002}]',N'2026-12-10T17:26:25.469325Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(912,60,7,34.71,38.11,N'dictation/60/shared-f9907e4a-6fbe-4d7b-ab0b-e242a97037dc.mp3',N'Blue light waves are smaller than air molecules.',N'[{"text":"Blue","start":34.802,"end":35.122},{"text":"light","start":35.262,"end":35.462},{"text":"waves","start":35.583,"end":35.903},{"text":"are","start":36.103,"end":36.203},{"text":"smaller","start":36.303,"end":36.783},{"text":"than","start":36.863,"end":36.983},{"text":"air","start":37.103,"end":37.223},{"text":"molecules.","start":37.283,"end":37.744}]',N'2026-12-10T17:26:25.470329Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(913,60,8,38.41,41.58,N'dictation/60/shared-f9907e4a-6fbe-4d7b-ab0b-e242a97037dc.mp3',N'They sometimes get absorbed by these molecules.',N'[{"text":"They","start":38.544,"end":38.664},{"text":"sometimes","start":38.804,"end":39.364},{"text":"get","start":39.464,"end":39.605},{"text":"absorbed","start":39.685,"end":40.165},{"text":"by","start":40.245,"end":40.365},{"text":"these","start":40.465,"end":40.625},{"text":"molecules.","start":40.725,"end":41.145}]',N'2026-12-10T17:26:25.470329Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(914,60,9,41.99,42.8,N'dictation/60/shared-f9907e4a-6fbe-4d7b-ab0b-e242a97037dc.mp3',N'Okay.',N'[{"text":"Okay.","start":42.286,"end":42.646}]',N'2026-12-10T17:26:25.471329Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(915,60,10,43.09,44.64,N'dictation/60/shared-f9907e4a-6fbe-4d7b-ab0b-e242a97037dc.mp3',N'What happens then?',N'[{"text":"What","start":43.326,"end":43.486},{"text":"happens","start":43.586,"end":43.967},{"text":"then?","start":44.087,"end":44.327}]',N'2026-12-10T17:26:25.471329Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(916,60,11,45.11,48.94,N'dictation/60/shared-f9907e4a-6fbe-4d7b-ab0b-e242a97037dc.mp3',N'Then the blue light waves scatter in many directions.',N'[{"text":"Then","start":45.307,"end":45.487},{"text":"the","start":45.648,"end":45.728},{"text":"blue","start":45.868,"end":46.148},{"text":"light","start":46.248,"end":46.468},{"text":"waves","start":46.588,"end":46.728},{"text":"scatter","start":46.888,"end":47.588},{"text":"in","start":47.669,"end":47.709},{"text":"many","start":47.849,"end":48.069},{"text":"directions.","start":48.149,"end":48.689}]',N'2026-12-10T17:26:25.472329Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(917,60,12,49.32,54.52,N'dictation/60/shared-f9907e4a-6fbe-4d7b-ab0b-e242a97037dc.mp3',N'Your eyes see this blue light from above you after it leaves the air molecules.',N'[{"text":"Your","start":49.44,"end":49.6},{"text":"eyes","start":49.74,"end":49.9},{"text":"see","start":50.06,"end":50.2},{"text":"this","start":50.3,"end":50.4},{"text":"blue","start":50.52,"end":50.74},{"text":"light","start":50.841,"end":51.081},{"text":"from","start":51.201,"end":51.341},{"text":"above","start":51.441,"end":51.721},{"text":"you","start":51.801,"end":51.921},{"text":"after","start":52.501,"end":52.701},{"text":"it","start":52.781,"end":52.821},{"text":"leaves","start":52.941,"end":53.222},{"text":"the","start":53.282,"end":53.362},{"text":"air","start":53.482,"end":53.602},{"text":"molecules.","start":53.642,"end":54.242}]',N'2026-12-10T17:26:25.472631Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(918,60,13,55.13,57.91,N'dictation/60/shared-f9907e4a-6fbe-4d7b-ab0b-e242a97037dc.mp3',N'So that is what makes the sky blue.',N'[{"text":"So","start":55.343,"end":55.463},{"text":"that","start":55.643,"end":55.883},{"text":"is","start":56.003,"end":56.063},{"text":"what","start":56.143,"end":56.283},{"text":"makes","start":56.383,"end":56.623},{"text":"the","start":56.703,"end":56.803},{"text":"sky","start":56.883,"end":57.163},{"text":"blue.","start":57.303,"end":57.644}]',N'2026-12-10T17:26:25.473735Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(919,60,14,58.36,60.78,N'dictation/60/shared-f9907e4a-6fbe-4d7b-ab0b-e242a97037dc.mp3',N'What happens to the other colors?',N'[{"text":"What","start":58.624,"end":58.784},{"text":"happens","start":58.864,"end":59.264},{"text":"to","start":59.344,"end":59.464},{"text":"the","start":59.544,"end":59.624},{"text":"other","start":59.785,"end":59.985},{"text":"colors?","start":60.065,"end":60.525}]',N'2026-12-10T17:26:25.473735Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(920,60,15,61.21,63.98,N'dictation/60/shared-f9907e4a-6fbe-4d7b-ab0b-e242a97037dc.mp3',N'They reflect off the things that they hit.',N'[{"text":"They","start":61.385,"end":61.545},{"text":"reflect","start":61.685,"end":62.206},{"text":"off","start":62.446,"end":62.546},{"text":"the","start":62.646,"end":62.726},{"text":"things","start":62.826,"end":63.106},{"text":"that","start":63.166,"end":63.306},{"text":"they","start":63.326,"end":63.446},{"text":"hit.","start":63.526,"end":63.786}]',N'2026-12-10T17:26:25.474734Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(921,60,16,64.37,69.61,N'dictation/60/shared-f9907e4a-6fbe-4d7b-ab0b-e242a97037dc.mp3',N'Your shirt is red because our eyes see the red light reflected from it.',N'[{"text":"Your","start":64.527,"end":64.727},{"text":"shirt","start":64.907,"end":65.167},{"text":"is","start":65.227,"end":65.327},{"text":"red","start":65.427,"end":65.667},{"text":"because","start":66.067,"end":66.387},{"text":"our","start":66.668,"end":66.788},{"text":"eyes","start":67.068,"end":67.228},{"text":"see","start":67.408,"end":67.528},{"text":"the","start":67.608,"end":67.688},{"text":"red","start":67.808,"end":67.988},{"text":"light","start":68.128,"end":68.368},{"text":"reflected","start":68.528,"end":69.089},{"text":"from","start":69.189,"end":69.349},{"text":"it.","start":69.469,"end":69.509}]',N'2026-12-10T17:26:25.474734Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(922,60,17,70.41,73.98,N'dictation/60/shared-f9907e4a-6fbe-4d7b-ab0b-e242a97037dc.mp3',N'Now I understand why the sky is blue.',NULL,N'2026-12-10T17:26:25.476661Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(923,56,0,0,9.76,N'dictation/56/shared-96d5cda4-d190-468b-9a2c-060fe1c21ef6.mp3',N'Unit 5. Trees in the Forest',N'[{"text":"Unit","start":7.16,"end":7.34},{"text":"5.","start":7.421,"end":7.781},{"text":"Trees","start":8.221,"end":8.621},{"text":"in","start":8.861,"end":8.901},{"text":"the","start":8.961,"end":9.041},{"text":"Forest","start":9.121,"end":9.522}]',N'2026-12-10T17:27:02.767333Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(924,56,1,11.02,14.21,N'dictation/56/shared-96d5cda4-d190-468b-9a2c-060fe1c21ef6.mp3',N'There are many forests in North America.',N'[{"text":"There","start":11.502,"end":11.703},{"text":"are","start":11.823,"end":11.903},{"text":"many","start":12.003,"end":12.223},{"text":"forests","start":12.383,"end":12.863},{"text":"in","start":13.023,"end":13.063},{"text":"North","start":13.143,"end":13.383},{"text":"America.","start":13.463,"end":13.984}]',N'2026-12-10T17:27:02.771001Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(925,56,2,14.74,17.32,N'dictation/56/shared-96d5cda4-d190-468b-9a2c-060fe1c21ef6.mp3',N'There are many trees in these forests.',N'[{"text":"There","start":14.824,"end":15.004},{"text":"are","start":15.084,"end":15.164},{"text":"many","start":15.244,"end":15.444},{"text":"trees","start":15.584,"end":15.945},{"text":"in","start":16.145,"end":16.185},{"text":"these","start":16.265,"end":16.445},{"text":"forests.","start":16.545,"end":17.145}]',N'2026-12-10T17:27:02.771845Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(926,56,3,18.02,21.8,N'dictation/56/shared-96d5cda4-d190-468b-9a2c-060fe1c21ef6.mp3',N'Some of these trees are more than 200 feet tall.',N'[{"text":"Some","start":18.226,"end":18.446},{"text":"of","start":18.486,"end":18.546},{"text":"these","start":18.626,"end":18.806},{"text":"trees","start":18.946,"end":19.266},{"text":"are","start":19.546,"end":19.626},{"text":"more","start":19.666,"end":19.826},{"text":"than","start":19.866,"end":19.986},{"text":"200","start":20.146,"end":20.867},{"text":"feet","start":20.987,"end":21.207},{"text":"tall.","start":21.287,"end":21.647}]',N'2026-12-10T17:27:02.772844Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(927,56,4,22.47,25.26,N'dictation/56/shared-96d5cda4-d190-468b-9a2c-060fe1c21ef6.mp3',N'Some are over 500 years old.',N'[{"text":"Some","start":22.708,"end":22.968},{"text":"are","start":23.048,"end":23.148},{"text":"over","start":23.288,"end":23.448},{"text":"500","start":23.628,"end":24.328},{"text":"years","start":24.408,"end":24.669},{"text":"old.","start":24.889,"end":25.049}]',N'2026-12-10T17:27:02.772844Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(928,56,5,26.18,29.24,N'dictation/56/shared-96d5cda4-d190-468b-9a2c-060fe1c21ef6.mp3',N'Several kinds of trees grow in these forests.',N'[{"text":"Several","start":26.36,"end":26.72},{"text":"kinds","start":26.8,"end":27.08},{"text":"of","start":27.16,"end":27.2},{"text":"trees","start":27.32,"end":27.641},{"text":"grow","start":27.761,"end":28.021},{"text":"in","start":28.101,"end":28.161},{"text":"these","start":28.221,"end":28.381},{"text":"forests.","start":28.481,"end":29.081}]',N'2026-12-10T17:27:02.773948Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(929,56,6,29.6,32.61,N'dictation/56/shared-96d5cda4-d190-468b-9a2c-060fe1c21ef6.mp3',N'Fir, cedar, and pine are three.',N'[{"text":"Fir,","start":29.682,"end":29.942},{"text":"cedar,","start":30.422,"end":30.782},{"text":"and","start":31.183,"end":31.283},{"text":"pine","start":31.383,"end":31.743},{"text":"are","start":31.923,"end":32.003},{"text":"three.","start":32.083,"end":32.383}]',N'2026-12-10T17:27:02.773948Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(930,56,7,33.9,36.56,N'dictation/56/shared-96d5cda4-d190-468b-9a2c-060fe1c21ef6.mp3',N'These trees grow in different areas.',N'[{"text":"These","start":34.205,"end":34.425},{"text":"trees","start":34.565,"end":34.885},{"text":"grow","start":34.985,"end":35.225},{"text":"in","start":35.325,"end":35.365},{"text":"different","start":35.465,"end":35.805},{"text":"areas.","start":35.946,"end":36.386}]',N'2026-12-10T17:27:02.775452Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(931,56,8,37.14,38.92,N'dictation/56/shared-96d5cda4-d190-468b-9a2c-060fe1c21ef6.mp3',N'Some grow in forests.',N'[{"text":"Some","start":37.326,"end":37.586},{"text":"grow","start":37.687,"end":37.887},{"text":"in","start":37.987,"end":38.027},{"text":"forests.","start":38.147,"end":38.767}]',N'2026-12-10T17:27:02.775452Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(932,56,9,39.35,41.28,N'dictation/56/shared-96d5cda4-d190-468b-9a2c-060fe1c21ef6.mp3',N'Some grow on the mountains.',N'[{"text":"Some","start":39.528,"end":39.748},{"text":"grow","start":39.828,"end":40.068},{"text":"on","start":40.268,"end":40.308},{"text":"the","start":40.368,"end":40.428},{"text":"mountains.","start":40.508,"end":41.089}]',N'2026-12-10T17:27:02.776786Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(933,56,10,42.17,48.4,N'dictation/56/shared-96d5cda4-d190-468b-9a2c-060fe1c21ef6.mp3',N'People who lived in this place long ago used these trees to make things out of wood.',N'[{"text":"People","start":42.259,"end":42.579},{"text":"who","start":42.639,"end":42.739},{"text":"lived","start":42.879,"end":43.14},{"text":"in","start":43.2,"end":43.24},{"text":"this","start":43.32,"end":43.48},{"text":"place","start":43.62,"end":43.96},{"text":"long","start":44.1,"end":44.36},{"text":"ago","start":44.46,"end":44.72},{"text":"used","start":45.541,"end":45.701},{"text":"these","start":45.781,"end":46.021},{"text":"trees","start":46.161,"end":46.521},{"text":"to","start":46.621,"end":46.721},{"text":"make","start":46.821,"end":47.021},{"text":"things","start":47.122,"end":47.382},{"text":"out","start":47.602,"end":47.682},{"text":"of","start":47.762,"end":47.802},{"text":"wood.","start":47.922,"end":48.222}]',N'2026-12-10T17:27:02.776786Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(934,56,11,49.64,53.42,N'dictation/56/shared-96d5cda4-d190-468b-9a2c-060fe1c21ef6.mp3',N'Many of these trees are now in special areas.',N'[{"text":"Many","start":50.103,"end":50.383},{"text":"of","start":50.463,"end":50.503},{"text":"these","start":50.603,"end":50.823},{"text":"trees","start":50.943,"end":51.263},{"text":"are","start":51.484,"end":51.564},{"text":"now","start":51.664,"end":51.904},{"text":"in","start":52.024,"end":52.064},{"text":"special","start":52.164,"end":52.584},{"text":"areas.","start":52.744,"end":53.244}]',N'2026-12-10T17:27:02.778029Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(935,56,12,54.29,58.52,N'dictation/56/shared-96d5cda4-d190-468b-9a2c-060fe1c21ef6.mp3',N'These areas are called forest reserves or national parks.',N'[{"text":"These","start":54.425,"end":54.685},{"text":"areas","start":54.845,"end":55.225},{"text":"are","start":55.405,"end":55.506},{"text":"called","start":55.566,"end":55.806},{"text":"forest","start":55.906,"end":56.246},{"text":"reserves","start":56.326,"end":56.866},{"text":"or","start":57.206,"end":57.286},{"text":"national","start":57.406,"end":57.847},{"text":"parks.","start":57.927,"end":58.327}]',N'2026-12-10T17:27:02.778029Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(936,56,13,59.36,62.43,N'dictation/56/shared-96d5cda4-d190-468b-9a2c-060fe1c21ef6.mp3',N'Some parks charge a small entrance fee.',N'[{"text":"Some","start":59.547,"end":59.788},{"text":"parks","start":59.868,"end":60.248},{"text":"charge","start":60.408,"end":60.728},{"text":"a","start":60.948,"end":60.968},{"text":"small","start":61.068,"end":61.428},{"text":"entrance","start":61.608,"end":61.949},{"text":"fee.","start":62.029,"end":62.229}]',N'2026-12-10T17:27:02.780030Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(937,56,14,63.25,66.36,N'dictation/56/shared-96d5cda4-d190-468b-9a2c-060fe1c21ef6.mp3',N'Visitors must pay the fee to enter the parks.',N'[{"text":"Visitors","start":63.421,"end":63.902},{"text":"must","start":63.982,"end":64.142},{"text":"pay","start":64.222,"end":64.403},{"text":"the","start":64.483,"end":64.563},{"text":"fee","start":64.663,"end":64.863},{"text":"to","start":65.023,"end":65.124},{"text":"enter","start":65.324,"end":65.564},{"text":"the","start":65.624,"end":65.704},{"text":"parks.","start":65.764,"end":66.165}]',N'2026-12-10T17:27:02.780820Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(938,56,15,67.03,70.51,N'dictation/56/shared-96d5cda4-d190-468b-9a2c-060fe1c21ef6.mp3',N'Then they can walk among the beautiful old trees.',N'[{"text":"Then","start":67.166,"end":67.366},{"text":"they","start":67.467,"end":67.607},{"text":"can","start":67.667,"end":67.787},{"text":"walk","start":67.947,"end":68.187},{"text":"among","start":68.348,"end":68.608},{"text":"the","start":68.728,"end":68.808},{"text":"beautiful","start":68.908,"end":69.409},{"text":"old","start":69.649,"end":69.769},{"text":"trees.","start":69.89,"end":70.33}]',N'2026-12-10T17:27:02.780820Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(939,56,16,71.17,74.29,N'dictation/56/shared-96d5cda4-d190-468b-9a2c-060fe1c21ef6.mp3',N'They must take care not to damage the trees.',N'[{"text":"They","start":71.291,"end":71.412},{"text":"must","start":71.512,"end":71.732},{"text":"take","start":71.812,"end":72.012},{"text":"care","start":72.112,"end":72.373},{"text":"not","start":72.513,"end":72.753},{"text":"to","start":72.793,"end":72.913},{"text":"damage","start":73.014,"end":73.434},{"text":"the","start":73.554,"end":73.614},{"text":"trees.","start":73.694,"end":74.115}]',N'2026-12-10T17:27:02.780820Z');
INSERT dictation.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES(940,56,17,74.9,77.44,N'dictation/56/shared-96d5cda4-d190-468b-9a2c-060fe1c21ef6.mp3',N'We should all take care of forests.',NULL,N'2026-12-10T17:27:02.781909Z');
SET IDENTITY_INSERT [dictation].[dictation_sentences] OFF;

-- Catalog shadowing.shadowing_sentences: 144 dòng mới có phạm vi; không tài khoản/lịch sử/provider.
SET IDENTITY_INSERT [shadowing].[shadowing_sentences] ON;
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(516,52,0,0,10.6,N'/shadowing/catalog-media/lesson-52/full.mp3',N'Unit 2. Let''s Recycle Hi, Jane.',N'[{"text":"Unit","start":6.36,"end":6.58},{"text":"2.","start":6.66,"end":6.821},{"text":"Let''s","start":7.501,"end":7.721},{"text":"Recycle","start":7.801,"end":8.281},{"text":"Hi,","start":9.922,"end":10.042},{"text":"Jane.","start":10.162,"end":10.422}]',0,N'2026-12-10T16:51:44.626389Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(517,52,1,10.78,14.17,N'/shadowing/catalog-media/lesson-52/full.mp3',N'Have you heard about the new laws to help people recycle?',N'[{"text":"Have","start":10.862,"end":11.002},{"text":"you","start":11.042,"end":11.162},{"text":"heard","start":11.342,"end":11.523},{"text":"about","start":11.583,"end":11.783},{"text":"the","start":11.883,"end":11.983},{"text":"new","start":12.063,"end":12.183},{"text":"laws","start":12.283,"end":12.623},{"text":"to","start":12.723,"end":12.843},{"text":"help","start":12.943,"end":13.083},{"text":"people","start":13.163,"end":13.443},{"text":"recycle?","start":13.523,"end":14.024}]',0,N'2026-12-10T16:51:44.628784Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(518,52,2,14.35,19.37,N'/shadowing/catalog-media/lesson-52/full.mp3',N'I heard about them on the news last night. I don''t think I like them.',N'[{"text":"I","start":14.544,"end":14.564},{"text":"heard","start":14.704,"end":14.904},{"text":"about","start":14.984,"end":15.264},{"text":"them","start":15.324,"end":15.504},{"text":"on","start":15.664,"end":15.744},{"text":"the","start":15.824,"end":15.924},{"text":"news","start":16.004,"end":16.245},{"text":"last","start":16.365,"end":16.605},{"text":"night.","start":16.705,"end":16.965},{"text":"I","start":17.605,"end":17.625},{"text":"don''t","start":17.725,"end":17.945},{"text":"think","start":18.045,"end":18.225},{"text":"I","start":18.425,"end":18.445},{"text":"like","start":18.626,"end":18.826},{"text":"them.","start":18.926,"end":19.126}]',0,N'2026-12-10T16:51:44.630785Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(519,52,3,19.59,27.65,N'/shadowing/catalog-media/lesson-52/full.mp3',N'The government wants to keep the environment clean by recycling paper, metal, and glass instead of throwing these things away.',N'[{"text":"The","start":19.766,"end":19.846},{"text":"government","start":19.966,"end":20.426},{"text":"wants","start":20.526,"end":20.746},{"text":"to","start":20.826,"end":20.927},{"text":"keep","start":21.007,"end":21.167},{"text":"the","start":21.307,"end":21.387},{"text":"environment","start":21.447,"end":22.007},{"text":"clean","start":22.167,"end":22.447},{"text":"by","start":22.907,"end":23.027},{"text":"recycling","start":23.107,"end":23.648},{"text":"paper,","start":23.788,"end":24.188},{"text":"metal,","start":24.448,"end":24.708},{"text":"and","start":24.908,"end":24.988},{"text":"glass","start":25.048,"end":25.428},{"text":"instead","start":25.689,"end":26.009},{"text":"of","start":26.049,"end":26.089},{"text":"throwing","start":26.229,"end":26.569},{"text":"these","start":26.629,"end":26.809},{"text":"things","start":26.889,"end":27.129},{"text":"away.","start":27.229,"end":27.489}]',0,N'2026-12-10T16:51:44.631786Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(520,52,4,27.82,33.36,N'/shadowing/catalog-media/lesson-52/full.mp3',N'But who wants to pay an extra 50 cents each time you buy a cup of coffee?',N'[{"text":"But","start":27.96,"end":28.12},{"text":"who","start":28.2,"end":28.32},{"text":"wants","start":28.46,"end":28.72},{"text":"to","start":28.8,"end":28.88},{"text":"pay","start":28.96,"end":29.16},{"text":"an","start":29.24,"end":29.3},{"text":"extra","start":29.42,"end":29.741},{"text":"50","start":29.901,"end":30.261},{"text":"cents","start":30.481,"end":30.801},{"text":"each","start":31.121,"end":31.281},{"text":"time","start":31.381,"end":31.601},{"text":"you","start":31.681,"end":31.802},{"text":"buy","start":31.902,"end":32.062},{"text":"a","start":32.202,"end":32.222},{"text":"cup","start":32.322,"end":32.482},{"text":"of","start":32.602,"end":32.642},{"text":"coffee?","start":32.742,"end":33.162}]',0,N'2026-12-10T16:51:44.632785Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(521,52,5,33.66,35.23,N'/shadowing/catalog-media/lesson-52/full.mp3',N'That''s a lot of money.',N'[{"text":"That''s","start":33.762,"end":33.982},{"text":"a","start":34.083,"end":34.103},{"text":"lot","start":34.223,"end":34.463},{"text":"of","start":34.523,"end":34.563},{"text":"money.","start":34.683,"end":34.983}]',0,N'2026-12-10T16:51:44.632785Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(522,52,6,35.46,39.92,N'/shadowing/catalog-media/lesson-52/full.mp3',N'50 cents? It''s only 5 cents extra for a paper cup.',N'[{"text":"50","start":35.643,"end":35.983},{"text":"cents?","start":36.123,"end":36.484},{"text":"It''s","start":36.924,"end":37.064},{"text":"only","start":37.224,"end":37.424},{"text":"5","start":37.564,"end":37.864},{"text":"cents","start":37.944,"end":38.204},{"text":"extra","start":38.364,"end":38.745},{"text":"for","start":38.845,"end":38.965},{"text":"a","start":39.025,"end":39.045},{"text":"paper","start":39.125,"end":39.405},{"text":"cup.","start":39.485,"end":39.625}]',0,N'2026-12-10T16:51:44.632785Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(523,52,7,39.977,42.224,N'/shadowing/catalog-media/lesson-52/full.mp3',N'I thought it was 50 cents.',N'[{"text":"I","start":40.205,"end":40.225},{"text":"thought","start":40.365,"end":40.625},{"text":"it","start":40.705,"end":40.745},{"text":"was","start":40.846,"end":40.986},{"text":"50","start":41.146,"end":41.546},{"text":"cents.","start":41.666,"end":41.946}]',0,N'2026-12-10T16:51:44.633785Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(524,52,8,42.236,45.65,N'/shadowing/catalog-media/lesson-52/full.mp3',N'No, it''s only 5 cents. Don''t worry.',N'[{"text":"No,","start":42.446,"end":42.726},{"text":"it''s","start":42.946,"end":43.067},{"text":"only","start":43.227,"end":43.427},{"text":"5","start":43.587,"end":43.887},{"text":"cents.","start":43.987,"end":44.327},{"text":"Don''t","start":44.907,"end":45.087},{"text":"worry.","start":45.147,"end":45.428}]',0,N'2026-12-10T16:51:44.633785Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(525,52,9,45.733,49.009,N'/shadowing/catalog-media/lesson-52/full.mp3',N'And you can get your money back when you return the cup.',N'[{"text":"And","start":45.908,"end":45.988},{"text":"you","start":46.108,"end":46.208},{"text":"can","start":46.288,"end":46.388},{"text":"get","start":46.468,"end":46.588},{"text":"your","start":46.648,"end":46.808},{"text":"money","start":46.888,"end":47.108},{"text":"back","start":47.208,"end":47.448},{"text":"when","start":47.589,"end":47.709},{"text":"you","start":47.749,"end":47.829},{"text":"return","start":47.929,"end":48.289},{"text":"the","start":48.409,"end":48.489},{"text":"cup.","start":48.549,"end":48.789}]',0,N'2026-12-10T16:51:44.633785Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(526,52,10,49.051,53.34,N'/shadowing/catalog-media/lesson-52/full.mp3',N'That''s fair. Well, maybe the government is right after all.',N'[{"text":"That''s","start":49.181,"end":49.462},{"text":"fair.","start":49.582,"end":49.842},{"text":"Well,","start":50.403,"end":50.683},{"text":"maybe","start":50.823,"end":51.124},{"text":"the","start":51.204,"end":51.284},{"text":"government","start":51.404,"end":51.925},{"text":"is","start":52.025,"end":52.085},{"text":"right","start":52.225,"end":52.485},{"text":"after","start":52.646,"end":52.906},{"text":"all.","start":53.106,"end":53.206}]',0,N'2026-12-10T16:51:44.633785Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(527,52,11,53.74,58.02,N'/shadowing/catalog-media/lesson-52/full.mp3',N'I''ll return all the paper coffee cups I use from now on.',N'[{"text":"I''ll","start":53.907,"end":54.067},{"text":"return","start":54.147,"end":54.508},{"text":"all","start":54.828,"end":54.949},{"text":"the","start":55.049,"end":55.129},{"text":"paper","start":55.189,"end":55.529},{"text":"coffee","start":55.649,"end":56.01},{"text":"cups","start":56.09,"end":56.37},{"text":"I","start":56.531,"end":56.551},{"text":"use","start":56.811,"end":56.971},{"text":"from","start":57.071,"end":57.211},{"text":"now","start":57.332,"end":57.512},{"text":"on.","start":57.772,"end":57.832}]',0,N'2026-12-10T16:51:44.633785Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(528,52,12,58.17,63.19,N'/shadowing/catalog-media/lesson-52/full.mp3',N'Good. We all need to recycle. It helps to keep the environment clean.',N'[{"text":"Good.","start":58.373,"end":58.613},{"text":"We","start":59.094,"end":59.174},{"text":"all","start":59.454,"end":59.614},{"text":"need","start":59.735,"end":59.935},{"text":"to","start":60.015,"end":60.135},{"text":"recycle.","start":60.215,"end":60.596},{"text":"It","start":61.176,"end":61.217},{"text":"helps","start":61.277,"end":61.557},{"text":"to","start":61.617,"end":61.697},{"text":"keep","start":61.777,"end":61.957},{"text":"the","start":62.038,"end":62.118},{"text":"environment","start":62.178,"end":62.678},{"text":"clean.","start":62.758,"end":63.019}]',0,N'2026-12-10T16:51:44.633785Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(529,53,0,0,11.08,N'/shadowing/catalog-media/lesson-53/full.mp3',N'Unit 3. Growing Roses',N'[{"text":"Unit","start":8.86,"end":9.08},{"text":"3.","start":9.14,"end":9.32},{"text":"Growing","start":9.941,"end":10.301},{"text":"Roses","start":10.401,"end":10.881}]',0,N'2026-12-10T16:52:15.890573Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(530,53,1,12.36,13.95,N'/shadowing/catalog-media/lesson-53/full.mp3',N'Excuse me, ma''am.',N'[{"text":"Excuse","start":12.762,"end":13.182},{"text":"me,","start":13.282,"end":13.382},{"text":"ma''am.","start":13.482,"end":13.742}]',0,N'2026-12-10T16:52:15.890573Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(531,53,2,14.17,16.88,N'/shadowing/catalog-media/lesson-53/full.mp3',N'I have a problem with my rose bush.',N'[{"text":"I","start":14.343,"end":14.363},{"text":"have","start":14.463,"end":14.683},{"text":"a","start":14.843,"end":14.863},{"text":"problem","start":14.963,"end":15.483},{"text":"with","start":15.643,"end":15.783},{"text":"my","start":15.903,"end":16.003},{"text":"rose","start":16.123,"end":16.403},{"text":"bush.","start":16.463,"end":16.684}]',0,N'2026-12-10T16:52:15.890573Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(532,53,3,17.11,23.49,N'/shadowing/catalog-media/lesson-53/full.mp3',N'It used to produce a lot of pink roses, but now it doesn''t produce any flowers at all.',N'[{"text":"It","start":17.244,"end":17.284},{"text":"used","start":17.504,"end":17.664},{"text":"to","start":17.744,"end":17.844},{"text":"produce","start":17.984,"end":18.324},{"text":"a","start":18.584,"end":18.624},{"text":"lot","start":18.724,"end":18.905},{"text":"of","start":19.005,"end":19.045},{"text":"pink","start":19.185,"end":19.385},{"text":"roses,","start":19.485,"end":19.865},{"text":"but","start":20.405,"end":20.585},{"text":"now","start":20.725,"end":20.925},{"text":"it","start":21.045,"end":21.085},{"text":"doesn''t","start":21.185,"end":21.506},{"text":"produce","start":21.606,"end":21.966},{"text":"any","start":22.126,"end":22.306},{"text":"flowers","start":22.406,"end":22.846},{"text":"at","start":23.006,"end":23.046},{"text":"all.","start":23.186,"end":23.306}]',0,N'2026-12-10T16:52:15.890573Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(533,53,4,23.58,29.67,N'/shadowing/catalog-media/lesson-53/full.mp3',N'I see. That does seem like a problem. Do the leaves on the plant look healthy?',N'[{"text":"I","start":23.787,"end":23.807},{"text":"see.","start":24.047,"end":24.267},{"text":"That","start":24.807,"end":24.987},{"text":"does","start":25.107,"end":25.327},{"text":"seem","start":25.487,"end":25.687},{"text":"like","start":25.827,"end":26.008},{"text":"a","start":26.088,"end":26.128},{"text":"problem.","start":26.188,"end":26.668},{"text":"Do","start":27.228,"end":27.328},{"text":"the","start":27.468,"end":27.548},{"text":"leaves","start":27.648,"end":27.988},{"text":"on","start":28.128,"end":28.188},{"text":"the","start":28.288,"end":28.369},{"text":"plant","start":28.429,"end":28.729},{"text":"look","start":28.849,"end":29.009},{"text":"healthy?","start":29.069,"end":29.469}]',0,N'2026-12-10T16:52:15.891573Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(534,53,5,29.82,36.99,N'/shadowing/catalog-media/lesson-53/full.mp3',N'Not really. The leaves used to be very green. Now most of them have turned brown.',N'[{"text":"Not","start":30.06,"end":30.32},{"text":"really.","start":30.46,"end":30.82},{"text":"The","start":31.541,"end":31.641},{"text":"leaves","start":31.701,"end":32.001},{"text":"used","start":32.321,"end":32.481},{"text":"to","start":32.541,"end":32.661},{"text":"be","start":32.801,"end":32.921},{"text":"very","start":33.161,"end":33.421},{"text":"green.","start":33.501,"end":33.781},{"text":"Now","start":34.402,"end":34.662},{"text":"most","start":34.922,"end":35.162},{"text":"of","start":35.262,"end":35.302},{"text":"them","start":35.382,"end":35.522},{"text":"have","start":35.702,"end":36.022},{"text":"turned","start":36.062,"end":36.323},{"text":"brown.","start":36.443,"end":36.723}]',0,N'2026-12-10T16:52:15.891573Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(535,53,6,37.08,40.98,N'/shadowing/catalog-media/lesson-53/full.mp3',N'Well, I think your rose bush needs some fertilizer.',N'[{"text":"Well,","start":37.283,"end":37.563},{"text":"I","start":37.843,"end":37.863},{"text":"think","start":38.023,"end":38.223},{"text":"your","start":38.303,"end":38.464},{"text":"rose","start":38.564,"end":38.864},{"text":"bush","start":38.964,"end":39.204},{"text":"needs","start":39.344,"end":39.624},{"text":"some","start":39.704,"end":39.864},{"text":"fertilizer.","start":39.984,"end":40.744}]',0,N'2026-12-10T16:52:15.891573Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(536,53,7,41.15,45.25,N'/shadowing/catalog-media/lesson-53/full.mp3',N'OK. What sort of fertilizer do you think I should use?',N'[{"text":"OK.","start":41.305,"end":41.405},{"text":"What","start":42.265,"end":42.425},{"text":"sort","start":42.545,"end":42.745},{"text":"of","start":42.845,"end":42.885},{"text":"fertilizer","start":43.005,"end":43.626},{"text":"do","start":43.846,"end":43.926},{"text":"you","start":44.026,"end":44.106},{"text":"think","start":44.186,"end":44.346},{"text":"I","start":44.486,"end":44.526},{"text":"should","start":44.606,"end":44.786},{"text":"use?","start":44.926,"end":45.086}]',0,N'2026-12-10T16:52:15.891573Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(537,53,8,45.46,51.83,N'/shadowing/catalog-media/lesson-53/full.mp3',N'This liquid fertilizer is very good. It will help make your rose leaves green again.',N'[{"text":"This","start":45.627,"end":45.767},{"text":"liquid","start":45.987,"end":46.367},{"text":"fertilizer","start":46.467,"end":47.207},{"text":"is","start":47.347,"end":47.407},{"text":"very","start":47.547,"end":47.848},{"text":"good.","start":47.948,"end":48.228},{"text":"It","start":48.908,"end":48.968},{"text":"will","start":49.048,"end":49.248},{"text":"help","start":49.308,"end":49.508},{"text":"make","start":49.668,"end":49.888},{"text":"your","start":49.928,"end":50.089},{"text":"rose","start":50.189,"end":50.469},{"text":"leaves","start":50.589,"end":50.889},{"text":"green","start":50.989,"end":51.269},{"text":"again.","start":51.349,"end":51.609}]',0,N'2026-12-10T16:52:15.891573Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(538,53,9,52.24,59.09,N'/shadowing/catalog-media/lesson-53/full.mp3',N'Then the plant should produce roses quite soon. The fertilizer costs about $10.',N'[{"text":"Then","start":52.401,"end":52.581},{"text":"the","start":52.682,"end":52.762},{"text":"plant","start":52.842,"end":53.142},{"text":"should","start":53.262,"end":53.502},{"text":"produce","start":53.582,"end":53.963},{"text":"roses","start":54.083,"end":54.523},{"text":"quite","start":54.664,"end":54.924},{"text":"soon.","start":55.044,"end":55.304},{"text":"The","start":55.945,"end":56.065},{"text":"fertilizer","start":56.165,"end":56.966},{"text":"costs","start":57.106,"end":57.487},{"text":"about","start":57.607,"end":57.887},{"text":"$10.","start":58.007,"end":58.828}]',0,N'2026-12-10T16:52:15.891573Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(539,53,10,59.3,62.67,N'/shadowing/catalog-media/lesson-53/full.mp3',N'How long will it take for my rose bush to recover?',N'[{"text":"How","start":59.469,"end":59.609},{"text":"long","start":59.709,"end":59.969},{"text":"will","start":60.089,"end":60.249},{"text":"it","start":60.329,"end":60.39},{"text":"take","start":60.47,"end":60.71},{"text":"for","start":60.85,"end":61.03},{"text":"my","start":61.13,"end":61.27},{"text":"rose","start":61.371,"end":61.591},{"text":"bush","start":61.651,"end":61.851},{"text":"to","start":61.931,"end":62.031},{"text":"recover?","start":62.111,"end":62.512}]',0,N'2026-12-10T16:52:15.891573Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(540,53,11,62.77,64.8,N'/shadowing/catalog-media/lesson-53/full.mp3',N'About two weeks, I think.',N'[{"text":"About","start":62.952,"end":63.252},{"text":"two","start":63.373,"end":63.553},{"text":"weeks,","start":63.713,"end":64.033},{"text":"I","start":64.193,"end":64.213},{"text":"think.","start":64.334,"end":64.554}]',0,N'2026-12-10T16:52:15.891573Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(541,53,12,64.883,68.986,N'/shadowing/catalog-media/lesson-53/full.mp3',N'Great! I''ll take it. Thank you so much for your help.',N'[{"text":"Great!","start":65.014,"end":65.375},{"text":"I''ll","start":65.975,"end":66.155},{"text":"take","start":66.216,"end":66.436},{"text":"it.","start":66.536,"end":66.576},{"text":"Thank","start":67.096,"end":67.257},{"text":"you","start":67.337,"end":67.437},{"text":"so","start":67.637,"end":67.757},{"text":"much","start":67.917,"end":68.117},{"text":"for","start":68.238,"end":68.358},{"text":"your","start":68.418,"end":68.558},{"text":"help.","start":68.618,"end":68.798}]',0,N'2026-12-10T16:52:15.891573Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(542,53,13,69.024,70.1,N'/shadowing/catalog-media/lesson-53/full.mp3',N'You''re welcome.',N'[{"text":"You''re","start":69.119,"end":69.359},{"text":"welcome.","start":69.419,"end":69.939}]',0,N'2026-12-10T16:52:15.891573Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(543,54,0,0,14.73,N'/shadowing/catalog-media/lesson-54/full.mp3',N'Unit 4. Birdwatching I want to go birdwatching tomorrow.',N'[{"text":"Unit","start":8.74,"end":8.94},{"text":"4.","start":9.04,"end":9.221},{"text":"Birdwatching","start":9.821,"end":10.561},{"text":"I","start":12.362,"end":12.382},{"text":"want","start":12.522,"end":12.722},{"text":"to","start":12.782,"end":12.862},{"text":"go","start":12.922,"end":13.022},{"text":"birdwatching","start":13.202,"end":13.923},{"text":"tomorrow.","start":14.003,"end":14.523}]',0,N'2026-12-10T16:52:43.535261Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(544,54,1,15.12,17.7,N'/shadowing/catalog-media/lesson-54/full.mp3',N'Do you know a good area for birds?',N'[{"text":"Do","start":15.203,"end":15.303},{"text":"you","start":15.383,"end":15.503},{"text":"know","start":15.623,"end":15.783},{"text":"a","start":15.883,"end":15.903},{"text":"good","start":16.004,"end":16.224},{"text":"area","start":16.404,"end":16.704},{"text":"for","start":16.804,"end":16.924},{"text":"birds?","start":17.024,"end":17.484}]',0,N'2026-12-10T16:52:43.536262Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(545,54,2,18.44,20.83,N'/shadowing/catalog-media/lesson-54/full.mp3',N'There is a quiet park near here.',N'[{"text":"There","start":18.525,"end":18.765},{"text":"is","start":18.785,"end":18.885},{"text":"a","start":18.965,"end":18.985},{"text":"quiet","start":19.205,"end":19.585},{"text":"park","start":19.745,"end":19.985},{"text":"near","start":20.165,"end":20.345},{"text":"here.","start":20.485,"end":20.706}]',0,N'2026-12-10T16:52:43.536262Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(546,54,3,21.12,24.41,N'/shadowing/catalog-media/lesson-54/full.mp3',N'There are always many beautiful birds there.',N'[{"text":"There","start":21.206,"end":21.386},{"text":"are","start":21.486,"end":21.566},{"text":"always","start":21.806,"end":22.166},{"text":"many","start":22.366,"end":22.606},{"text":"beautiful","start":22.766,"end":23.347},{"text":"birds","start":23.507,"end":23.847},{"text":"there.","start":23.967,"end":24.247}]',0,N'2026-12-10T16:52:43.539954Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(547,54,4,24.92,28.93,N'/shadowing/catalog-media/lesson-54/full.mp3',N'Will I be able to see different types of birds in this area?',N'[{"text":"Will","start":25.047,"end":25.268},{"text":"I","start":25.408,"end":25.428},{"text":"be","start":25.568,"end":25.688},{"text":"able","start":25.828,"end":26.028},{"text":"to","start":26.088,"end":26.188},{"text":"see","start":26.248,"end":26.388},{"text":"different","start":26.528,"end":26.888},{"text":"types","start":26.948,"end":27.208},{"text":"of","start":27.308,"end":27.348},{"text":"birds","start":27.468,"end":27.829},{"text":"in","start":27.909,"end":27.949},{"text":"this","start":28.049,"end":28.209},{"text":"area?","start":28.369,"end":28.689}]',0,N'2026-12-10T16:52:43.539954Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(548,54,5,29.36,31.06,N'/shadowing/catalog-media/lesson-54/full.mp3',N'Yes, I think so.',N'[{"text":"Yes,","start":29.54,"end":29.8},{"text":"I","start":30.24,"end":30.26},{"text":"think","start":30.38,"end":30.58},{"text":"so.","start":30.72,"end":30.86}]',0,N'2026-12-10T16:52:43.539954Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(549,54,6,31.39,37.07,N'/shadowing/catalog-media/lesson-54/full.mp3',N'If you use binoculars, you can see the birds even if they are far away.',N'[{"text":"If","start":31.561,"end":31.601},{"text":"you","start":31.701,"end":31.801},{"text":"use","start":32.021,"end":32.181},{"text":"binoculars,","start":32.261,"end":33.101},{"text":"you","start":33.622,"end":33.742},{"text":"can","start":33.842,"end":34.002},{"text":"see","start":34.202,"end":34.362},{"text":"the","start":34.462,"end":34.562},{"text":"birds","start":34.642,"end":35.002},{"text":"even","start":35.442,"end":35.662},{"text":"if","start":35.743,"end":35.783},{"text":"they","start":35.883,"end":36.003},{"text":"are","start":36.043,"end":36.143},{"text":"far","start":36.223,"end":36.423},{"text":"away.","start":36.543,"end":36.843}]',0,N'2026-12-10T16:52:43.539954Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(550,54,7,37.56,38.37,N'/shadowing/catalog-media/lesson-54/full.mp3',N'Great!',N'[{"text":"Great!","start":37.663,"end":38.084}]',0,N'2026-12-10T16:52:43.539954Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(551,54,8,38.78,42.66,N'/shadowing/catalog-media/lesson-54/full.mp3',N'I have a book about all the different types of birds.',N'[{"text":"I","start":39.044,"end":39.064},{"text":"have","start":39.184,"end":39.364},{"text":"a","start":39.424,"end":39.444},{"text":"book","start":39.604,"end":39.864},{"text":"about","start":40.164,"end":40.405},{"text":"all","start":40.685,"end":40.805},{"text":"the","start":40.885,"end":40.965},{"text":"different","start":41.045,"end":41.385},{"text":"types","start":41.465,"end":41.765},{"text":"of","start":41.845,"end":41.885},{"text":"birds.","start":41.985,"end":42.445}]',0,N'2026-12-10T16:52:43.539954Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(552,54,9,43.16,46.67,N'/shadowing/catalog-media/lesson-54/full.mp3',N'It seems as if you really like birdwatching.',N'[{"text":"It","start":43.346,"end":43.386},{"text":"seems","start":43.606,"end":43.926},{"text":"as","start":44.106,"end":44.166},{"text":"if","start":44.326,"end":44.366},{"text":"you","start":44.506,"end":44.626},{"text":"really","start":44.826,"end":45.187},{"text":"like","start":45.307,"end":45.547},{"text":"birdwatching.","start":45.687,"end":46.507}]',0,N'2026-12-10T16:52:43.539954Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(553,54,10,47.02,48.38,N'/shadowing/catalog-media/lesson-54/full.mp3',N'Yes, I do.',N'[{"text":"Yes,","start":47.187,"end":47.528},{"text":"I","start":47.708,"end":47.748},{"text":"do.","start":47.868,"end":48.068}]',0,N'2026-12-10T16:52:43.539954Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(554,54,11,48.92,51.37,N'/shadowing/catalog-media/lesson-54/full.mp3',N'Would you like to come with me tomorrow?',N'[{"text":"Would","start":49.028,"end":49.208},{"text":"you","start":49.248,"end":49.368},{"text":"like","start":49.488,"end":49.648},{"text":"to","start":49.728,"end":49.809},{"text":"come","start":49.949,"end":50.149},{"text":"with","start":50.189,"end":50.309},{"text":"me","start":50.409,"end":50.489},{"text":"tomorrow?","start":50.589,"end":51.149}]',0,N'2026-12-10T16:52:43.539954Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(555,54,12,51.78,53.06,N'/shadowing/catalog-media/lesson-54/full.mp3',N'No, thank you.',N'[{"text":"No,","start":52.0,"end":52.14},{"text":"thank","start":52.32,"end":52.54},{"text":"you.","start":52.64,"end":52.9}]',0,N'2026-12-10T16:52:43.539954Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(556,54,13,53.28,55.82,N'/shadowing/catalog-media/lesson-54/full.mp3',N'I think birdwatching is boring.',N'[{"text":"I","start":53.481,"end":53.501},{"text":"think","start":53.661,"end":53.841},{"text":"birdwatching","start":54.001,"end":54.841},{"text":"is","start":54.941,"end":54.981},{"text":"boring.","start":55.182,"end":55.582}]',0,N'2026-12-10T16:52:43.539954Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(557,54,14,56.27,57.74,N'/shadowing/catalog-media/lesson-54/full.mp3',N'That''s not true.',N'[{"text":"That''s","start":56.502,"end":56.782},{"text":"not","start":56.862,"end":57.042},{"text":"true.","start":57.162,"end":57.483}]',0,N'2026-12-10T16:52:43.539954Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(558,54,15,57.99,60.2,N'/shadowing/catalog-media/lesson-54/full.mp3',N'Birds are very interesting.',N'[{"text":"Birds","start":58.223,"end":58.543},{"text":"are","start":58.623,"end":58.683},{"text":"very","start":58.823,"end":59.183},{"text":"interesting.","start":59.384,"end":59.984}]',0,N'2026-12-10T16:52:43.539954Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(559,54,16,60.71,63.1,N'/shadowing/catalog-media/lesson-54/full.mp3',N'Some birds have colorful feathers.',N'[{"text":"Some","start":60.904,"end":61.184},{"text":"birds","start":61.244,"end":61.525},{"text":"have","start":61.585,"end":61.745},{"text":"colorful","start":61.865,"end":62.325},{"text":"feathers.","start":62.445,"end":62.925}]',0,N'2026-12-10T16:52:43.539954Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(560,54,17,63.62,66.01,N'/shadowing/catalog-media/lesson-54/full.mp3',N'Some birds sing beautiful songs.',N'[{"text":"Some","start":63.826,"end":64.086},{"text":"birds","start":64.126,"end":64.386},{"text":"sing","start":64.426,"end":64.586},{"text":"beautiful","start":64.686,"end":65.166},{"text":"songs.","start":65.286,"end":65.827}]',0,N'2026-12-10T16:52:43.539954Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(561,54,18,66.7,70.47,N'/shadowing/catalog-media/lesson-54/full.mp3',N'Some birds make special nests to lay eggs in.',N'[{"text":"Some","start":66.887,"end":67.127},{"text":"birds","start":67.207,"end":67.467},{"text":"make","start":67.527,"end":67.687},{"text":"special","start":67.767,"end":68.168},{"text":"nests","start":68.288,"end":68.728},{"text":"to","start":69.108,"end":69.228},{"text":"lay","start":69.288,"end":69.468},{"text":"eggs","start":69.728,"end":69.948},{"text":"in.","start":70.129,"end":70.209}]',0,N'2026-12-10T16:52:43.539954Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(562,54,19,70.94,75.78,N'/shadowing/catalog-media/lesson-54/full.mp3',N'Really? Maybe I will go birdwatching one day after all.',N'[{"text":"Really?","start":71.165,"end":71.586},{"text":"Maybe","start":72.268,"end":72.629},{"text":"I","start":72.749,"end":72.769},{"text":"will","start":72.95,"end":73.231},{"text":"go","start":73.311,"end":73.431},{"text":"birdwatching","start":73.552,"end":74.294},{"text":"one","start":74.494,"end":74.615},{"text":"day","start":74.675,"end":74.855},{"text":"after","start":75.016,"end":75.257},{"text":"all.","start":75.477,"end":75.678}]',0,N'2026-12-10T16:52:43.539954Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(563,55,0,0,9.76,N'/shadowing/catalog-media/lesson-55/full.mp3',N'Unit 5. Trees in the Forest',N'[{"text":"Unit","start":7.16,"end":7.34},{"text":"5.","start":7.421,"end":7.781},{"text":"Trees","start":8.221,"end":8.621},{"text":"in","start":8.861,"end":8.901},{"text":"the","start":8.961,"end":9.041},{"text":"Forest","start":9.121,"end":9.522}]',0,N'2026-12-10T16:53:12.278683Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(564,55,1,11.02,14.21,N'/shadowing/catalog-media/lesson-55/full.mp3',N'There are many forests in North America.',N'[{"text":"There","start":11.502,"end":11.703},{"text":"are","start":11.823,"end":11.903},{"text":"many","start":12.003,"end":12.223},{"text":"forests","start":12.383,"end":12.863},{"text":"in","start":13.023,"end":13.063},{"text":"North","start":13.143,"end":13.383},{"text":"America.","start":13.463,"end":13.984}]',0,N'2026-12-10T16:53:12.279682Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(565,55,2,14.74,17.32,N'/shadowing/catalog-media/lesson-55/full.mp3',N'There are many trees in these forests.',N'[{"text":"There","start":14.824,"end":15.004},{"text":"are","start":15.084,"end":15.164},{"text":"many","start":15.244,"end":15.444},{"text":"trees","start":15.584,"end":15.945},{"text":"in","start":16.145,"end":16.185},{"text":"these","start":16.265,"end":16.445},{"text":"forests.","start":16.545,"end":17.145}]',0,N'2026-12-10T16:53:12.280682Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(566,55,3,18.02,21.8,N'/shadowing/catalog-media/lesson-55/full.mp3',N'Some of these trees are more than 200 feet tall.',N'[{"text":"Some","start":18.226,"end":18.446},{"text":"of","start":18.486,"end":18.546},{"text":"these","start":18.626,"end":18.806},{"text":"trees","start":18.946,"end":19.266},{"text":"are","start":19.546,"end":19.626},{"text":"more","start":19.666,"end":19.826},{"text":"than","start":19.866,"end":19.986},{"text":"200","start":20.146,"end":20.867},{"text":"feet","start":20.987,"end":21.207},{"text":"tall.","start":21.287,"end":21.647}]',0,N'2026-12-10T16:53:12.280682Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(567,55,4,22.47,25.26,N'/shadowing/catalog-media/lesson-55/full.mp3',N'Some are over 500 years old.',N'[{"text":"Some","start":22.708,"end":22.968},{"text":"are","start":23.048,"end":23.148},{"text":"over","start":23.288,"end":23.448},{"text":"500","start":23.628,"end":24.328},{"text":"years","start":24.408,"end":24.669},{"text":"old.","start":24.889,"end":25.049}]',0,N'2026-12-10T16:53:12.280682Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(568,55,5,26.18,29.24,N'/shadowing/catalog-media/lesson-55/full.mp3',N'Several kinds of trees grow in these forests.',N'[{"text":"Several","start":26.36,"end":26.72},{"text":"kinds","start":26.8,"end":27.08},{"text":"of","start":27.16,"end":27.2},{"text":"trees","start":27.32,"end":27.641},{"text":"grow","start":27.761,"end":28.021},{"text":"in","start":28.101,"end":28.161},{"text":"these","start":28.221,"end":28.381},{"text":"forests.","start":28.481,"end":29.081}]',0,N'2026-12-10T16:53:12.280682Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(569,55,6,29.6,32.61,N'/shadowing/catalog-media/lesson-55/full.mp3',N'Fir, cedar, and pine are three.',N'[{"text":"Fir,","start":29.682,"end":29.942},{"text":"cedar,","start":30.422,"end":30.782},{"text":"and","start":31.183,"end":31.283},{"text":"pine","start":31.383,"end":31.743},{"text":"are","start":31.923,"end":32.003},{"text":"three.","start":32.083,"end":32.383}]',0,N'2026-12-10T16:53:12.280682Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(570,55,7,33.9,36.56,N'/shadowing/catalog-media/lesson-55/full.mp3',N'These trees grow in different areas.',N'[{"text":"These","start":34.205,"end":34.425},{"text":"trees","start":34.565,"end":34.885},{"text":"grow","start":34.985,"end":35.225},{"text":"in","start":35.325,"end":35.365},{"text":"different","start":35.465,"end":35.805},{"text":"areas.","start":35.946,"end":36.386}]',0,N'2026-12-10T16:53:12.280682Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(571,55,8,37.14,38.92,N'/shadowing/catalog-media/lesson-55/full.mp3',N'Some grow in forests.',N'[{"text":"Some","start":37.326,"end":37.586},{"text":"grow","start":37.687,"end":37.887},{"text":"in","start":37.987,"end":38.027},{"text":"forests.","start":38.147,"end":38.767}]',0,N'2026-12-10T16:53:12.280682Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(572,55,9,39.35,41.28,N'/shadowing/catalog-media/lesson-55/full.mp3',N'Some grow on the mountains.',N'[{"text":"Some","start":39.528,"end":39.748},{"text":"grow","start":39.828,"end":40.068},{"text":"on","start":40.268,"end":40.308},{"text":"the","start":40.368,"end":40.428},{"text":"mountains.","start":40.508,"end":41.089}]',0,N'2026-12-10T16:53:12.281681Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(573,55,10,42.17,48.4,N'/shadowing/catalog-media/lesson-55/full.mp3',N'People who lived in this place long ago used these trees to make things out of wood.',N'[{"text":"People","start":42.259,"end":42.579},{"text":"who","start":42.639,"end":42.739},{"text":"lived","start":42.879,"end":43.14},{"text":"in","start":43.2,"end":43.24},{"text":"this","start":43.32,"end":43.48},{"text":"place","start":43.62,"end":43.96},{"text":"long","start":44.1,"end":44.36},{"text":"ago","start":44.46,"end":44.72},{"text":"used","start":45.541,"end":45.701},{"text":"these","start":45.781,"end":46.021},{"text":"trees","start":46.161,"end":46.521},{"text":"to","start":46.621,"end":46.721},{"text":"make","start":46.821,"end":47.021},{"text":"things","start":47.122,"end":47.382},{"text":"out","start":47.602,"end":47.682},{"text":"of","start":47.762,"end":47.802},{"text":"wood.","start":47.922,"end":48.222}]',0,N'2026-12-10T16:53:12.281681Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(574,55,11,49.64,53.42,N'/shadowing/catalog-media/lesson-55/full.mp3',N'Many of these trees are now in special areas.',N'[{"text":"Many","start":50.103,"end":50.383},{"text":"of","start":50.463,"end":50.503},{"text":"these","start":50.603,"end":50.823},{"text":"trees","start":50.943,"end":51.263},{"text":"are","start":51.484,"end":51.564},{"text":"now","start":51.664,"end":51.904},{"text":"in","start":52.024,"end":52.064},{"text":"special","start":52.164,"end":52.584},{"text":"areas.","start":52.744,"end":53.244}]',0,N'2026-12-10T16:53:12.281681Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(575,55,12,54.29,58.52,N'/shadowing/catalog-media/lesson-55/full.mp3',N'These areas are called forest reserves or national parks.',N'[{"text":"These","start":54.425,"end":54.685},{"text":"areas","start":54.845,"end":55.225},{"text":"are","start":55.405,"end":55.506},{"text":"called","start":55.566,"end":55.806},{"text":"forest","start":55.906,"end":56.246},{"text":"reserves","start":56.326,"end":56.866},{"text":"or","start":57.206,"end":57.286},{"text":"national","start":57.406,"end":57.847},{"text":"parks.","start":57.927,"end":58.327}]',0,N'2026-12-10T16:53:12.281681Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(576,55,13,59.36,62.43,N'/shadowing/catalog-media/lesson-55/full.mp3',N'Some parks charge a small entrance fee.',N'[{"text":"Some","start":59.547,"end":59.788},{"text":"parks","start":59.868,"end":60.248},{"text":"charge","start":60.408,"end":60.728},{"text":"a","start":60.948,"end":60.968},{"text":"small","start":61.068,"end":61.428},{"text":"entrance","start":61.608,"end":61.949},{"text":"fee.","start":62.029,"end":62.229}]',0,N'2026-12-10T16:53:12.281681Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(577,55,14,63.25,66.36,N'/shadowing/catalog-media/lesson-55/full.mp3',N'Visitors must pay the fee to enter the parks.',N'[{"text":"Visitors","start":63.421,"end":63.902},{"text":"must","start":63.982,"end":64.142},{"text":"pay","start":64.222,"end":64.403},{"text":"the","start":64.483,"end":64.563},{"text":"fee","start":64.663,"end":64.863},{"text":"to","start":65.023,"end":65.124},{"text":"enter","start":65.324,"end":65.564},{"text":"the","start":65.624,"end":65.704},{"text":"parks.","start":65.764,"end":66.165}]',0,N'2026-12-10T16:53:12.281681Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(578,55,15,67.03,70.51,N'/shadowing/catalog-media/lesson-55/full.mp3',N'Then they can walk among the beautiful old trees.',N'[{"text":"Then","start":67.166,"end":67.366},{"text":"they","start":67.467,"end":67.607},{"text":"can","start":67.667,"end":67.787},{"text":"walk","start":67.947,"end":68.187},{"text":"among","start":68.348,"end":68.608},{"text":"the","start":68.728,"end":68.808},{"text":"beautiful","start":68.908,"end":69.409},{"text":"old","start":69.649,"end":69.769},{"text":"trees.","start":69.89,"end":70.33}]',0,N'2026-12-10T16:53:12.281681Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(579,55,16,71.17,74.29,N'/shadowing/catalog-media/lesson-55/full.mp3',N'They must take care not to damage the trees.',N'[{"text":"They","start":71.291,"end":71.412},{"text":"must","start":71.512,"end":71.732},{"text":"take","start":71.812,"end":72.012},{"text":"care","start":72.112,"end":72.373},{"text":"not","start":72.513,"end":72.753},{"text":"to","start":72.793,"end":72.913},{"text":"damage","start":73.014,"end":73.434},{"text":"the","start":73.554,"end":73.614},{"text":"trees.","start":73.694,"end":74.115}]',0,N'2026-12-10T16:53:12.281681Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(581,56,0,0,12.79,N'/shadowing/catalog-media/lesson-56/full.mp3',N'An Easy Way to Shop Hey, Steve!',N'[{"text":"An","start":8.56,"end":8.6},{"text":"Easy","start":8.8,"end":9.061},{"text":"Way","start":9.161,"end":9.341},{"text":"to","start":9.461,"end":9.581},{"text":"Shop","start":9.661,"end":9.881},{"text":"Hey,","start":11.782,"end":12.162},{"text":"Steve!","start":12.222,"end":12.642}]',0,N'2026-12-10T16:53:38.618755Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(582,56,1,12.91,15.32,N'/shadowing/catalog-media/lesson-56/full.mp3',N'Look at my new MP3 player!',N'[{"text":"Look","start":13.062,"end":13.242},{"text":"at","start":13.362,"end":13.402},{"text":"my","start":13.502,"end":13.602},{"text":"new","start":13.742,"end":13.883},{"text":"player!","start":13.963,"end":14.523}]',0,N'2026-12-10T16:53:38.618755Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(583,56,2,15.54,19.23,N'/shadowing/catalog-media/lesson-56/full.mp3',N'Wow! It looks cool! Where did you buy it?',N'[{"text":"Wow!","start":15.763,"end":16.123},{"text":"It","start":16.444,"end":16.484},{"text":"looks","start":16.544,"end":16.784},{"text":"cool!","start":16.944,"end":17.304},{"text":"Where","start":17.884,"end":18.084},{"text":"did","start":18.144,"end":18.264},{"text":"you","start":18.304,"end":18.404},{"text":"buy","start":18.504,"end":18.744},{"text":"it?","start":18.945,"end":19.005}]',0,N'2026-12-10T16:53:38.619755Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(584,56,3,19.6,23.17,N'/shadowing/catalog-media/lesson-56/full.mp3',N'I bought it online at an electronics website.',N'[{"text":"I","start":19.765,"end":19.785},{"text":"bought","start":19.965,"end":20.225},{"text":"it","start":20.325,"end":20.365},{"text":"online","start":20.605,"end":21.125},{"text":"at","start":21.386,"end":21.446},{"text":"an","start":21.526,"end":21.586},{"text":"electronics","start":21.666,"end":22.386},{"text":"website.","start":22.466,"end":23.006}]',0,N'2026-12-10T16:53:38.619755Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(585,56,4,23.71,29.57,N'/shadowing/catalog-media/lesson-56/full.mp3',N'I''m not very good at using a computer. Is it hard to buy things online?',N'[{"text":"I''m","start":23.967,"end":24.087},{"text":"not","start":24.187,"end":24.347},{"text":"very","start":24.467,"end":24.727},{"text":"good","start":24.887,"end":25.087},{"text":"at","start":25.147,"end":25.187},{"text":"using","start":25.427,"end":25.687},{"text":"a","start":25.787,"end":25.807},{"text":"computer.","start":25.867,"end":26.488},{"text":"Is","start":27.248,"end":27.328},{"text":"it","start":27.448,"end":27.488},{"text":"hard","start":27.648,"end":27.888},{"text":"to","start":27.968,"end":28.068},{"text":"buy","start":28.148,"end":28.328},{"text":"things","start":28.468,"end":28.729},{"text":"online?","start":28.869,"end":29.389}]',0,N'2026-12-10T16:53:38.619755Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(586,56,5,30.29,37.55,N'/shadowing/catalog-media/lesson-56/full.mp3',N'It''s really easy. All you do is go to the website and choose the item you want to look at.',N'[{"text":"It''s","start":30.459,"end":30.619},{"text":"really","start":30.78,"end":31.16},{"text":"easy.","start":31.4,"end":31.7},{"text":"All","start":32.48,"end":32.6},{"text":"you","start":32.66,"end":32.781},{"text":"do","start":32.961,"end":33.141},{"text":"is","start":33.301,"end":33.421},{"text":"go","start":33.561,"end":33.701},{"text":"to","start":33.821,"end":33.921},{"text":"the","start":34.001,"end":34.081},{"text":"website","start":34.161,"end":34.742},{"text":"and","start":35.142,"end":35.222},{"text":"choose","start":35.322,"end":35.622},{"text":"the","start":35.682,"end":35.782},{"text":"item","start":35.962,"end":36.162},{"text":"you","start":36.242,"end":36.342},{"text":"want","start":36.462,"end":36.663},{"text":"to","start":36.723,"end":36.843},{"text":"look","start":36.903,"end":37.083},{"text":"at.","start":37.323,"end":37.383}]',0,N'2026-12-10T16:53:38.619755Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(587,56,6,37.94,41.59,N'/shadowing/catalog-media/lesson-56/full.mp3',N'There are so many items to choose from on the website.',N'[{"text":"There","start":38.023,"end":38.183},{"text":"are","start":38.263,"end":38.343},{"text":"so","start":38.543,"end":38.704},{"text":"many","start":38.844,"end":39.044},{"text":"items","start":39.304,"end":39.604},{"text":"to","start":39.684,"end":39.784},{"text":"choose","start":39.904,"end":40.224},{"text":"from","start":40.324,"end":40.504},{"text":"on","start":40.645,"end":40.705},{"text":"the","start":40.785,"end":40.865},{"text":"website.","start":40.925,"end":41.485}]',0,N'2026-12-10T16:53:38.619755Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(588,56,7,42.15,46.98,N'/shadowing/catalog-media/lesson-56/full.mp3',N'After you choose what you want to buy, you click on the checkout button.',N'[{"text":"After","start":42.345,"end":42.585},{"text":"you","start":42.646,"end":42.766},{"text":"choose","start":42.906,"end":43.226},{"text":"what","start":43.306,"end":43.426},{"text":"you","start":43.526,"end":43.606},{"text":"want","start":43.706,"end":43.906},{"text":"to","start":43.966,"end":44.046},{"text":"buy,","start":44.126,"end":44.366},{"text":"you","start":44.927,"end":45.027},{"text":"click","start":45.187,"end":45.407},{"text":"on","start":45.567,"end":45.607},{"text":"the","start":45.707,"end":45.787},{"text":"checkout","start":45.907,"end":46.347},{"text":"button.","start":46.467,"end":46.788}]',0,N'2026-12-10T16:53:38.619755Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(589,56,8,47.87,49.77,N'/shadowing/catalog-media/lesson-56/full.mp3',N'That does seem easy.',N'[{"text":"That","start":48.028,"end":48.228},{"text":"does","start":48.388,"end":48.689},{"text":"seem","start":48.789,"end":49.029},{"text":"easy.","start":49.189,"end":49.529}]',0,N'2026-12-10T16:53:38.619755Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(590,56,9,50.08,55.08,N'/shadowing/catalog-media/lesson-56/full.mp3',N'Yes, it is. It only takes about a week for your item to come.',N'[{"text":"Yes,","start":50.24,"end":50.501},{"text":"it","start":50.701,"end":50.741},{"text":"is.","start":50.921,"end":51.001},{"text":"It","start":51.702,"end":51.762},{"text":"only","start":51.902,"end":52.122},{"text":"takes","start":52.282,"end":52.563},{"text":"about","start":52.703,"end":53.023},{"text":"a","start":53.063,"end":53.083},{"text":"week","start":53.243,"end":53.424},{"text":"for","start":53.644,"end":53.764},{"text":"your","start":53.824,"end":53.964},{"text":"item","start":54.124,"end":54.325},{"text":"to","start":54.425,"end":54.485},{"text":"come.","start":54.605,"end":54.885}]',0,N'2026-12-10T16:53:38.619755Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(591,56,10,55.39,60.65,N'/shadowing/catalog-media/lesson-56/full.mp3',N'Of course, if you are in a hurry, you can pay more to get it sent faster.',N'[{"text":"Of","start":55.546,"end":55.586},{"text":"course,","start":55.666,"end":55.946},{"text":"if","start":56.467,"end":56.507},{"text":"you","start":56.587,"end":56.687},{"text":"are","start":56.807,"end":56.907},{"text":"in","start":57.007,"end":57.047},{"text":"a","start":57.128,"end":57.148},{"text":"hurry,","start":57.248,"end":57.528},{"text":"you","start":57.968,"end":58.089},{"text":"can","start":58.149,"end":58.289},{"text":"pay","start":58.389,"end":58.569},{"text":"more","start":58.709,"end":59.03},{"text":"to","start":59.17,"end":59.25},{"text":"get","start":59.31,"end":59.45},{"text":"it","start":59.51,"end":59.55},{"text":"sent","start":59.69,"end":59.89},{"text":"faster.","start":59.991,"end":60.291}]',0,N'2026-12-10T16:53:38.619755Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(592,56,11,61.31,64.12,N'/shadowing/catalog-media/lesson-56/full.mp3',N'Do you pay for the item when it comes?',N'[{"text":"Do","start":61.492,"end":61.592},{"text":"you","start":61.672,"end":61.772},{"text":"pay","start":61.892,"end":62.093},{"text":"for","start":62.213,"end":62.333},{"text":"the","start":62.433,"end":62.513},{"text":"item","start":62.733,"end":62.954},{"text":"when","start":63.034,"end":63.174},{"text":"it","start":63.254,"end":63.294},{"text":"comes?","start":63.454,"end":63.875}]',0,N'2026-12-10T16:53:38.619755Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(593,56,12,64.38,68.49,N'/shadowing/catalog-media/lesson-56/full.mp3',N'No, you have to pay for it online with a credit card.',N'[{"text":"No,","start":64.615,"end":64.796},{"text":"you","start":65.256,"end":65.356},{"text":"have","start":65.476,"end":65.656},{"text":"to","start":65.736,"end":65.797},{"text":"pay","start":65.957,"end":66.197},{"text":"for","start":66.297,"end":66.437},{"text":"it","start":66.537,"end":66.577},{"text":"online","start":66.818,"end":67.298},{"text":"with","start":67.378,"end":67.518},{"text":"a","start":67.558,"end":67.578},{"text":"credit","start":67.679,"end":67.959},{"text":"card.","start":68.059,"end":68.279}]',0,N'2026-12-10T16:53:38.619755Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(594,57,0,0,13.706,N'/shadowing/catalog-media/lesson-57/full.mp3',N'Cell Phone Messages I need to check my messages.',N'[{"text":"Cell","start":8.5,"end":8.72},{"text":"Phone","start":8.821,"end":9.061},{"text":"Messages","start":9.141,"end":9.641},{"text":"I","start":11.562,"end":11.582},{"text":"need","start":11.722,"end":11.942},{"text":"to","start":12.042,"end":12.142},{"text":"check","start":12.262,"end":12.482},{"text":"my","start":12.602,"end":12.722},{"text":"messages.","start":12.842,"end":13.423}]',0,N'2026-12-10T16:54:04.051995Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(595,57,1,13.754,18.14,N'/shadowing/catalog-media/lesson-57/full.mp3',N'How are you going to do that? We are in the middle of the freeway.',N'[{"text":"How","start":13.843,"end":14.043},{"text":"are","start":14.243,"end":14.323},{"text":"you","start":14.383,"end":14.463},{"text":"going","start":14.563,"end":14.843},{"text":"to","start":14.903,"end":15.003},{"text":"do","start":15.144,"end":15.264},{"text":"that?","start":15.384,"end":15.584},{"text":"We","start":16.084,"end":16.184},{"text":"are","start":16.344,"end":16.424},{"text":"in","start":16.524,"end":16.564},{"text":"the","start":16.644,"end":16.724},{"text":"middle","start":16.824,"end":17.104},{"text":"of","start":17.224,"end":17.265},{"text":"the","start":17.365,"end":17.445},{"text":"freeway.","start":17.525,"end":17.965}]',0,N'2026-12-10T16:54:04.051995Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(596,57,2,18.223,22.89,N'/shadowing/catalog-media/lesson-57/full.mp3',N'I''m going to use my cell phone. Haven''t you ever done that?',N'[{"text":"I''m","start":18.385,"end":18.485},{"text":"going","start":18.605,"end":18.945},{"text":"to","start":19.005,"end":19.105},{"text":"use","start":19.345,"end":19.546},{"text":"my","start":19.606,"end":19.706},{"text":"cell","start":19.886,"end":20.126},{"text":"phone.","start":20.226,"end":20.546},{"text":"Haven''t","start":21.006,"end":21.346},{"text":"you","start":21.406,"end":21.506},{"text":"ever","start":21.767,"end":21.967},{"text":"done","start":22.087,"end":22.307},{"text":"that?","start":22.387,"end":22.667}]',0,N'2026-12-10T16:54:04.051995Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(597,57,3,23.06,27.45,N'/shadowing/catalog-media/lesson-57/full.mp3',N'No, I just use my cell phone to talk to other people.',N'[{"text":"No,","start":23.367,"end":23.547},{"text":"I","start":24.208,"end":24.228},{"text":"just","start":24.368,"end":24.608},{"text":"use","start":24.868,"end":25.028},{"text":"my","start":25.148,"end":25.268},{"text":"cell","start":25.368,"end":25.588},{"text":"phone","start":25.668,"end":25.869},{"text":"to","start":25.989,"end":26.109},{"text":"talk","start":26.249,"end":26.449},{"text":"to","start":26.549,"end":26.649},{"text":"other","start":26.769,"end":26.929},{"text":"people.","start":26.969,"end":27.269}]',0,N'2026-12-10T16:54:04.051995Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(598,57,4,27.59,33.62,N'/shadowing/catalog-media/lesson-57/full.mp3',N'Now you can also use a cell phone to send and receive short text messages.',N'[{"text":"Now","start":27.78,"end":28.06},{"text":"you","start":28.2,"end":28.32},{"text":"can","start":28.4,"end":28.52},{"text":"also","start":28.78,"end":29.1},{"text":"use","start":29.34,"end":29.48},{"text":"a","start":29.621,"end":29.641},{"text":"cell","start":29.741,"end":29.981},{"text":"phone","start":30.081,"end":30.381},{"text":"to","start":30.661,"end":30.781},{"text":"send","start":30.961,"end":31.281},{"text":"and","start":31.401,"end":31.481},{"text":"receive","start":31.561,"end":32.002},{"text":"short","start":32.122,"end":32.382},{"text":"text","start":32.502,"end":32.782},{"text":"messages.","start":32.882,"end":33.382}]',0,N'2026-12-10T16:54:04.051995Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(599,57,5,33.87,35.48,N'/shadowing/catalog-media/lesson-57/full.mp3',N'It''s very useful.',N'[{"text":"It''s","start":34.022,"end":34.183},{"text":"very","start":34.363,"end":34.703},{"text":"useful.","start":34.903,"end":35.283}]',0,N'2026-12-10T16:54:04.051995Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(600,57,6,35.68,38.16,N'/shadowing/catalog-media/lesson-57/full.mp3',N'How do you send a message that way?',N'[{"text":"How","start":35.823,"end":36.003},{"text":"do","start":36.143,"end":36.243},{"text":"you","start":36.323,"end":36.424},{"text":"send","start":36.564,"end":36.784},{"text":"a","start":36.904,"end":36.924},{"text":"message","start":37.024,"end":37.404},{"text":"that","start":37.504,"end":37.704},{"text":"way?","start":37.784,"end":37.964}]',0,N'2026-12-10T16:54:04.051995Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(601,57,7,38.34,42.59,N'/shadowing/catalog-media/lesson-57/full.mp3',N'I just use the keys on the phone to type a short message.',N'[{"text":"I","start":38.544,"end":38.564},{"text":"just","start":38.705,"end":38.945},{"text":"use","start":39.165,"end":39.325},{"text":"the","start":39.445,"end":39.545},{"text":"keys","start":39.645,"end":39.985},{"text":"on","start":40.105,"end":40.145},{"text":"the","start":40.225,"end":40.305},{"text":"phone","start":40.385,"end":40.705},{"text":"to","start":40.885,"end":41.006},{"text":"type","start":41.106,"end":41.386},{"text":"a","start":41.486,"end":41.506},{"text":"short","start":41.586,"end":41.826},{"text":"message.","start":41.966,"end":42.406}]',0,N'2026-12-10T16:54:04.051995Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(602,57,8,42.95,44.98,N'/shadowing/catalog-media/lesson-57/full.mp3',N'Then I press the send button.',N'[{"text":"Then","start":43.106,"end":43.307},{"text":"I","start":43.447,"end":43.467},{"text":"press","start":43.587,"end":43.807},{"text":"the","start":43.927,"end":44.007},{"text":"send","start":44.087,"end":44.387},{"text":"button.","start":44.487,"end":44.767}]',0,N'2026-12-10T16:54:04.051995Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(603,57,9,45.35,47.94,N'/shadowing/catalog-media/lesson-57/full.mp3',N'It''s cheaper than making a phone call.',N'[{"text":"It''s","start":45.508,"end":45.648},{"text":"cheaper","start":45.808,"end":46.228},{"text":"than","start":46.308,"end":46.448},{"text":"making","start":46.568,"end":46.928},{"text":"a","start":47.048,"end":47.068},{"text":"phone","start":47.148,"end":47.408},{"text":"call.","start":47.508,"end":47.789}]',0,N'2026-12-10T16:54:04.051995Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(604,57,10,48.07,49.92,N'/shadowing/catalog-media/lesson-57/full.mp3',N'That''s a great idea.',N'[{"text":"That''s","start":48.209,"end":48.469},{"text":"a","start":48.709,"end":48.729},{"text":"great","start":48.809,"end":49.169},{"text":"idea.","start":49.349,"end":49.689}]',0,N'2026-12-10T16:54:04.051995Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(605,57,11,50.06,53.25,N'/shadowing/catalog-media/lesson-57/full.mp3',N'You can save both time and money that way.',N'[{"text":"You","start":50.181,"end":50.281},{"text":"can","start":50.361,"end":50.482},{"text":"save","start":50.622,"end":50.882},{"text":"both","start":51.142,"end":51.363},{"text":"time","start":51.643,"end":51.943},{"text":"and","start":52.123,"end":52.244},{"text":"money","start":52.384,"end":52.584},{"text":"that","start":52.664,"end":52.844},{"text":"way.","start":52.924,"end":53.085}]',0,N'2026-12-10T16:54:04.051995Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(606,57,12,53.35,58.32,N'/shadowing/catalog-media/lesson-57/full.mp3',N'Right. All my friends usually send me text messages now.',N'[{"text":"Right.","start":53.525,"end":53.845},{"text":"All","start":54.566,"end":54.686},{"text":"my","start":54.767,"end":54.907},{"text":"friends","start":55.067,"end":55.447},{"text":"usually","start":55.688,"end":56.148},{"text":"send","start":56.288,"end":56.549},{"text":"me","start":56.629,"end":56.729},{"text":"text","start":56.869,"end":57.169},{"text":"messages","start":57.289,"end":57.79},{"text":"now.","start":57.91,"end":58.13}]',0,N'2026-12-10T16:54:04.052995Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(607,57,13,58.61,62.23,N'/shadowing/catalog-media/lesson-57/full.mp3',N'Thanks for telling me about this. I''ll have to try it.',N'[{"text":"Thanks","start":58.711,"end":58.971},{"text":"for","start":59.051,"end":59.192},{"text":"telling","start":59.312,"end":59.632},{"text":"me","start":59.692,"end":59.772},{"text":"about","start":59.872,"end":60.133},{"text":"this.","start":60.233,"end":60.433},{"text":"I''ll","start":60.974,"end":61.134},{"text":"have","start":61.194,"end":61.394},{"text":"to","start":61.474,"end":61.554},{"text":"try","start":61.634,"end":61.875},{"text":"it.","start":61.955,"end":61.995}]',0,N'2026-12-10T16:54:04.052995Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(608,57,14,62.281,65.97,N'/shadowing/catalog-media/lesson-57/full.mp3',N'You''re welcome. I think you''ll find it useful.',N'[{"text":"You''re","start":62.395,"end":62.676},{"text":"welcome.","start":62.816,"end":63.356},{"text":"I","start":63.917,"end":63.937},{"text":"think","start":64.077,"end":64.298},{"text":"you''ll","start":64.358,"end":64.658},{"text":"find","start":64.758,"end":65.018},{"text":"it","start":65.139,"end":65.179},{"text":"useful.","start":65.419,"end":65.799}]',0,N'2026-12-10T16:54:04.052995Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(609,58,0,0,10.29,N'/shadowing/catalog-media/lesson-58/full.mp3',N'Bubbles in Boiling Water',N'[{"text":"Bubbles","start":8.48,"end":8.901},{"text":"in","start":9.121,"end":9.161},{"text":"Boiling","start":9.341,"end":9.761},{"text":"Water","start":9.841,"end":10.101}]',0,N'2026-12-10T16:54:31.977609Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(610,58,1,11.56,15.44,N'/shadowing/catalog-media/lesson-58/full.mp3',N'Where do the bubbles come from when you boil water?',N'[{"text":"Where","start":12.002,"end":12.242},{"text":"do","start":12.282,"end":12.442},{"text":"the","start":12.502,"end":12.562},{"text":"bubbles","start":12.702,"end":13.102},{"text":"come","start":13.302,"end":13.502},{"text":"from","start":13.642,"end":13.863},{"text":"when","start":14.043,"end":14.163},{"text":"you","start":14.223,"end":14.323},{"text":"boil","start":14.443,"end":14.743},{"text":"water?","start":14.863,"end":15.263}]',0,N'2026-12-10T16:54:31.978627Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(611,58,2,16.06,17.51,N'/shadowing/catalog-media/lesson-58/full.mp3',N'Water is a liquid.',N'[{"text":"Water","start":16.264,"end":16.624},{"text":"is","start":16.684,"end":16.744},{"text":"a","start":16.844,"end":16.864},{"text":"liquid.","start":16.944,"end":17.284}]',0,N'2026-12-10T16:54:31.979614Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(612,58,3,17.89,22.02,N'/shadowing/catalog-media/lesson-58/full.mp3',N'When it is heated, it moves around faster and faster.',N'[{"text":"When","start":17.984,"end":18.124},{"text":"it","start":18.264,"end":18.304},{"text":"is","start":18.444,"end":18.504},{"text":"heated,","start":18.624,"end":18.965},{"text":"it","start":19.425,"end":19.465},{"text":"moves","start":19.605,"end":19.905},{"text":"around","start":20.005,"end":20.365},{"text":"faster","start":20.545,"end":21.025},{"text":"and","start":21.126,"end":21.206},{"text":"faster.","start":21.346,"end":21.826}]',0,N'2026-12-10T16:54:31.979614Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(613,58,4,22.62,26.84,N'/shadowing/catalog-media/lesson-58/full.mp3',N'When it starts to boil, the liquid turns into a gas.',N'[{"text":"When","start":22.726,"end":22.866},{"text":"it","start":22.946,"end":22.986},{"text":"starts","start":23.126,"end":23.446},{"text":"to","start":23.547,"end":23.627},{"text":"boil,","start":23.787,"end":24.087},{"text":"the","start":24.587,"end":24.687},{"text":"liquid","start":24.787,"end":25.187},{"text":"turns","start":25.307,"end":25.647},{"text":"into","start":25.767,"end":26.028},{"text":"a","start":26.128,"end":26.148},{"text":"gas.","start":26.228,"end":26.568}]',0,N'2026-12-10T16:54:31.979614Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(614,58,5,27.43,29.97,N'/shadowing/catalog-media/lesson-58/full.mp3',N'This gas is called water vapor.',N'[{"text":"This","start":27.528,"end":27.708},{"text":"gas","start":27.908,"end":28.228},{"text":"is","start":28.388,"end":28.449},{"text":"called","start":28.569,"end":28.849},{"text":"water","start":29.009,"end":29.309},{"text":"vapor.","start":29.389,"end":29.769}]',0,N'2026-12-10T16:54:31.979614Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(615,58,6,30.66,33.86,N'/shadowing/catalog-media/lesson-58/full.mp3',N'This gas is lighter than the water around it.',N'[{"text":"This","start":30.74,"end":30.92},{"text":"gas","start":31.1,"end":31.4},{"text":"is","start":31.54,"end":31.64},{"text":"lighter","start":31.781,"end":32.141},{"text":"than","start":32.281,"end":32.421},{"text":"the","start":32.501,"end":32.581},{"text":"water","start":32.681,"end":33.041},{"text":"around","start":33.181,"end":33.501},{"text":"it.","start":33.621,"end":33.661}]',0,N'2026-12-10T16:54:31.979614Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(616,58,7,34.22,35.95,N'/shadowing/catalog-media/lesson-58/full.mp3',N'It rises to the top.',N'[{"text":"It","start":34.362,"end":34.402},{"text":"rises","start":34.562,"end":35.022},{"text":"to","start":35.142,"end":35.222},{"text":"the","start":35.302,"end":35.362},{"text":"top.","start":35.442,"end":35.762}]',0,N'2026-12-10T16:54:31.979614Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(617,58,8,36.4,38.83,N'/shadowing/catalog-media/lesson-58/full.mp3',N'Then it disappears into the air.',N'[{"text":"Then","start":36.542,"end":36.743},{"text":"it","start":36.843,"end":36.883},{"text":"disappears","start":37.043,"end":37.763},{"text":"into","start":38.003,"end":38.203},{"text":"the","start":38.263,"end":38.363},{"text":"air.","start":38.543,"end":38.643}]',0,N'2026-12-10T16:54:31.979614Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(618,58,9,39.64,45.45,N'/shadowing/catalog-media/lesson-58/full.mp3',N'As the water gets hotter and hotter, it starts turning into gas very quickly.',N'[{"text":"As","start":39.784,"end":39.844},{"text":"the","start":39.964,"end":40.044},{"text":"water","start":40.164,"end":40.504},{"text":"gets","start":40.584,"end":40.804},{"text":"hotter","start":40.924,"end":41.284},{"text":"and","start":41.365,"end":41.445},{"text":"hotter,","start":41.525,"end":41.885},{"text":"it","start":42.545,"end":42.585},{"text":"starts","start":42.725,"end":43.105},{"text":"turning","start":43.245,"end":43.625},{"text":"into","start":43.725,"end":43.926},{"text":"gas","start":44.026,"end":44.326},{"text":"very","start":44.526,"end":44.746},{"text":"quickly.","start":44.866,"end":45.266}]',0,N'2026-12-10T16:54:31.979614Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(619,58,10,46,48.87,N'/shadowing/catalog-media/lesson-58/full.mp3',N'A lot of bubbles form at the same time.',N'[{"text":"A","start":46.146,"end":46.166},{"text":"lot","start":46.287,"end":46.527},{"text":"of","start":46.567,"end":46.607},{"text":"bubbles","start":46.727,"end":47.127},{"text":"form","start":47.287,"end":47.607},{"text":"at","start":47.747,"end":47.787},{"text":"the","start":47.867,"end":47.947},{"text":"same","start":48.007,"end":48.247},{"text":"time.","start":48.327,"end":48.668}]',0,N'2026-12-10T16:54:31.979614Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(620,58,11,49.45,52.4,N'/shadowing/catalog-media/lesson-58/full.mp3',N'All these bubbles try to escape at once.',N'[{"text":"All","start":49.628,"end":49.768},{"text":"these","start":49.848,"end":49.988},{"text":"bubbles","start":50.128,"end":50.508},{"text":"try","start":50.688,"end":50.868},{"text":"to","start":50.988,"end":51.089},{"text":"escape","start":51.209,"end":51.629},{"text":"at","start":51.729,"end":51.769},{"text":"once.","start":51.989,"end":52.129}]',0,N'2026-12-10T16:54:31.979614Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(621,58,12,53.08,57.23,N'/shadowing/catalog-media/lesson-58/full.mp3',N'The bubbles push the water out of the way and jump out.',N'[{"text":"The","start":53.161,"end":53.261},{"text":"bubbles","start":53.341,"end":53.742},{"text":"push","start":53.902,"end":54.142},{"text":"the","start":54.262,"end":54.342},{"text":"water","start":54.422,"end":54.723},{"text":"out","start":54.963,"end":55.043},{"text":"of","start":55.103,"end":55.143},{"text":"the","start":55.223,"end":55.283},{"text":"way","start":55.363,"end":55.563},{"text":"and","start":56.064,"end":56.164},{"text":"jump","start":56.444,"end":56.685},{"text":"out.","start":56.925,"end":57.045}]',0,N'2026-12-10T16:54:31.979614Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(622,58,13,57.66,60.19,N'/shadowing/catalog-media/lesson-58/full.mp3',N'This is what we call boiling water.',N'[{"text":"This","start":57.806,"end":57.986},{"text":"is","start":58.086,"end":58.166},{"text":"what","start":58.246,"end":58.366},{"text":"we","start":58.446,"end":58.546},{"text":"call","start":58.626,"end":58.887},{"text":"boiling","start":59.187,"end":59.587},{"text":"water.","start":59.687,"end":60.008}]',0,N'2026-12-10T16:54:31.979614Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(623,58,14,60.85,63.68,N'/shadowing/catalog-media/lesson-58/full.mp3',N'More and more water turns into gas.',N'[{"text":"More","start":61.029,"end":61.289},{"text":"and","start":61.369,"end":61.449},{"text":"more","start":61.549,"end":61.769},{"text":"water","start":61.889,"end":62.25},{"text":"turns","start":62.45,"end":62.79},{"text":"into","start":62.87,"end":63.05},{"text":"gas.","start":63.131,"end":63.431}]',0,N'2026-12-10T16:54:31.979614Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(624,58,15,64.22,66.87,N'/shadowing/catalog-media/lesson-58/full.mp3',N'More of it disappears into the air.',N'[{"text":"More","start":64.412,"end":64.652},{"text":"of","start":64.732,"end":64.772},{"text":"it","start":64.892,"end":64.932},{"text":"disappears","start":65.052,"end":65.753},{"text":"into","start":66.013,"end":66.213},{"text":"the","start":66.273,"end":66.374},{"text":"air.","start":66.594,"end":66.694}]',0,N'2026-12-10T16:54:31.979614Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(625,58,16,67.24,71.03,N'/shadowing/catalog-media/lesson-58/full.mp3',N'After a while, every drop of the water will be gone.',N'[{"text":"After","start":67.455,"end":67.675},{"text":"a","start":67.755,"end":67.775},{"text":"while,","start":67.875,"end":68.195},{"text":"every","start":68.676,"end":68.896},{"text":"drop","start":69.016,"end":69.296},{"text":"of","start":69.436,"end":69.476},{"text":"the","start":69.577,"end":69.637},{"text":"water","start":69.757,"end":70.077},{"text":"will","start":70.157,"end":70.337},{"text":"be","start":70.377,"end":70.437},{"text":"gone.","start":70.537,"end":70.878}]',0,N'2026-12-10T16:54:31.979614Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(626,58,17,71.36,72.79,N'/shadowing/catalog-media/lesson-58/full.mp3',N'Try it and see!',N'[{"text":"Try","start":71.498,"end":71.739},{"text":"it","start":71.899,"end":71.939},{"text":"and","start":72.119,"end":72.199},{"text":"see!","start":72.339,"end":72.679}]',0,N'2026-12-10T16:54:31.979614Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(627,59,0,0,16.56,N'/shadowing/catalog-media/lesson-59/full.mp3',N'The Blue Sky Joe asked me something about science just now, but I didn''t know the answer.',N'[{"text":"The","start":8.52,"end":8.62},{"text":"Blue","start":8.7,"end":8.941},{"text":"Sky","start":9.021,"end":9.221},{"text":"Joe","start":11.221,"end":11.542},{"text":"asked","start":11.782,"end":11.942},{"text":"me","start":11.982,"end":12.082},{"text":"something","start":12.202,"end":12.602},{"text":"about","start":12.682,"end":12.922},{"text":"science","start":13.062,"end":13.482},{"text":"just","start":13.562,"end":13.803},{"text":"now,","start":13.903,"end":14.143},{"text":"but","start":14.743,"end":14.863},{"text":"I","start":14.943,"end":14.963},{"text":"didn''t","start":15.083,"end":15.363},{"text":"know","start":15.423,"end":15.563},{"text":"the","start":15.663,"end":15.783},{"text":"answer.","start":15.943,"end":16.264}]',0,N'2026-12-10T16:55:11.334874Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(628,59,1,17.07,19.62,N'/shadowing/catalog-media/lesson-59/full.mp3',N'I''m good at science. Ask me.',N'[{"text":"I''m","start":17.224,"end":17.404},{"text":"good","start":17.564,"end":17.704},{"text":"at","start":17.784,"end":17.824},{"text":"science.","start":17.884,"end":18.364},{"text":"Ask","start":18.865,"end":18.985},{"text":"me.","start":19.145,"end":19.285}]',0,N'2026-12-10T16:55:11.335879Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(629,59,2,19.91,23.28,N'/shadowing/catalog-media/lesson-59/full.mp3',N'Okay. Why is the sky blue?',N'[{"text":"Okay.","start":20.285,"end":20.665},{"text":"Why","start":21.526,"end":21.706},{"text":"is","start":21.866,"end":21.926},{"text":"the","start":21.986,"end":22.086},{"text":"sky","start":22.166,"end":22.466},{"text":"blue?","start":22.626,"end":22.986}]',0,N'2026-12-10T16:55:11.335879Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(630,59,3,23.86,26.25,N'/shadowing/catalog-media/lesson-59/full.mp3',N'I''ll explain it in a simple way.',N'[{"text":"I''ll","start":24.087,"end":24.227},{"text":"explain","start":24.267,"end":24.827},{"text":"it","start":24.947,"end":24.987},{"text":"in","start":25.127,"end":25.167},{"text":"a","start":25.267,"end":25.287},{"text":"simple","start":25.467,"end":25.787},{"text":"way.","start":25.867,"end":26.008}]',0,N'2026-12-10T16:55:11.335879Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(631,59,4,26.72,30.17,N'/shadowing/catalog-media/lesson-59/full.mp3',N'Light comes through the air from the sun in waves.',N'[{"text":"Light","start":26.908,"end":27.128},{"text":"comes","start":27.308,"end":27.588},{"text":"through","start":27.788,"end":27.988},{"text":"the","start":28.188,"end":28.248},{"text":"air","start":28.288,"end":28.369},{"text":"from","start":28.549,"end":28.649},{"text":"the","start":28.729,"end":28.809},{"text":"sun","start":28.949,"end":29.149},{"text":"in","start":29.369,"end":29.429},{"text":"waves.","start":29.549,"end":29.829}]',0,N'2026-12-10T16:55:11.335879Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(632,59,5,30.56,33.41,N'/shadowing/catalog-media/lesson-59/full.mp3',N'The light is in many colors, right?',N'[{"text":"The","start":30.8,"end":30.9},{"text":"light","start":30.98,"end":31.22},{"text":"is","start":31.42,"end":31.48},{"text":"in","start":31.581,"end":31.641},{"text":"many","start":31.761,"end":31.981},{"text":"colors,","start":32.101,"end":32.541},{"text":"right?","start":32.841,"end":33.141}]',0,N'2026-12-10T16:55:11.335879Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(633,59,6,33.56,34.13,N'/shadowing/catalog-media/lesson-59/full.mp3',N'Right.',N'[{"text":"Right.","start":33.782,"end":34.002}]',0,N'2026-12-10T16:55:11.335879Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(634,59,7,34.71,38.11,N'/shadowing/catalog-media/lesson-59/full.mp3',N'Blue light waves are smaller than air molecules.',N'[{"text":"Blue","start":34.802,"end":35.122},{"text":"light","start":35.262,"end":35.462},{"text":"waves","start":35.583,"end":35.903},{"text":"are","start":36.103,"end":36.203},{"text":"smaller","start":36.303,"end":36.783},{"text":"than","start":36.863,"end":36.983},{"text":"air","start":37.103,"end":37.223},{"text":"molecules.","start":37.283,"end":37.744}]',0,N'2026-12-10T16:55:11.335879Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(635,59,8,38.41,41.58,N'/shadowing/catalog-media/lesson-59/full.mp3',N'They sometimes get absorbed by these molecules.',N'[{"text":"They","start":38.544,"end":38.664},{"text":"sometimes","start":38.804,"end":39.364},{"text":"get","start":39.464,"end":39.605},{"text":"absorbed","start":39.685,"end":40.165},{"text":"by","start":40.245,"end":40.365},{"text":"these","start":40.465,"end":40.625},{"text":"molecules.","start":40.725,"end":41.145}]',0,N'2026-12-10T16:55:11.335879Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(636,59,9,41.99,42.8,N'/shadowing/catalog-media/lesson-59/full.mp3',N'Okay.',N'[{"text":"Okay.","start":42.286,"end":42.646}]',0,N'2026-12-10T16:55:11.335879Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(637,59,10,43.09,44.64,N'/shadowing/catalog-media/lesson-59/full.mp3',N'What happens then?',N'[{"text":"What","start":43.326,"end":43.486},{"text":"happens","start":43.586,"end":43.967},{"text":"then?","start":44.087,"end":44.327}]',0,N'2026-12-10T16:55:11.336385Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(638,59,11,45.11,48.94,N'/shadowing/catalog-media/lesson-59/full.mp3',N'Then the blue light waves scatter in many directions.',N'[{"text":"Then","start":45.307,"end":45.487},{"text":"the","start":45.648,"end":45.728},{"text":"blue","start":45.868,"end":46.148},{"text":"light","start":46.248,"end":46.468},{"text":"waves","start":46.588,"end":46.728},{"text":"scatter","start":46.888,"end":47.588},{"text":"in","start":47.669,"end":47.709},{"text":"many","start":47.849,"end":48.069},{"text":"directions.","start":48.149,"end":48.689}]',0,N'2026-12-10T16:55:11.336385Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(639,59,12,49.32,54.52,N'/shadowing/catalog-media/lesson-59/full.mp3',N'Your eyes see this blue light from above you after it leaves the air molecules.',N'[{"text":"Your","start":49.44,"end":49.6},{"text":"eyes","start":49.74,"end":49.9},{"text":"see","start":50.06,"end":50.2},{"text":"this","start":50.3,"end":50.4},{"text":"blue","start":50.52,"end":50.74},{"text":"light","start":50.841,"end":51.081},{"text":"from","start":51.201,"end":51.341},{"text":"above","start":51.441,"end":51.721},{"text":"you","start":51.801,"end":51.921},{"text":"after","start":52.501,"end":52.701},{"text":"it","start":52.781,"end":52.821},{"text":"leaves","start":52.941,"end":53.222},{"text":"the","start":53.282,"end":53.362},{"text":"air","start":53.482,"end":53.602},{"text":"molecules.","start":53.642,"end":54.242}]',0,N'2026-12-10T16:55:11.336385Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(640,59,13,55.13,57.91,N'/shadowing/catalog-media/lesson-59/full.mp3',N'So that is what makes the sky blue.',N'[{"text":"So","start":55.343,"end":55.463},{"text":"that","start":55.643,"end":55.883},{"text":"is","start":56.003,"end":56.063},{"text":"what","start":56.143,"end":56.283},{"text":"makes","start":56.383,"end":56.623},{"text":"the","start":56.703,"end":56.803},{"text":"sky","start":56.883,"end":57.163},{"text":"blue.","start":57.303,"end":57.644}]',0,N'2026-12-10T16:55:11.336385Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(641,59,14,58.36,60.78,N'/shadowing/catalog-media/lesson-59/full.mp3',N'What happens to the other colors?',N'[{"text":"What","start":58.624,"end":58.784},{"text":"happens","start":58.864,"end":59.264},{"text":"to","start":59.344,"end":59.464},{"text":"the","start":59.544,"end":59.624},{"text":"other","start":59.785,"end":59.985},{"text":"colors?","start":60.065,"end":60.525}]',0,N'2026-12-10T16:55:11.336385Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(642,59,15,61.21,63.98,N'/shadowing/catalog-media/lesson-59/full.mp3',N'They reflect off the things that they hit.',N'[{"text":"They","start":61.385,"end":61.545},{"text":"reflect","start":61.685,"end":62.206},{"text":"off","start":62.446,"end":62.546},{"text":"the","start":62.646,"end":62.726},{"text":"things","start":62.826,"end":63.106},{"text":"that","start":63.166,"end":63.306},{"text":"they","start":63.326,"end":63.446},{"text":"hit.","start":63.526,"end":63.786}]',0,N'2026-12-10T16:55:11.336385Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(643,59,16,64.37,69.61,N'/shadowing/catalog-media/lesson-59/full.mp3',N'Your shirt is red because our eyes see the red light reflected from it.',N'[{"text":"Your","start":64.527,"end":64.727},{"text":"shirt","start":64.907,"end":65.167},{"text":"is","start":65.227,"end":65.327},{"text":"red","start":65.427,"end":65.667},{"text":"because","start":66.067,"end":66.387},{"text":"our","start":66.668,"end":66.788},{"text":"eyes","start":67.068,"end":67.228},{"text":"see","start":67.408,"end":67.528},{"text":"the","start":67.608,"end":67.688},{"text":"red","start":67.808,"end":67.988},{"text":"light","start":68.128,"end":68.368},{"text":"reflected","start":68.528,"end":69.089},{"text":"from","start":69.189,"end":69.349},{"text":"it.","start":69.469,"end":69.509}]',0,N'2026-12-10T16:55:11.336385Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(645,60,0,0,9.53,N'/shadowing/catalog-media/lesson-60/full.mp3',N'A new camera.',N'[{"text":"A","start":8.58,"end":8.6},{"text":"new","start":8.7,"end":8.841},{"text":"camera.","start":8.961,"end":9.361}]',0,N'2026-12-10T16:55:36.682414Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(646,60,1,10.79,13.59,N'/shadowing/catalog-media/lesson-60/full.mp3',N'I just bought a digital camera.',N'[{"text":"I","start":11.122,"end":11.142},{"text":"just","start":11.322,"end":11.622},{"text":"bought","start":11.822,"end":12.082},{"text":"a","start":12.282,"end":12.302},{"text":"digital","start":12.462,"end":12.862},{"text":"camera.","start":13.002,"end":13.403}]',0,N'2026-12-10T16:55:36.686411Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(647,60,2,13.75,16.22,N'/shadowing/catalog-media/lesson-60/full.mp3',N'What is wrong with your old camera?',N'[{"text":"What","start":13.943,"end":14.143},{"text":"is","start":14.263,"end":14.323},{"text":"wrong","start":14.463,"end":14.743},{"text":"with","start":14.843,"end":15.003},{"text":"your","start":15.063,"end":15.243},{"text":"old","start":15.343,"end":15.503},{"text":"camera?","start":15.603,"end":16.044}]',0,N'2026-12-10T16:55:36.687928Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(648,60,3,16.43,22.12,N'/shadowing/catalog-media/lesson-60/full.mp3',N'Nothing. I bought this one because I want to store my pictures on my computer.',N'[{"text":"Nothing.","start":16.624,"end":16.984},{"text":"I","start":17.584,"end":17.604},{"text":"bought","start":17.704,"end":17.945},{"text":"this","start":18.045,"end":18.205},{"text":"one","start":18.385,"end":18.485},{"text":"because","start":18.625,"end":18.965},{"text":"I","start":19.205,"end":19.225},{"text":"want","start":19.325,"end":19.505},{"text":"to","start":19.585,"end":19.685},{"text":"store","start":19.785,"end":20.125},{"text":"my","start":20.206,"end":20.326},{"text":"pictures","start":20.446,"end":20.906},{"text":"on","start":21.266,"end":21.306},{"text":"my","start":21.386,"end":21.486},{"text":"computer.","start":21.566,"end":21.986}]',0,N'2026-12-10T16:55:36.687928Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(649,60,4,22.177,23.23,N'/shadowing/catalog-media/lesson-60/full.mp3',N'I see.',N'[{"text":"I","start":22.366,"end":22.386},{"text":"see.","start":22.627,"end":22.887}]',0,N'2026-12-10T16:55:36.687928Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(650,60,5,23.41,28.96,N'/shadowing/catalog-media/lesson-60/full.mp3',N'I can also delete pictures that are not very good. I don''t have to print them.',N'[{"text":"I","start":23.587,"end":23.607},{"text":"can","start":23.687,"end":23.807},{"text":"also","start":24.007,"end":24.287},{"text":"delete","start":24.467,"end":24.868},{"text":"pictures","start":24.968,"end":25.428},{"text":"that","start":25.528,"end":25.648},{"text":"are","start":25.868,"end":25.948},{"text":"not","start":26.088,"end":26.308},{"text":"very","start":26.428,"end":26.648},{"text":"good.","start":26.748,"end":26.948},{"text":"I","start":27.569,"end":27.589},{"text":"don''t","start":27.689,"end":27.909},{"text":"have","start":27.969,"end":28.129},{"text":"to","start":28.209,"end":28.289},{"text":"print","start":28.369,"end":28.589},{"text":"them.","start":28.629,"end":28.769}]',0,N'2026-12-10T16:55:36.687928Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(651,60,6,29.11,34.31,N'/shadowing/catalog-media/lesson-60/full.mp3',N'I like to print all my photos. That''s why I like the old cameras.',N'[{"text":"I","start":29.32,"end":29.34},{"text":"like","start":29.52,"end":29.76},{"text":"to","start":29.86,"end":29.96},{"text":"print","start":30.08,"end":30.34},{"text":"all","start":30.46,"end":30.58},{"text":"my","start":30.64,"end":30.78},{"text":"photos.","start":30.94,"end":31.421},{"text":"That''s","start":31.961,"end":32.221},{"text":"why","start":32.281,"end":32.441},{"text":"I","start":32.621,"end":32.641},{"text":"like","start":32.781,"end":32.981},{"text":"the","start":33.101,"end":33.222},{"text":"old","start":33.342,"end":33.462},{"text":"cameras.","start":33.582,"end":34.102}]',0,N'2026-12-10T16:55:36.687928Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(652,60,7,34.46,39.74,N'/shadowing/catalog-media/lesson-60/full.mp3',N'Oh, you can print digital photos too. Many shops will print them for you.',N'[{"text":"Oh,","start":34.642,"end":34.722},{"text":"you","start":34.902,"end":35.022},{"text":"can","start":35.102,"end":35.242},{"text":"print","start":35.423,"end":35.723},{"text":"digital","start":35.923,"end":36.303},{"text":"photos","start":36.403,"end":36.823},{"text":"too.","start":36.923,"end":37.103},{"text":"Many","start":37.624,"end":37.904},{"text":"shops","start":38.044,"end":38.404},{"text":"will","start":38.504,"end":38.684},{"text":"print","start":38.744,"end":38.944},{"text":"them","start":38.964,"end":39.124},{"text":"for","start":39.224,"end":39.384},{"text":"you.","start":39.444,"end":39.564}]',0,N'2026-12-10T16:55:36.687928Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(653,60,8,39.87,40.68,N'/shadowing/catalog-media/lesson-60/full.mp3',N'Really?',N'[{"text":"Really?","start":40.045,"end":40.465}]',0,N'2026-12-10T16:55:36.687928Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(654,60,9,40.83,45.4,N'/shadowing/catalog-media/lesson-60/full.mp3',N'Yes. You can even buy a good printer and do it from home.',N'[{"text":"Yes.","start":40.945,"end":41.245},{"text":"You","start":41.705,"end":41.806},{"text":"can","start":41.866,"end":42.026},{"text":"even","start":42.266,"end":42.486},{"text":"buy","start":42.586,"end":42.846},{"text":"a","start":43.086,"end":43.106},{"text":"good","start":43.206,"end":43.386},{"text":"printer","start":43.486,"end":43.846},{"text":"and","start":44.147,"end":44.227},{"text":"do","start":44.427,"end":44.527},{"text":"it","start":44.627,"end":44.687},{"text":"from","start":44.747,"end":44.887},{"text":"home.","start":44.987,"end":45.207}]',0,N'2026-12-10T16:55:36.688930Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(655,60,10,45.5,50.11,N'/shadowing/catalog-media/lesson-60/full.mp3',N'That seems easy. How do you store these digital pictures?',N'[{"text":"That","start":45.667,"end":45.847},{"text":"seems","start":45.987,"end":46.268},{"text":"easy.","start":46.428,"end":46.748},{"text":"How","start":47.328,"end":47.508},{"text":"do","start":47.608,"end":47.708},{"text":"you","start":47.788,"end":47.908},{"text":"store","start":48.028,"end":48.369},{"text":"these","start":48.469,"end":48.649},{"text":"digital","start":48.769,"end":49.189},{"text":"pictures?","start":49.289,"end":49.849}]',0,N'2026-12-10T16:55:36.688930Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(656,60,11,50.28,55.43,N'/shadowing/catalog-media/lesson-60/full.mp3',N'You can store the pictures on your computer, but you might run out of space.',N'[{"text":"You","start":50.381,"end":50.502},{"text":"can","start":50.562,"end":50.682},{"text":"store","start":50.782,"end":51.082},{"text":"the","start":51.202,"end":51.302},{"text":"pictures","start":51.362,"end":51.823},{"text":"on","start":52.043,"end":52.083},{"text":"your","start":52.163,"end":52.303},{"text":"computer,","start":52.383,"end":52.824},{"text":"but","start":53.264,"end":53.525},{"text":"you","start":53.645,"end":53.765},{"text":"might","start":53.965,"end":54.185},{"text":"run","start":54.285,"end":54.446},{"text":"out","start":54.606,"end":54.706},{"text":"of","start":54.766,"end":54.806},{"text":"space.","start":54.926,"end":55.246}]',0,N'2026-12-10T16:55:36.688930Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(657,60,12,55.79,59.44,N'/shadowing/catalog-media/lesson-60/full.mp3',N'I save all the pictures I like on compact discs.',N'[{"text":"I","start":56.047,"end":56.067},{"text":"save","start":56.227,"end":56.428},{"text":"all","start":56.648,"end":56.768},{"text":"the","start":56.828,"end":56.888},{"text":"pictures","start":56.948,"end":57.329},{"text":"I","start":57.549,"end":57.569},{"text":"like","start":57.649,"end":57.869},{"text":"on","start":58.189,"end":58.229},{"text":"compact","start":58.41,"end":58.83},{"text":"discs.","start":58.89,"end":59.13}]',0,N'2026-12-10T16:55:36.688930Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(658,60,13,59.78,63.83,N'/shadowing/catalog-media/lesson-60/full.mp3',N'You can store more than 700 photos on one CD.',N'[{"text":"You","start":59.891,"end":59.971},{"text":"can","start":60.031,"end":60.131},{"text":"store","start":60.231,"end":60.532},{"text":"more","start":60.692,"end":60.872},{"text":"than","start":60.932,"end":61.052},{"text":"700","start":61.253,"end":61.993},{"text":"photos","start":62.133,"end":62.534},{"text":"on","start":62.794,"end":62.834},{"text":"one","start":63.074,"end":63.174},{"text":"CD.","start":63.235,"end":63.475}]',0,N'2026-12-10T16:55:36.688930Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(659,60,14,64.01,68.09,N'/shadowing/catalog-media/lesson-60/full.mp3',N'Great! Maybe I should get a digital camera too.',N'[{"text":"Great!","start":64.196,"end":64.636},{"text":"Maybe","start":65.177,"end":65.497},{"text":"I","start":65.697,"end":65.717},{"text":"should","start":65.837,"end":66.037},{"text":"get","start":66.118,"end":66.298},{"text":"a","start":66.398,"end":66.418},{"text":"digital","start":66.538,"end":66.958},{"text":"camera","start":67.038,"end":67.419},{"text":"too.","start":67.559,"end":67.999}]',0,N'2026-12-10T16:55:36.688930Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(661,59,17,70.41,73.98,N'/shadowing/catalog-media/lesson-59/full.mp3',N'Now I understand why the sky is blue.',NULL,0,N'2026-12-10T17:26:05.141345Z');
INSERT shadowing.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES(662,55,17,74.9,77.44,N'/shadowing/catalog-media/lesson-55/full.mp3',N'We should all take care of forests.',NULL,0,N'2026-12-10T17:26:43.924810Z');
SET IDENTITY_INSERT [shadowing].[shadowing_sentences] OFF;

-- Catalog dictation.dictation_lesson_topics: 9 dòng mới có phạm vi; không tài khoản/lịch sử/provider.
INSERT dictation.[dictation_lesson_topics]([lesson_id],[topic_id],[version]) VALUES(53,5,1);
INSERT dictation.[dictation_lesson_topics]([lesson_id],[topic_id],[version]) VALUES(54,5,1);
INSERT dictation.[dictation_lesson_topics]([lesson_id],[topic_id],[version]) VALUES(55,5,1);
INSERT dictation.[dictation_lesson_topics]([lesson_id],[topic_id],[version]) VALUES(56,5,1);
INSERT dictation.[dictation_lesson_topics]([lesson_id],[topic_id],[version]) VALUES(57,5,1);
INSERT dictation.[dictation_lesson_topics]([lesson_id],[topic_id],[version]) VALUES(58,5,1);
INSERT dictation.[dictation_lesson_topics]([lesson_id],[topic_id],[version]) VALUES(59,5,1);
INSERT dictation.[dictation_lesson_topics]([lesson_id],[topic_id],[version]) VALUES(60,5,1);
INSERT dictation.[dictation_lesson_topics]([lesson_id],[topic_id],[version]) VALUES(61,5,1);

-- Catalog dictation.practice_content_versions: 9 dòng mới có phạm vi; không tài khoản/lịch sử/provider.
INSERT dictation.[practice_content_versions]([id],[content_id],[version_number],[fingerprint],[audio_sha256],[payload],[origin_module],[origin_lesson_id],[created_by],[created_at]) VALUES(N'76B56882-0B79-4939-B34E-001372D1EB06',N'02A02F9D-E950-434C-BDD9-209801F22D01',1,N'c9264e11fb9b83eaaf882a13d8a858e84c4e41508d58577dd47403714466f737',N'e3a116323c1355db88efa4a7cfb5b02c50696a2409d9c49d4fec0562b8c21fef',N'{"title":"Daily Dictation 8 - A1 - Easy Learning English","description":null,"youtubeUrl":"https://www.youtube.com/watch?v=rQClkcugl9M","level":"A1","audioSha256":"e3a116323c1355db88efa4a7cfb5b02c50696a2409d9c49d4fec0562b8c21fef","sentences":[{"start":0.0,"end":10.29,"transcript":"Bubbles in Boiling Water","wordTimings":"[{\"text\":\"Bubbles\",\"start\":8.48,\"end\":8.901},{\"text\":\"in\",\"start\":9.121,\"end\":9.161},{\"text\":\"Boiling\",\"start\":9.341,\"end\":9.761},{\"text\":\"Water\",\"start\":9.841,\"end\":10.101}]"},{"start":11.56,"end":15.44,"transcript":"Where do the bubbles come from when you boil water?","wordTimings":"[{\"text\":\"Where\",\"start\":12.002,\"end\":12.242},{\"text\":\"do\",\"start\":12.282,\"end\":12.442},{\"text\":\"the\",\"start\":12.502,\"end\":12.562},{\"text\":\"bubbles\",\"start\":12.702,\"end\":13.102},{\"text\":\"come\",\"start\":13.302,\"end\":13.502},{\"text\":\"from\",\"start\":13.642,\"end\":13.863},{\"text\":\"when\",\"start\":14.043,\"end\":14.163},{\"text\":\"you\",\"start\":14.223,\"end\":14.323},{\"text\":\"boil\",\"start\":14.443,\"end\":14.743},{\"text\":\"water?\",\"start\":14.863,\"end\":15.263}]"},{"start":16.06,"end":17.51,"transcript":"Water is a liquid.","wordTimings":"[{\"text\":\"Water\",\"start\":16.264,\"end\":16.624},{\"text\":\"is\",\"start\":16.684,\"end\":16.744},{\"text\":\"a\",\"start\":16.844,\"end\":16.864},{\"text\":\"liquid.\",\"start\":16.944,\"end\":17.284}]"},{"start":17.89,"end":22.02,"transcript":"When it is heated, it moves around faster and faster.","wordTimings":"[{\"text\":\"When\",\"start\":17.984,\"end\":18.124},{\"text\":\"it\",\"start\":18.264,\"end\":18.304},{\"text\":\"is\",\"start\":18.444,\"end\":18.504},{\"text\":\"heated,\",\"start\":18.624,\"end\":18.965},{\"text\":\"it\",\"start\":19.425,\"end\":19.465},{\"text\":\"moves\",\"start\":19.605,\"end\":19.905},{\"text\":\"around\",\"start\":20.005,\"end\":20.365},{\"text\":\"faster\",\"start\":20.545,\"end\":21.025},{\"text\":\"and\",\"start\":21.126,\"end\":21.206},{\"text\":\"faster.\",\"start\":21.346,\"end\":21.826}]"},{"start":22.62,"end":26.84,"transcript":"When it starts to boil, the liquid turns into a gas.","wordTimings":"[{\"text\":\"When\",\"start\":22.726,\"end\":22.866},{\"text\":\"it\",\"start\":22.946,\"end\":22.986},{\"text\":\"starts\",\"start\":23.126,\"end\":23.446},{\"text\":\"to\",\"start\":23.547,\"end\":23.627},{\"text\":\"boil,\",\"start\":23.787,\"end\":24.087},{\"text\":\"the\",\"start\":24.587,\"end\":24.687},{\"text\":\"liquid\",\"start\":24.787,\"end\":25.187},{\"text\":\"turns\",\"start\":25.307,\"end\":25.647},{\"text\":\"into\",\"start\":25.767,\"end\":26.028},{\"text\":\"a\",\"start\":26.128,\"end\":26.148},{\"text\":\"gas.\",\"start\":26.228,\"end\":26.568}]"},{"start":27.43,"end":29.97,"transcript":"This gas is called water vapor.","wordTimings":"[{\"text\":\"This\",\"start\":27.528,\"end\":27.708},{\"text\":\"gas\",\"start\":27.908,\"end\":28.228},{\"text\":\"is\",\"start\":28.388,\"end\":28.449},{\"text\":\"called\",\"start\":28.569,\"end\":28.849},{\"text\":\"water\",\"start\":29.009,\"end\":29.309},{\"text\":\"vapor.\",\"start\":29.389,\"end\":29.769}]"},{"start":30.66,"end":33.86,"transcript":"This gas is lighter than the water around it.","wordTimings":"[{\"text\":\"This\",\"start\":30.74,\"end\":30.92},{\"text\":\"gas\",\"start\":31.1,\"end\":31.4},{\"text\":\"is\",\"start\":31.54,\"end\":31.64},{\"text\":\"lighter\",\"start\":31.781,\"end\":32.141},{\"text\":\"than\",\"start\":32.281,\"end\":32.421},{\"text\":\"the\",\"start\":32.501,\"end\":32.581},{\"text\":\"water\",\"start\":32.681,\"end\":33.041},{\"text\":\"around\",\"start\":33.181,\"end\":33.501},{\"text\":\"it.\",\"start\":33.621,\"end\":33.661}]"},{"start":34.22,"end":35.95,"transcript":"It rises to the top.","wordTimings":"[{\"text\":\"It\",\"start\":34.362,\"end\":34.402},{\"text\":\"rises\",\"start\":34.562,\"end\":35.022},{\"text\":\"to\",\"start\":35.142,\"end\":35.222},{\"text\":\"the\",\"start\":35.302,\"end\":35.362},{\"text\":\"top.\",\"start\":35.442,\"end\":35.762}]"},{"start":36.4,"end":38.83,"transcript":"Then it disappears into the air.","wordTimings":"[{\"text\":\"Then\",\"start\":36.542,\"end\":36.743},{\"text\":\"it\",\"start\":36.843,\"end\":36.883},{\"text\":\"disappears\",\"start\":37.043,\"end\":37.763},{\"text\":\"into\",\"start\":38.003,\"end\":38.203},{\"text\":\"the\",\"start\":38.263,\"end\":38.363},{\"text\":\"air.\",\"start\":38.543,\"end\":38.643}]"},{"start":39.64,"end":45.45,"transcript":"As the water gets hotter and hotter, it starts turning into gas very quickly.","wordTimings":"[{\"text\":\"As\",\"start\":39.784,\"end\":39.844},{\"text\":\"the\",\"start\":39.964,\"end\":40.044},{\"text\":\"water\",\"start\":40.164,\"end\":40.504},{\"text\":\"gets\",\"start\":40.584,\"end\":40.804},{\"text\":\"hotter\",\"start\":40.924,\"end\":41.284},{\"text\":\"and\",\"start\":41.365,\"end\":41.445},{\"text\":\"hotter,\",\"start\":41.525,\"end\":41.885},{\"text\":\"it\",\"start\":42.545,\"end\":42.585},{\"text\":\"starts\",\"start\":42.725,\"end\":43.105},{\"text\":\"turning\",\"start\":43.245,\"end\":43.625},{\"text\":\"into\",\"start\":43.725,\"end\":43.926},{\"text\":\"gas\",\"start\":44.026,\"end\":44.326},{\"text\":\"very\",\"start\":44.526,\"end\":44.746},{\"text\":\"quickly.\",\"start\":44.866,\"end\":45.266}]"},{"start":46.0,"end":48.87,"transcript":"A lot of bubbles form at the same time.","wordTimings":"[{\"text\":\"A\",\"start\":46.146,\"end\":46.166},{\"text\":\"lot\",\"start\":46.287,\"end\":46.527},{\"text\":\"of\",\"start\":46.567,\"end\":46.607},{\"text\":\"bubbles\",\"start\":46.727,\"end\":47.127},{\"text\":\"form\",\"start\":47.287,\"end\":47.607},{\"text\":\"at\",\"start\":47.747,\"end\":47.787},{\"text\":\"the\",\"start\":47.867,\"end\":47.947},{\"text\":\"same\",\"start\":48.007,\"end\":48.247},{\"text\":\"time.\",\"start\":48.327,\"end\":48.668}]"},{"start":49.45,"end":52.4,"transcript":"All these bubbles try to escape at once.","wordTimings":"[{\"text\":\"All\",\"start\":49.628,\"end\":49.768},{\"text\":\"these\",\"start\":49.848,\"end\":49.988},{\"text\":\"bubbles\",\"start\":50.128,\"end\":50.508},{\"text\":\"try\",\"start\":50.688,\"end\":50.868},{\"text\":\"to\",\"start\":50.988,\"end\":51.089},{\"text\":\"escape\",\"start\":51.209,\"end\":51.629},{\"text\":\"at\",\"start\":51.729,\"end\":51.769},{\"text\":\"once.\",\"start\":51.989,\"end\":52.129}]"},{"start":53.08,"end":57.23,"transcript":"The bubbles push the water out of the way and jump out.","wordTimings":"[{\"text\":\"The\",\"start\":53.161,\"end\":53.261},{\"text\":\"bubbles\",\"start\":53.341,\"end\":53.742},{\"text\":\"push\",\"start\":53.902,\"end\":54.142},{\"text\":\"the\",\"start\":54.262,\"end\":54.342},{\"text\":\"water\",\"start\":54.422,\"end\":54.723},{\"text\":\"out\",\"start\":54.963,\"end\":55.043},{\"text\":\"of\",\"start\":55.103,\"end\":55.143},{\"text\":\"the\",\"start\":55.223,\"end\":55.283},{\"text\":\"way\",\"start\":55.363,\"end\":55.563},{\"text\":\"and\",\"start\":56.064,\"end\":56.164},{\"text\":\"jump\",\"start\":56.444,\"end\":56.685},{\"text\":\"out.\",\"start\":56.925,\"end\":57.045}]"},{"start":57.66,"end":60.19,"transcript":"This is what we call boiling water.","wordTimings":"[{\"text\":\"This\",\"start\":57.806,\"end\":57.986},{\"text\":\"is\",\"start\":58.086,\"end\":58.166},{\"text\":\"what\",\"start\":58.246,\"end\":58.366},{\"text\":\"we\",\"start\":58.446,\"end\":58.546},{\"text\":\"call\",\"start\":58.626,\"end\":58.887},{\"text\":\"boiling\",\"start\":59.187,\"end\":59.587},{\"text\":\"water.\",\"start\":59.687,\"end\":60.008}]"},{"start":60.85,"end":63.68,"transcript":"More and more water turns into gas.","wordTimings":"[{\"text\":\"More\",\"start\":61.029,\"end\":61.289},{\"text\":\"and\",\"start\":61.369,\"end\":61.449},{\"text\":\"more\",\"start\":61.549,\"end\":61.769},{\"text\":\"water\",\"start\":61.889,\"end\":62.25},{\"text\":\"turns\",\"start\":62.45,\"end\":62.79},{\"text\":\"into\",\"start\":62.87,\"end\":63.05},{\"text\":\"gas.\",\"start\":63.131,\"end\":63.431}]"},{"start":64.22,"end":66.87,"transcript":"More of it disappears into the air.","wordTimings":"[{\"text\":\"More\",\"start\":64.412,\"end\":64.652},{\"text\":\"of\",\"start\":64.732,\"end\":64.772},{\"text\":\"it\",\"start\":64.892,\"end\":64.932},{\"text\":\"disappears\",\"start\":65.052,\"end\":65.753},{\"text\":\"into\",\"start\":66.013,\"end\":66.213},{\"text\":\"the\",\"start\":66.273,\"end\":66.374},{\"text\":\"air.\",\"start\":66.594,\"end\":66.694}]"},{"start":67.24,"end":71.03,"transcript":"After a while, every drop of the water will be gone.","wordTimings":"[{\"text\":\"After\",\"start\":67.455,\"end\":67.675},{\"text\":\"a\",\"start\":67.755,\"end\":67.775},{\"text\":\"while,\",\"start\":67.875,\"end\":68.195},{\"text\":\"every\",\"start\":68.676,\"end\":68.896},{\"text\":\"drop\",\"start\":69.016,\"end\":69.296},{\"text\":\"of\",\"start\":69.436,\"end\":69.476},{\"text\":\"the\",\"start\":69.577,\"end\":69.637},{\"text\":\"water\",\"start\":69.757,\"end\":70.077},{\"text\":\"will\",\"start\":70.157,\"end\":70.337},{\"text\":\"be\",\"start\":70.377,\"end\":70.437},{\"text\":\"gone.\",\"start\":70.537,\"end\":70.878}]"},{"start":71.36,"end":72.79,"transcript":"Try it and see!","wordTimings":"[{\"text\":\"Try\",\"start\":71.498,\"end\":71.739},{\"text\":\"it\",\"start\":71.899,\"end\":71.939},{\"text\":\"and\",\"start\":72.119,\"end\":72.199},{\"text\":\"see!\",\"start\":72.339,\"end\":72.679}]"}]}',N'shadowing',58,N'bootstrap',N'2026-12-10T23:57:02.3225475+07:00');
INSERT dictation.[practice_content_versions]([id],[content_id],[version_number],[fingerprint],[audio_sha256],[payload],[origin_module],[origin_lesson_id],[created_by],[created_at]) VALUES(N'8939B69C-42A1-4E69-AD6B-3E029FF2789A',N'5856C920-0BD2-4AE7-BD61-B52D0CA7FBA0',1,N'0525cff98f87e2e317a9c2c9e99ffb76dda9ddd926028af98179d353bb06f99b',N'df6fc5b75ced88c68b3ff35bdfd9cc6a273234d271e56a47bdc2600b3764dc36',N'{"title":"Daily Dictation 5 - A1 - Easy Learning English","description":null,"youtubeUrl":"https://www.youtube.com/watch?v=JK-3QW9NJfc","level":"A1","audioSha256":"df6fc5b75ced88c68b3ff35bdfd9cc6a273234d271e56a47bdc2600b3764dc36","sentences":[{"start":0.0,"end":9.76,"transcript":"Unit 5. Trees in the Forest","wordTimings":"[{\"text\":\"Unit\",\"start\":7.16,\"end\":7.34},{\"text\":\"5.\",\"start\":7.421,\"end\":7.781},{\"text\":\"Trees\",\"start\":8.221,\"end\":8.621},{\"text\":\"in\",\"start\":8.861,\"end\":8.901},{\"text\":\"the\",\"start\":8.961,\"end\":9.041},{\"text\":\"Forest\",\"start\":9.121,\"end\":9.522}]"},{"start":11.02,"end":14.21,"transcript":"There are many forests in North America.","wordTimings":"[{\"text\":\"There\",\"start\":11.502,\"end\":11.703},{\"text\":\"are\",\"start\":11.823,\"end\":11.903},{\"text\":\"many\",\"start\":12.003,\"end\":12.223},{\"text\":\"forests\",\"start\":12.383,\"end\":12.863},{\"text\":\"in\",\"start\":13.023,\"end\":13.063},{\"text\":\"North\",\"start\":13.143,\"end\":13.383},{\"text\":\"America.\",\"start\":13.463,\"end\":13.984}]"},{"start":14.74,"end":17.32,"transcript":"There are many trees in these forests.","wordTimings":"[{\"text\":\"There\",\"start\":14.824,\"end\":15.004},{\"text\":\"are\",\"start\":15.084,\"end\":15.164},{\"text\":\"many\",\"start\":15.244,\"end\":15.444},{\"text\":\"trees\",\"start\":15.584,\"end\":15.945},{\"text\":\"in\",\"start\":16.145,\"end\":16.185},{\"text\":\"these\",\"start\":16.265,\"end\":16.445},{\"text\":\"forests.\",\"start\":16.545,\"end\":17.145}]"},{"start":18.02,"end":21.8,"transcript":"Some of these trees are more than 200 feet tall.","wordTimings":"[{\"text\":\"Some\",\"start\":18.226,\"end\":18.446},{\"text\":\"of\",\"start\":18.486,\"end\":18.546},{\"text\":\"these\",\"start\":18.626,\"end\":18.806},{\"text\":\"trees\",\"start\":18.946,\"end\":19.266},{\"text\":\"are\",\"start\":19.546,\"end\":19.626},{\"text\":\"more\",\"start\":19.666,\"end\":19.826},{\"text\":\"than\",\"start\":19.866,\"end\":19.986},{\"text\":\"200\",\"start\":20.146,\"end\":20.867},{\"text\":\"feet\",\"start\":20.987,\"end\":21.207},{\"text\":\"tall.\",\"start\":21.287,\"end\":21.647}]"},{"start":22.47,"end":25.26,"transcript":"Some are over 500 years old.","wordTimings":"[{\"text\":\"Some\",\"start\":22.708,\"end\":22.968},{\"text\":\"are\",\"start\":23.048,\"end\":23.148},{\"text\":\"over\",\"start\":23.288,\"end\":23.448},{\"text\":\"500\",\"start\":23.628,\"end\":24.328},{\"text\":\"years\",\"start\":24.408,\"end\":24.669},{\"text\":\"old.\",\"start\":24.889,\"end\":25.049}]"},{"start":26.18,"end":29.24,"transcript":"Several kinds of trees grow in these forests.","wordTimings":"[{\"text\":\"Several\",\"start\":26.36,\"end\":26.72},{\"text\":\"kinds\",\"start\":26.8,\"end\":27.08},{\"text\":\"of\",\"start\":27.16,\"end\":27.2},{\"text\":\"trees\",\"start\":27.32,\"end\":27.641},{\"text\":\"grow\",\"start\":27.761,\"end\":28.021},{\"text\":\"in\",\"start\":28.101,\"end\":28.161},{\"text\":\"these\",\"start\":28.221,\"end\":28.381},{\"text\":\"forests.\",\"start\":28.481,\"end\":29.081}]"},{"start":29.6,"end":32.61,"transcript":"Fir, cedar, and pine are three.","wordTimings":"[{\"text\":\"Fir,\",\"start\":29.682,\"end\":29.942},{\"text\":\"cedar,\",\"start\":30.422,\"end\":30.782},{\"text\":\"and\",\"start\":31.183,\"end\":31.283},{\"text\":\"pine\",\"start\":31.383,\"end\":31.743},{\"text\":\"are\",\"start\":31.923,\"end\":32.003},{\"text\":\"three.\",\"start\":32.083,\"end\":32.383}]"},{"start":33.9,"end":36.56,"transcript":"These trees grow in different areas.","wordTimings":"[{\"text\":\"These\",\"start\":34.205,\"end\":34.425},{\"text\":\"trees\",\"start\":34.565,\"end\":34.885},{\"text\":\"grow\",\"start\":34.985,\"end\":35.225},{\"text\":\"in\",\"start\":35.325,\"end\":35.365},{\"text\":\"different\",\"start\":35.465,\"end\":35.805},{\"text\":\"areas.\",\"start\":35.946,\"end\":36.386}]"},{"start":37.14,"end":38.92,"transcript":"Some grow in forests.","wordTimings":"[{\"text\":\"Some\",\"start\":37.326,\"end\":37.586},{\"text\":\"grow\",\"start\":37.687,\"end\":37.887},{\"text\":\"in\",\"start\":37.987,\"end\":38.027},{\"text\":\"forests.\",\"start\":38.147,\"end\":38.767}]"},{"start":39.35,"end":41.28,"transcript":"Some grow on the mountains.","wordTimings":"[{\"text\":\"Some\",\"start\":39.528,\"end\":39.748},{\"text\":\"grow\",\"start\":39.828,\"end\":40.068},{\"text\":\"on\",\"start\":40.268,\"end\":40.308},{\"text\":\"the\",\"start\":40.368,\"end\":40.428},{\"text\":\"mountains.\",\"start\":40.508,\"end\":41.089}]"},{"start":42.17,"end":48.4,"transcript":"People who lived in this place long ago used these trees to make things out of wood.","wordTimings":"[{\"text\":\"People\",\"start\":42.259,\"end\":42.579},{\"text\":\"who\",\"start\":42.639,\"end\":42.739},{\"text\":\"lived\",\"start\":42.879,\"end\":43.14},{\"text\":\"in\",\"start\":43.2,\"end\":43.24},{\"text\":\"this\",\"start\":43.32,\"end\":43.48},{\"text\":\"place\",\"start\":43.62,\"end\":43.96},{\"text\":\"long\",\"start\":44.1,\"end\":44.36},{\"text\":\"ago\",\"start\":44.46,\"end\":44.72},{\"text\":\"used\",\"start\":45.541,\"end\":45.701},{\"text\":\"these\",\"start\":45.781,\"end\":46.021},{\"text\":\"trees\",\"start\":46.161,\"end\":46.521},{\"text\":\"to\",\"start\":46.621,\"end\":46.721},{\"text\":\"make\",\"start\":46.821,\"end\":47.021},{\"text\":\"things\",\"start\":47.122,\"end\":47.382},{\"text\":\"out\",\"start\":47.602,\"end\":47.682},{\"text\":\"of\",\"start\":47.762,\"end\":47.802},{\"text\":\"wood.\",\"start\":47.922,\"end\":48.222}]"},{"start":49.64,"end":53.42,"transcript":"Many of these trees are now in special areas.","wordTimings":"[{\"text\":\"Many\",\"start\":50.103,\"end\":50.383},{\"text\":\"of\",\"start\":50.463,\"end\":50.503},{\"text\":\"these\",\"start\":50.603,\"end\":50.823},{\"text\":\"trees\",\"start\":50.943,\"end\":51.263},{\"text\":\"are\",\"start\":51.484,\"end\":51.564},{\"text\":\"now\",\"start\":51.664,\"end\":51.904},{\"text\":\"in\",\"start\":52.024,\"end\":52.064},{\"text\":\"special\",\"start\":52.164,\"end\":52.584},{\"text\":\"areas.\",\"start\":52.744,\"end\":53.244}]"},{"start":54.29,"end":58.52,"transcript":"These areas are called forest reserves or national parks.","wordTimings":"[{\"text\":\"These\",\"start\":54.425,\"end\":54.685},{\"text\":\"areas\",\"start\":54.845,\"end\":55.225},{\"text\":\"are\",\"start\":55.405,\"end\":55.506},{\"text\":\"called\",\"start\":55.566,\"end\":55.806},{\"text\":\"forest\",\"start\":55.906,\"end\":56.246},{\"text\":\"reserves\",\"start\":56.326,\"end\":56.866},{\"text\":\"or\",\"start\":57.206,\"end\":57.286},{\"text\":\"national\",\"start\":57.406,\"end\":57.847},{\"text\":\"parks.\",\"start\":57.927,\"end\":58.327}]"},{"start":59.36,"end":62.43,"transcript":"Some parks charge a small entrance fee.","wordTimings":"[{\"text\":\"Some\",\"start\":59.547,\"end\":59.788},{\"text\":\"parks\",\"start\":59.868,\"end\":60.248},{\"text\":\"charge\",\"start\":60.408,\"end\":60.728},{\"text\":\"a\",\"start\":60.948,\"end\":60.968},{\"text\":\"small\",\"start\":61.068,\"end\":61.428},{\"text\":\"entrance\",\"start\":61.608,\"end\":61.949},{\"text\":\"fee.\",\"start\":62.029,\"end\":62.229}]"},{"start":63.25,"end":66.36,"transcript":"Visitors must pay the fee to enter the parks.","wordTimings":"[{\"text\":\"Visitors\",\"start\":63.421,\"end\":63.902},{\"text\":\"must\",\"start\":63.982,\"end\":64.142},{\"text\":\"pay\",\"start\":64.222,\"end\":64.403},{\"text\":\"the\",\"start\":64.483,\"end\":64.563},{\"text\":\"fee\",\"start\":64.663,\"end\":64.863},{\"text\":\"to\",\"start\":65.023,\"end\":65.124},{\"text\":\"enter\",\"start\":65.324,\"end\":65.564},{\"text\":\"the\",\"start\":65.624,\"end\":65.704},{\"text\":\"parks.\",\"start\":65.764,\"end\":66.165}]"},{"start":67.03,"end":70.51,"transcript":"Then they can walk among the beautiful old trees.","wordTimings":"[{\"text\":\"Then\",\"start\":67.166,\"end\":67.366},{\"text\":\"they\",\"start\":67.467,\"end\":67.607},{\"text\":\"can\",\"start\":67.667,\"end\":67.787},{\"text\":\"walk\",\"start\":67.947,\"end\":68.187},{\"text\":\"among\",\"start\":68.348,\"end\":68.608},{\"text\":\"the\",\"start\":68.728,\"end\":68.808},{\"text\":\"beautiful\",\"start\":68.908,\"end\":69.409},{\"text\":\"old\",\"start\":69.649,\"end\":69.769},{\"text\":\"trees.\",\"start\":69.89,\"end\":70.33}]"},{"start":71.17,"end":74.29,"transcript":"They must take care not to damage the trees.","wordTimings":"[{\"text\":\"They\",\"start\":71.291,\"end\":71.412},{\"text\":\"must\",\"start\":71.512,\"end\":71.732},{\"text\":\"take\",\"start\":71.812,\"end\":72.012},{\"text\":\"care\",\"start\":72.112,\"end\":72.373},{\"text\":\"not\",\"start\":72.513,\"end\":72.753},{\"text\":\"to\",\"start\":72.793,\"end\":72.913},{\"text\":\"damage\",\"start\":73.014,\"end\":73.434},{\"text\":\"the\",\"start\":73.554,\"end\":73.614},{\"text\":\"trees.\",\"start\":73.694,\"end\":74.115}]"},{"start":74.9,"end":77.718,"transcript":"We should all take care of forests.","wordTimings":"[{\"text\":\"We\",\"start\":75.036,\"end\":75.136},{\"text\":\"should\",\"start\":75.196,\"end\":75.376},{\"text\":\"all\",\"start\":75.657,\"end\":75.777},{\"text\":\"take\",\"start\":75.897,\"end\":76.137},{\"text\":\"care\",\"start\":76.238,\"end\":76.498},{\"text\":\"of\",\"start\":76.698,\"end\":76.738},{\"text\":\"forests.\",\"start\":76.898,\"end\":77.519}]"}]}',N'shadowing',55,N'bootstrap',N'2026-12-10T23:56:40.5575616+07:00');
INSERT dictation.[practice_content_versions]([id],[content_id],[version_number],[fingerprint],[audio_sha256],[payload],[origin_module],[origin_lesson_id],[created_by],[created_at]) VALUES(N'C36C27C5-5DAE-44C0-ACEC-3F094BFA1A8F',N'0A396773-B78F-4B79-849A-C884C92BFDA5',1,N'6bf0ea47e55320cc441f7adc17ba8c1bde3c7994d28f2c50c855e098ac0812ce',N'996ff5794117f642e1c4721927ce9cb2e9f528664f34ab1bbb90ea1cb1072d8d',N'{"title":"Daily Dictation 9 - A1 - Easy Learning English","description":null,"youtubeUrl":"https://www.youtube.com/watch?v=Q-fOAxUPZ1k","level":"A1","audioSha256":"996ff5794117f642e1c4721927ce9cb2e9f528664f34ab1bbb90ea1cb1072d8d","sentences":[{"start":0.0,"end":16.56,"transcript":"The Blue Sky Joe asked me something about science just now, but I didn''t know the answer.","wordTimings":"[{\"text\":\"The\",\"start\":8.52,\"end\":8.62},{\"text\":\"Blue\",\"start\":8.7,\"end\":8.941},{\"text\":\"Sky\",\"start\":9.021,\"end\":9.221},{\"text\":\"Joe\",\"start\":11.221,\"end\":11.542},{\"text\":\"asked\",\"start\":11.782,\"end\":11.942},{\"text\":\"me\",\"start\":11.982,\"end\":12.082},{\"text\":\"something\",\"start\":12.202,\"end\":12.602},{\"text\":\"about\",\"start\":12.682,\"end\":12.922},{\"text\":\"science\",\"start\":13.062,\"end\":13.482},{\"text\":\"just\",\"start\":13.562,\"end\":13.803},{\"text\":\"now,\",\"start\":13.903,\"end\":14.143},{\"text\":\"but\",\"start\":14.743,\"end\":14.863},{\"text\":\"I\",\"start\":14.943,\"end\":14.963},{\"text\":\"didn''t\",\"start\":15.083,\"end\":15.363},{\"text\":\"know\",\"start\":15.423,\"end\":15.563},{\"text\":\"the\",\"start\":15.663,\"end\":15.783},{\"text\":\"answer.\",\"start\":15.943,\"end\":16.264}]"},{"start":17.07,"end":19.62,"transcript":"I''m good at science. Ask me.","wordTimings":"[{\"text\":\"I''m\",\"start\":17.224,\"end\":17.404},{\"text\":\"good\",\"start\":17.564,\"end\":17.704},{\"text\":\"at\",\"start\":17.784,\"end\":17.824},{\"text\":\"science.\",\"start\":17.884,\"end\":18.364},{\"text\":\"Ask\",\"start\":18.865,\"end\":18.985},{\"text\":\"me.\",\"start\":19.145,\"end\":19.285}]"},{"start":19.91,"end":23.28,"transcript":"Okay. Why is the sky blue?","wordTimings":"[{\"text\":\"Okay.\",\"start\":20.285,\"end\":20.665},{\"text\":\"Why\",\"start\":21.526,\"end\":21.706},{\"text\":\"is\",\"start\":21.866,\"end\":21.926},{\"text\":\"the\",\"start\":21.986,\"end\":22.086},{\"text\":\"sky\",\"start\":22.166,\"end\":22.466},{\"text\":\"blue?\",\"start\":22.626,\"end\":22.986}]"},{"start":23.86,"end":26.25,"transcript":"I''ll explain it in a simple way.","wordTimings":"[{\"text\":\"I''ll\",\"start\":24.087,\"end\":24.227},{\"text\":\"explain\",\"start\":24.267,\"end\":24.827},{\"text\":\"it\",\"start\":24.947,\"end\":24.987},{\"text\":\"in\",\"start\":25.127,\"end\":25.167},{\"text\":\"a\",\"start\":25.267,\"end\":25.287},{\"text\":\"simple\",\"start\":25.467,\"end\":25.787},{\"text\":\"way.\",\"start\":25.867,\"end\":26.008}]"},{"start":26.72,"end":30.17,"transcript":"Light comes through the air from the sun in waves.","wordTimings":"[{\"text\":\"Light\",\"start\":26.908,\"end\":27.128},{\"text\":\"comes\",\"start\":27.308,\"end\":27.588},{\"text\":\"through\",\"start\":27.788,\"end\":27.988},{\"text\":\"the\",\"start\":28.188,\"end\":28.248},{\"text\":\"air\",\"start\":28.288,\"end\":28.369},{\"text\":\"from\",\"start\":28.549,\"end\":28.649},{\"text\":\"the\",\"start\":28.729,\"end\":28.809},{\"text\":\"sun\",\"start\":28.949,\"end\":29.149},{\"text\":\"in\",\"start\":29.369,\"end\":29.429},{\"text\":\"waves.\",\"start\":29.549,\"end\":29.829}]"},{"start":30.56,"end":33.41,"transcript":"The light is in many colors, right?","wordTimings":"[{\"text\":\"The\",\"start\":30.8,\"end\":30.9},{\"text\":\"light\",\"start\":30.98,\"end\":31.22},{\"text\":\"is\",\"start\":31.42,\"end\":31.48},{\"text\":\"in\",\"start\":31.581,\"end\":31.641},{\"text\":\"many\",\"start\":31.761,\"end\":31.981},{\"text\":\"colors,\",\"start\":32.101,\"end\":32.541},{\"text\":\"right?\",\"start\":32.841,\"end\":33.141}]"},{"start":33.56,"end":34.13,"transcript":"Right.","wordTimings":"[{\"text\":\"Right.\",\"start\":33.782,\"end\":34.002}]"},{"start":34.71,"end":38.11,"transcript":"Blue light waves are smaller than air molecules.","wordTimings":"[{\"text\":\"Blue\",\"start\":34.802,\"end\":35.122},{\"text\":\"light\",\"start\":35.262,\"end\":35.462},{\"text\":\"waves\",\"start\":35.583,\"end\":35.903},{\"text\":\"are\",\"start\":36.103,\"end\":36.203},{\"text\":\"smaller\",\"start\":36.303,\"end\":36.783},{\"text\":\"than\",\"start\":36.863,\"end\":36.983},{\"text\":\"air\",\"start\":37.103,\"end\":37.223},{\"text\":\"molecules.\",\"start\":37.283,\"end\":37.744}]"},{"start":38.41,"end":41.58,"transcript":"They sometimes get absorbed by these molecules.","wordTimings":"[{\"text\":\"They\",\"start\":38.544,\"end\":38.664},{\"text\":\"sometimes\",\"start\":38.804,\"end\":39.364},{\"text\":\"get\",\"start\":39.464,\"end\":39.605},{\"text\":\"absorbed\",\"start\":39.685,\"end\":40.165},{\"text\":\"by\",\"start\":40.245,\"end\":40.365},{\"text\":\"these\",\"start\":40.465,\"end\":40.625},{\"text\":\"molecules.\",\"start\":40.725,\"end\":41.145}]"},{"start":41.99,"end":42.8,"transcript":"Okay.","wordTimings":"[{\"text\":\"Okay.\",\"start\":42.286,\"end\":42.646}]"},{"start":43.09,"end":44.64,"transcript":"What happens then?","wordTimings":"[{\"text\":\"What\",\"start\":43.326,\"end\":43.486},{\"text\":\"happens\",\"start\":43.586,\"end\":43.967},{\"text\":\"then?\",\"start\":44.087,\"end\":44.327}]"},{"start":45.11,"end":48.94,"transcript":"Then the blue light waves scatter in many directions.","wordTimings":"[{\"text\":\"Then\",\"start\":45.307,\"end\":45.487},{\"text\":\"the\",\"start\":45.648,\"end\":45.728},{\"text\":\"blue\",\"start\":45.868,\"end\":46.148},{\"text\":\"light\",\"start\":46.248,\"end\":46.468},{\"text\":\"waves\",\"start\":46.588,\"end\":46.728},{\"text\":\"scatter\",\"start\":46.888,\"end\":47.588},{\"text\":\"in\",\"start\":47.669,\"end\":47.709},{\"text\":\"many\",\"start\":47.849,\"end\":48.069},{\"text\":\"directions.\",\"start\":48.149,\"end\":48.689}]"},{"start":49.32,"end":54.52,"transcript":"Your eyes see this blue light from above you after it leaves the air molecules.","wordTimings":"[{\"text\":\"Your\",\"start\":49.44,\"end\":49.6},{\"text\":\"eyes\",\"start\":49.74,\"end\":49.9},{\"text\":\"see\",\"start\":50.06,\"end\":50.2},{\"text\":\"this\",\"start\":50.3,\"end\":50.4},{\"text\":\"blue\",\"start\":50.52,\"end\":50.74},{\"text\":\"light\",\"start\":50.841,\"end\":51.081},{\"text\":\"from\",\"start\":51.201,\"end\":51.341},{\"text\":\"above\",\"start\":51.441,\"end\":51.721},{\"text\":\"you\",\"start\":51.801,\"end\":51.921},{\"text\":\"after\",\"start\":52.501,\"end\":52.701},{\"text\":\"it\",\"start\":52.781,\"end\":52.821},{\"text\":\"leaves\",\"start\":52.941,\"end\":53.222},{\"text\":\"the\",\"start\":53.282,\"end\":53.362},{\"text\":\"air\",\"start\":53.482,\"end\":53.602},{\"text\":\"molecules.\",\"start\":53.642,\"end\":54.242}]"},{"start":55.13,"end":57.91,"transcript":"So that is what makes the sky blue.","wordTimings":"[{\"text\":\"So\",\"start\":55.343,\"end\":55.463},{\"text\":\"that\",\"start\":55.643,\"end\":55.883},{\"text\":\"is\",\"start\":56.003,\"end\":56.063},{\"text\":\"what\",\"start\":56.143,\"end\":56.283},{\"text\":\"makes\",\"start\":56.383,\"end\":56.623},{\"text\":\"the\",\"start\":56.703,\"end\":56.803},{\"text\":\"sky\",\"start\":56.883,\"end\":57.163},{\"text\":\"blue.\",\"start\":57.303,\"end\":57.644}]"},{"start":58.36,"end":60.78,"transcript":"What happens to the other colors?","wordTimings":"[{\"text\":\"What\",\"start\":58.624,\"end\":58.784},{\"text\":\"happens\",\"start\":58.864,\"end\":59.264},{\"text\":\"to\",\"start\":59.344,\"end\":59.464},{\"text\":\"the\",\"start\":59.544,\"end\":59.624},{\"text\":\"other\",\"start\":59.785,\"end\":59.985},{\"text\":\"colors?\",\"start\":60.065,\"end\":60.525}]"},{"start":61.21,"end":63.98,"transcript":"They reflect off the things that they hit.","wordTimings":"[{\"text\":\"They\",\"start\":61.385,\"end\":61.545},{\"text\":\"reflect\",\"start\":61.685,\"end\":62.206},{\"text\":\"off\",\"start\":62.446,\"end\":62.546},{\"text\":\"the\",\"start\":62.646,\"end\":62.726},{\"text\":\"things\",\"start\":62.826,\"end\":63.106},{\"text\":\"that\",\"start\":63.166,\"end\":63.306},{\"text\":\"they\",\"start\":63.326,\"end\":63.446},{\"text\":\"hit.\",\"start\":63.526,\"end\":63.786}]"},{"start":64.37,"end":69.61,"transcript":"Your shirt is red because our eyes see the red light reflected from it.","wordTimings":"[{\"text\":\"Your\",\"start\":64.527,\"end\":64.727},{\"text\":\"shirt\",\"start\":64.907,\"end\":65.167},{\"text\":\"is\",\"start\":65.227,\"end\":65.327},{\"text\":\"red\",\"start\":65.427,\"end\":65.667},{\"text\":\"because\",\"start\":66.067,\"end\":66.387},{\"text\":\"our\",\"start\":66.668,\"end\":66.788},{\"text\":\"eyes\",\"start\":67.068,\"end\":67.228},{\"text\":\"see\",\"start\":67.408,\"end\":67.528},{\"text\":\"the\",\"start\":67.608,\"end\":67.688},{\"text\":\"red\",\"start\":67.808,\"end\":67.988},{\"text\":\"light\",\"start\":68.128,\"end\":68.368},{\"text\":\"reflected\",\"start\":68.528,\"end\":69.089},{\"text\":\"from\",\"start\":69.189,\"end\":69.349},{\"text\":\"it.\",\"start\":69.469,\"end\":69.509}]"},{"start":70.41,"end":73.501,"transcript":"Now I understand why the sky is blue.","wordTimings":"[{\"text\":\"Now\",\"start\":70.619,\"end\":70.879},{\"text\":\"I\",\"start\":71.099,\"end\":71.12},{\"text\":\"understand\",\"start\":71.28,\"end\":71.92},{\"text\":\"why\",\"start\":72.14,\"end\":72.26},{\"text\":\"the\",\"start\":72.34,\"end\":72.46},{\"text\":\"sky\",\"start\":72.54,\"end\":72.82},{\"text\":\"is\",\"start\":72.96,\"end\":73.04},{\"text\":\"blue.\",\"start\":73.161,\"end\":73.501}]"}]}',N'shadowing',59,N'bootstrap',N'2026-12-10T23:57:09.8737515+07:00');
INSERT dictation.[practice_content_versions]([id],[content_id],[version_number],[fingerprint],[audio_sha256],[payload],[origin_module],[origin_lesson_id],[created_by],[created_at]) VALUES(N'C5825093-3A9E-4B0D-831E-505BBFF3E085',N'C89408F2-7598-4D33-81B6-EE374CBC9102',1,N'8a14da7dab20c59a5f28ac636bd4163c6e313fb4182b51e16cd8dd287ce6167f',N'e11ecb02ac5aa2e203a6839123500ea137f69ae86611352a5769330e65a110e8',N'{"title":"Daily Dictation 10 - A1 - Easy Learning English","description":null,"youtubeUrl":"https://www.youtube.com/watch?v=EuiOS_NvFwE","level":"A1","audioSha256":"e11ecb02ac5aa2e203a6839123500ea137f69ae86611352a5769330e65a110e8","sentences":[{"start":0.0,"end":9.53,"transcript":"A new camera.","wordTimings":"[{\"text\":\"A\",\"start\":8.58,\"end\":8.6},{\"text\":\"new\",\"start\":8.7,\"end\":8.841},{\"text\":\"camera.\",\"start\":8.961,\"end\":9.361}]"},{"start":10.79,"end":13.59,"transcript":"I just bought a digital camera.","wordTimings":"[{\"text\":\"I\",\"start\":11.122,\"end\":11.142},{\"text\":\"just\",\"start\":11.322,\"end\":11.622},{\"text\":\"bought\",\"start\":11.822,\"end\":12.082},{\"text\":\"a\",\"start\":12.282,\"end\":12.302},{\"text\":\"digital\",\"start\":12.462,\"end\":12.862},{\"text\":\"camera.\",\"start\":13.002,\"end\":13.403}]"},{"start":13.75,"end":16.22,"transcript":"What is wrong with your old camera?","wordTimings":"[{\"text\":\"What\",\"start\":13.943,\"end\":14.143},{\"text\":\"is\",\"start\":14.263,\"end\":14.323},{\"text\":\"wrong\",\"start\":14.463,\"end\":14.743},{\"text\":\"with\",\"start\":14.843,\"end\":15.003},{\"text\":\"your\",\"start\":15.063,\"end\":15.243},{\"text\":\"old\",\"start\":15.343,\"end\":15.503},{\"text\":\"camera?\",\"start\":15.603,\"end\":16.044}]"},{"start":16.43,"end":22.12,"transcript":"Nothing. I bought this one because I want to store my pictures on my computer.","wordTimings":"[{\"text\":\"Nothing.\",\"start\":16.624,\"end\":16.984},{\"text\":\"I\",\"start\":17.584,\"end\":17.604},{\"text\":\"bought\",\"start\":17.704,\"end\":17.945},{\"text\":\"this\",\"start\":18.045,\"end\":18.205},{\"text\":\"one\",\"start\":18.385,\"end\":18.485},{\"text\":\"because\",\"start\":18.625,\"end\":18.965},{\"text\":\"I\",\"start\":19.205,\"end\":19.225},{\"text\":\"want\",\"start\":19.325,\"end\":19.505},{\"text\":\"to\",\"start\":19.585,\"end\":19.685},{\"text\":\"store\",\"start\":19.785,\"end\":20.125},{\"text\":\"my\",\"start\":20.206,\"end\":20.326},{\"text\":\"pictures\",\"start\":20.446,\"end\":20.906},{\"text\":\"on\",\"start\":21.266,\"end\":21.306},{\"text\":\"my\",\"start\":21.386,\"end\":21.486},{\"text\":\"computer.\",\"start\":21.566,\"end\":21.986}]"},{"start":22.177,"end":23.23,"transcript":"I see.","wordTimings":"[{\"text\":\"I\",\"start\":22.366,\"end\":22.386},{\"text\":\"see.\",\"start\":22.627,\"end\":22.887}]"},{"start":23.41,"end":28.96,"transcript":"I can also delete pictures that are not very good. I don''t have to print them.","wordTimings":"[{\"text\":\"I\",\"start\":23.587,\"end\":23.607},{\"text\":\"can\",\"start\":23.687,\"end\":23.807},{\"text\":\"also\",\"start\":24.007,\"end\":24.287},{\"text\":\"delete\",\"start\":24.467,\"end\":24.868},{\"text\":\"pictures\",\"start\":24.968,\"end\":25.428},{\"text\":\"that\",\"start\":25.528,\"end\":25.648},{\"text\":\"are\",\"start\":25.868,\"end\":25.948},{\"text\":\"not\",\"start\":26.088,\"end\":26.308},{\"text\":\"very\",\"start\":26.428,\"end\":26.648},{\"text\":\"good.\",\"start\":26.748,\"end\":26.948},{\"text\":\"I\",\"start\":27.569,\"end\":27.589},{\"text\":\"don''t\",\"start\":27.689,\"end\":27.909},{\"text\":\"have\",\"start\":27.969,\"end\":28.129},{\"text\":\"to\",\"start\":28.209,\"end\":28.289},{\"text\":\"print\",\"start\":28.369,\"end\":28.589},{\"text\":\"them.\",\"start\":28.629,\"end\":28.769}]"},{"start":29.11,"end":34.31,"transcript":"I like to print all my photos. That''s why I like the old cameras.","wordTimings":"[{\"text\":\"I\",\"start\":29.32,\"end\":29.34},{\"text\":\"like\",\"start\":29.52,\"end\":29.76},{\"text\":\"to\",\"start\":29.86,\"end\":29.96},{\"text\":\"print\",\"start\":30.08,\"end\":30.34},{\"text\":\"all\",\"start\":30.46,\"end\":30.58},{\"text\":\"my\",\"start\":30.64,\"end\":30.78},{\"text\":\"photos.\",\"start\":30.94,\"end\":31.421},{\"text\":\"That''s\",\"start\":31.961,\"end\":32.221},{\"text\":\"why\",\"start\":32.281,\"end\":32.441},{\"text\":\"I\",\"start\":32.621,\"end\":32.641},{\"text\":\"like\",\"start\":32.781,\"end\":32.981},{\"text\":\"the\",\"start\":33.101,\"end\":33.222},{\"text\":\"old\",\"start\":33.342,\"end\":33.462},{\"text\":\"cameras.\",\"start\":33.582,\"end\":34.102}]"},{"start":34.46,"end":39.74,"transcript":"Oh, you can print digital photos too. Many shops will print them for you.","wordTimings":"[{\"text\":\"Oh,\",\"start\":34.642,\"end\":34.722},{\"text\":\"you\",\"start\":34.902,\"end\":35.022},{\"text\":\"can\",\"start\":35.102,\"end\":35.242},{\"text\":\"print\",\"start\":35.423,\"end\":35.723},{\"text\":\"digital\",\"start\":35.923,\"end\":36.303},{\"text\":\"photos\",\"start\":36.403,\"end\":36.823},{\"text\":\"too.\",\"start\":36.923,\"end\":37.103},{\"text\":\"Many\",\"start\":37.624,\"end\":37.904},{\"text\":\"shops\",\"start\":38.044,\"end\":38.404},{\"text\":\"will\",\"start\":38.504,\"end\":38.684},{\"text\":\"print\",\"start\":38.744,\"end\":38.944},{\"text\":\"them\",\"start\":38.964,\"end\":39.124},{\"text\":\"for\",\"start\":39.224,\"end\":39.384},{\"text\":\"you.\",\"start\":39.444,\"end\":39.564}]"},{"start":39.87,"end":40.68,"transcript":"Really?","wordTimings":"[{\"text\":\"Really?\",\"start\":40.045,\"end\":40.465}]"},{"start":40.83,"end":45.4,"transcript":"Yes. You can even buy a good printer and do it from home.","wordTimings":"[{\"text\":\"Yes.\",\"start\":40.945,\"end\":41.245},{\"text\":\"You\",\"start\":41.705,\"end\":41.806},{\"text\":\"can\",\"start\":41.866,\"end\":42.026},{\"text\":\"even\",\"start\":42.266,\"end\":42.486},{\"text\":\"buy\",\"start\":42.586,\"end\":42.846},{\"text\":\"a\",\"start\":43.086,\"end\":43.106},{\"text\":\"good\",\"start\":43.206,\"end\":43.386},{\"text\":\"printer\",\"start\":43.486,\"end\":43.846},{\"text\":\"and\",\"start\":44.147,\"end\":44.227},{\"text\":\"do\",\"start\":44.427,\"end\":44.527},{\"text\":\"it\",\"start\":44.627,\"end\":44.687},{\"text\":\"from\",\"start\":44.747,\"end\":44.887},{\"text\":\"home.\",\"start\":44.987,\"end\":45.207}]"},{"start":45.5,"end":50.11,"transcript":"That seems easy. How do you store these digital pictures?","wordTimings":"[{\"text\":\"That\",\"start\":45.667,\"end\":45.847},{\"text\":\"seems\",\"start\":45.987,\"end\":46.268},{\"text\":\"easy.\",\"start\":46.428,\"end\":46.748},{\"text\":\"How\",\"start\":47.328,\"end\":47.508},{\"text\":\"do\",\"start\":47.608,\"end\":47.708},{\"text\":\"you\",\"start\":47.788,\"end\":47.908},{\"text\":\"store\",\"start\":48.028,\"end\":48.369},{\"text\":\"these\",\"start\":48.469,\"end\":48.649},{\"text\":\"digital\",\"start\":48.769,\"end\":49.189},{\"text\":\"pictures?\",\"start\":49.289,\"end\":49.849}]"},{"start":50.28,"end":55.43,"transcript":"You can store the pictures on your computer, but you might run out of space.","wordTimings":"[{\"text\":\"You\",\"start\":50.381,\"end\":50.502},{\"text\":\"can\",\"start\":50.562,\"end\":50.682},{\"text\":\"store\",\"start\":50.782,\"end\":51.082},{\"text\":\"the\",\"start\":51.202,\"end\":51.302},{\"text\":\"pictures\",\"start\":51.362,\"end\":51.823},{\"text\":\"on\",\"start\":52.043,\"end\":52.083},{\"text\":\"your\",\"start\":52.163,\"end\":52.303},{\"text\":\"computer,\",\"start\":52.383,\"end\":52.824},{\"text\":\"but\",\"start\":53.264,\"end\":53.525},{\"text\":\"you\",\"start\":53.645,\"end\":53.765},{\"text\":\"might\",\"start\":53.965,\"end\":54.185},{\"text\":\"run\",\"start\":54.285,\"end\":54.446},{\"text\":\"out\",\"start\":54.606,\"end\":54.706},{\"text\":\"of\",\"start\":54.766,\"end\":54.806},{\"text\":\"space.\",\"start\":54.926,\"end\":55.246}]"},{"start":55.79,"end":59.44,"transcript":"I save all the pictures I like on compact discs.","wordTimings":"[{\"text\":\"I\",\"start\":56.047,\"end\":56.067},{\"text\":\"save\",\"start\":56.227,\"end\":56.428},{\"text\":\"all\",\"start\":56.648,\"end\":56.768},{\"text\":\"the\",\"start\":56.828,\"end\":56.888},{\"text\":\"pictures\",\"start\":56.948,\"end\":57.329},{\"text\":\"I\",\"start\":57.549,\"end\":57.569},{\"text\":\"like\",\"start\":57.649,\"end\":57.869},{\"text\":\"on\",\"start\":58.189,\"end\":58.229},{\"text\":\"compact\",\"start\":58.41,\"end\":58.83},{\"text\":\"discs.\",\"start\":58.89,\"end\":59.13}]"},{"start":59.78,"end":63.83,"transcript":"You can store more than 700 photos on one CD.","wordTimings":"[{\"text\":\"You\",\"start\":59.891,\"end\":59.971},{\"text\":\"can\",\"start\":60.031,\"end\":60.131},{\"text\":\"store\",\"start\":60.231,\"end\":60.532},{\"text\":\"more\",\"start\":60.692,\"end\":60.872},{\"text\":\"than\",\"start\":60.932,\"end\":61.052},{\"text\":\"700\",\"start\":61.253,\"end\":61.993},{\"text\":\"photos\",\"start\":62.133,\"end\":62.534},{\"text\":\"on\",\"start\":62.794,\"end\":62.834},{\"text\":\"one\",\"start\":63.074,\"end\":63.174},{\"text\":\"CD.\",\"start\":63.235,\"end\":63.475}]"},{"start":64.01,"end":68.09,"transcript":"Great! Maybe I should get a digital camera too.","wordTimings":"[{\"text\":\"Great!\",\"start\":64.196,\"end\":64.636},{\"text\":\"Maybe\",\"start\":65.177,\"end\":65.497},{\"text\":\"I\",\"start\":65.697,\"end\":65.717},{\"text\":\"should\",\"start\":65.837,\"end\":66.037},{\"text\":\"get\",\"start\":66.118,\"end\":66.298},{\"text\":\"a\",\"start\":66.398,\"end\":66.418},{\"text\":\"digital\",\"start\":66.538,\"end\":66.958},{\"text\":\"camera\",\"start\":67.038,\"end\":67.419},{\"text\":\"too.\",\"start\":67.559,\"end\":67.999}]"}]}',N'shadowing',60,N'bootstrap',N'2026-12-10T23:57:15.8707183+07:00');
INSERT dictation.[practice_content_versions]([id],[content_id],[version_number],[fingerprint],[audio_sha256],[payload],[origin_module],[origin_lesson_id],[created_by],[created_at]) VALUES(N'B17E0957-4985-4F60-B14D-7E1847A9BDF3',N'F99C2EE6-2F12-41EE-B4C8-1CC60BFD19A0',1,N'8e80cf534bdd168e64274aa2a93c32d4df2088fb7f28f959843190e45cf5ed0a',N'e32f123738e96088761dd638610fefa09f5856a161894bbcfbd93d0ad36f8351',N'{"title":"Daily Dictation 2 - A1 - Easy Learning English","description":null,"youtubeUrl":"https://www.youtube.com/watch?v=63jF7oHSAhU","level":"A1","audioSha256":"e32f123738e96088761dd638610fefa09f5856a161894bbcfbd93d0ad36f8351","sentences":[{"start":0.0,"end":10.6,"transcript":"Unit 2. Let''s Recycle Hi, Jane.","wordTimings":"[{\"text\":\"Unit\",\"start\":6.36,\"end\":6.58},{\"text\":\"2.\",\"start\":6.66,\"end\":6.821},{\"text\":\"Let''s\",\"start\":7.501,\"end\":7.721},{\"text\":\"Recycle\",\"start\":7.801,\"end\":8.281},{\"text\":\"Hi,\",\"start\":9.922,\"end\":10.042},{\"text\":\"Jane.\",\"start\":10.162,\"end\":10.422}]"},{"start":10.78,"end":14.17,"transcript":"Have you heard about the new laws to help people recycle?","wordTimings":"[{\"text\":\"Have\",\"start\":10.862,\"end\":11.002},{\"text\":\"you\",\"start\":11.042,\"end\":11.162},{\"text\":\"heard\",\"start\":11.342,\"end\":11.523},{\"text\":\"about\",\"start\":11.583,\"end\":11.783},{\"text\":\"the\",\"start\":11.883,\"end\":11.983},{\"text\":\"new\",\"start\":12.063,\"end\":12.183},{\"text\":\"laws\",\"start\":12.283,\"end\":12.623},{\"text\":\"to\",\"start\":12.723,\"end\":12.843},{\"text\":\"help\",\"start\":12.943,\"end\":13.083},{\"text\":\"people\",\"start\":13.163,\"end\":13.443},{\"text\":\"recycle?\",\"start\":13.523,\"end\":14.024}]"},{"start":14.35,"end":19.37,"transcript":"I heard about them on the news last night. I don''t think I like them.","wordTimings":"[{\"text\":\"I\",\"start\":14.544,\"end\":14.564},{\"text\":\"heard\",\"start\":14.704,\"end\":14.904},{\"text\":\"about\",\"start\":14.984,\"end\":15.264},{\"text\":\"them\",\"start\":15.324,\"end\":15.504},{\"text\":\"on\",\"start\":15.664,\"end\":15.744},{\"text\":\"the\",\"start\":15.824,\"end\":15.924},{\"text\":\"news\",\"start\":16.004,\"end\":16.245},{\"text\":\"last\",\"start\":16.365,\"end\":16.605},{\"text\":\"night.\",\"start\":16.705,\"end\":16.965},{\"text\":\"I\",\"start\":17.605,\"end\":17.625},{\"text\":\"don''t\",\"start\":17.725,\"end\":17.945},{\"text\":\"think\",\"start\":18.045,\"end\":18.225},{\"text\":\"I\",\"start\":18.425,\"end\":18.445},{\"text\":\"like\",\"start\":18.626,\"end\":18.826},{\"text\":\"them.\",\"start\":18.926,\"end\":19.126}]"},{"start":19.59,"end":27.65,"transcript":"The government wants to keep the environment clean by recycling paper, metal, and glass instead of throwing these things away.","wordTimings":"[{\"text\":\"The\",\"start\":19.766,\"end\":19.846},{\"text\":\"government\",\"start\":19.966,\"end\":20.426},{\"text\":\"wants\",\"start\":20.526,\"end\":20.746},{\"text\":\"to\",\"start\":20.826,\"end\":20.927},{\"text\":\"keep\",\"start\":21.007,\"end\":21.167},{\"text\":\"the\",\"start\":21.307,\"end\":21.387},{\"text\":\"environment\",\"start\":21.447,\"end\":22.007},{\"text\":\"clean\",\"start\":22.167,\"end\":22.447},{\"text\":\"by\",\"start\":22.907,\"end\":23.027},{\"text\":\"recycling\",\"start\":23.107,\"end\":23.648},{\"text\":\"paper,\",\"start\":23.788,\"end\":24.188},{\"text\":\"metal,\",\"start\":24.448,\"end\":24.708},{\"text\":\"and\",\"start\":24.908,\"end\":24.988},{\"text\":\"glass\",\"start\":25.048,\"end\":25.428},{\"text\":\"instead\",\"start\":25.689,\"end\":26.009},{\"text\":\"of\",\"start\":26.049,\"end\":26.089},{\"text\":\"throwing\",\"start\":26.229,\"end\":26.569},{\"text\":\"these\",\"start\":26.629,\"end\":26.809},{\"text\":\"things\",\"start\":26.889,\"end\":27.129},{\"text\":\"away.\",\"start\":27.229,\"end\":27.489}]"},{"start":27.82,"end":33.36,"transcript":"But who wants to pay an extra 50 cents each time you buy a cup of coffee?","wordTimings":"[{\"text\":\"But\",\"start\":27.96,\"end\":28.12},{\"text\":\"who\",\"start\":28.2,\"end\":28.32},{\"text\":\"wants\",\"start\":28.46,\"end\":28.72},{\"text\":\"to\",\"start\":28.8,\"end\":28.88},{\"text\":\"pay\",\"start\":28.96,\"end\":29.16},{\"text\":\"an\",\"start\":29.24,\"end\":29.3},{\"text\":\"extra\",\"start\":29.42,\"end\":29.741},{\"text\":\"50\",\"start\":29.901,\"end\":30.261},{\"text\":\"cents\",\"start\":30.481,\"end\":30.801},{\"text\":\"each\",\"start\":31.121,\"end\":31.281},{\"text\":\"time\",\"start\":31.381,\"end\":31.601},{\"text\":\"you\",\"start\":31.681,\"end\":31.802},{\"text\":\"buy\",\"start\":31.902,\"end\":32.062},{\"text\":\"a\",\"start\":32.202,\"end\":32.222},{\"text\":\"cup\",\"start\":32.322,\"end\":32.482},{\"text\":\"of\",\"start\":32.602,\"end\":32.642},{\"text\":\"coffee?\",\"start\":32.742,\"end\":33.162}]"},{"start":33.66,"end":35.23,"transcript":"That''s a lot of money.","wordTimings":"[{\"text\":\"That''s\",\"start\":33.762,\"end\":33.982},{\"text\":\"a\",\"start\":34.083,\"end\":34.103},{\"text\":\"lot\",\"start\":34.223,\"end\":34.463},{\"text\":\"of\",\"start\":34.523,\"end\":34.563},{\"text\":\"money.\",\"start\":34.683,\"end\":34.983}]"},{"start":35.46,"end":39.92,"transcript":"50 cents? It''s only 5 cents extra for a paper cup.","wordTimings":"[{\"text\":\"50\",\"start\":35.643,\"end\":35.983},{\"text\":\"cents?\",\"start\":36.123,\"end\":36.484},{\"text\":\"It''s\",\"start\":36.924,\"end\":37.064},{\"text\":\"only\",\"start\":37.224,\"end\":37.424},{\"text\":\"5\",\"start\":37.564,\"end\":37.864},{\"text\":\"cents\",\"start\":37.944,\"end\":38.204},{\"text\":\"extra\",\"start\":38.364,\"end\":38.745},{\"text\":\"for\",\"start\":38.845,\"end\":38.965},{\"text\":\"a\",\"start\":39.025,\"end\":39.045},{\"text\":\"paper\",\"start\":39.125,\"end\":39.405},{\"text\":\"cup.\",\"start\":39.485,\"end\":39.625}]"},{"start":39.977,"end":42.224,"transcript":"I thought it was 50 cents.","wordTimings":"[{\"text\":\"I\",\"start\":40.205,\"end\":40.225},{\"text\":\"thought\",\"start\":40.365,\"end\":40.625},{\"text\":\"it\",\"start\":40.705,\"end\":40.745},{\"text\":\"was\",\"start\":40.846,\"end\":40.986},{\"text\":\"50\",\"start\":41.146,\"end\":41.546},{\"text\":\"cents.\",\"start\":41.666,\"end\":41.946}]"},{"start":42.236,"end":45.65,"transcript":"No, it''s only 5 cents. Don''t worry.","wordTimings":"[{\"text\":\"No,\",\"start\":42.446,\"end\":42.726},{\"text\":\"it''s\",\"start\":42.946,\"end\":43.067},{\"text\":\"only\",\"start\":43.227,\"end\":43.427},{\"text\":\"5\",\"start\":43.587,\"end\":43.887},{\"text\":\"cents.\",\"start\":43.987,\"end\":44.327},{\"text\":\"Don''t\",\"start\":44.907,\"end\":45.087},{\"text\":\"worry.\",\"start\":45.147,\"end\":45.428}]"},{"start":45.733,"end":49.009,"transcript":"And you can get your money back when you return the cup.","wordTimings":"[{\"text\":\"And\",\"start\":45.908,\"end\":45.988},{\"text\":\"you\",\"start\":46.108,\"end\":46.208},{\"text\":\"can\",\"start\":46.288,\"end\":46.388},{\"text\":\"get\",\"start\":46.468,\"end\":46.588},{\"text\":\"your\",\"start\":46.648,\"end\":46.808},{\"text\":\"money\",\"start\":46.888,\"end\":47.108},{\"text\":\"back\",\"start\":47.208,\"end\":47.448},{\"text\":\"when\",\"start\":47.589,\"end\":47.709},{\"text\":\"you\",\"start\":47.749,\"end\":47.829},{\"text\":\"return\",\"start\":47.929,\"end\":48.289},{\"text\":\"the\",\"start\":48.409,\"end\":48.489},{\"text\":\"cup.\",\"start\":48.549,\"end\":48.789}]"},{"start":49.051,"end":53.34,"transcript":"That''s fair. Well, maybe the government is right after all.","wordTimings":"[{\"text\":\"That''s\",\"start\":49.181,\"end\":49.462},{\"text\":\"fair.\",\"start\":49.582,\"end\":49.842},{\"text\":\"Well,\",\"start\":50.403,\"end\":50.683},{\"text\":\"maybe\",\"start\":50.823,\"end\":51.124},{\"text\":\"the\",\"start\":51.204,\"end\":51.284},{\"text\":\"government\",\"start\":51.404,\"end\":51.925},{\"text\":\"is\",\"start\":52.025,\"end\":52.085},{\"text\":\"right\",\"start\":52.225,\"end\":52.485},{\"text\":\"after\",\"start\":52.646,\"end\":52.906},{\"text\":\"all.\",\"start\":53.106,\"end\":53.206}]"},{"start":53.74,"end":58.02,"transcript":"I''ll return all the paper coffee cups I use from now on.","wordTimings":"[{\"text\":\"I''ll\",\"start\":53.907,\"end\":54.067},{\"text\":\"return\",\"start\":54.147,\"end\":54.508},{\"text\":\"all\",\"start\":54.828,\"end\":54.949},{\"text\":\"the\",\"start\":55.049,\"end\":55.129},{\"text\":\"paper\",\"start\":55.189,\"end\":55.529},{\"text\":\"coffee\",\"start\":55.649,\"end\":56.01},{\"text\":\"cups\",\"start\":56.09,\"end\":56.37},{\"text\":\"I\",\"start\":56.531,\"end\":56.551},{\"text\":\"use\",\"start\":56.811,\"end\":56.971},{\"text\":\"from\",\"start\":57.071,\"end\":57.211},{\"text\":\"now\",\"start\":57.332,\"end\":57.512},{\"text\":\"on.\",\"start\":57.772,\"end\":57.832}]"},{"start":58.17,"end":63.19,"transcript":"Good. We all need to recycle. It helps to keep the environment clean.","wordTimings":"[{\"text\":\"Good.\",\"start\":58.373,\"end\":58.613},{\"text\":\"We\",\"start\":59.094,\"end\":59.174},{\"text\":\"all\",\"start\":59.454,\"end\":59.614},{\"text\":\"need\",\"start\":59.735,\"end\":59.935},{\"text\":\"to\",\"start\":60.015,\"end\":60.135},{\"text\":\"recycle.\",\"start\":60.215,\"end\":60.596},{\"text\":\"It\",\"start\":61.176,\"end\":61.217},{\"text\":\"helps\",\"start\":61.277,\"end\":61.557},{\"text\":\"to\",\"start\":61.617,\"end\":61.697},{\"text\":\"keep\",\"start\":61.777,\"end\":61.957},{\"text\":\"the\",\"start\":62.038,\"end\":62.118},{\"text\":\"environment\",\"start\":62.178,\"end\":62.678},{\"text\":\"clean.\",\"start\":62.758,\"end\":63.019}]"}]}',N'shadowing',52,N'bootstrap',N'2026-12-10T23:56:21.1579699+07:00');
INSERT dictation.[practice_content_versions]([id],[content_id],[version_number],[fingerprint],[audio_sha256],[payload],[origin_module],[origin_lesson_id],[created_by],[created_at]) VALUES(N'7174EA6D-42E7-4F91-8D43-889F73F222AE',N'0918F444-1E66-4680-8BDF-0CF39ED0FAA6',1,N'443cc808d271e491c3fd734483ad797a45d3affd15aa9958248fd74806154ac6',N'1a7ff288f68342a83a21f0414012e1008a4728321f3291736ee48eff68b2efd3',N'{"title":"Daily Dictation 7 - A1 - Easy Learning English","description":null,"youtubeUrl":"https://www.youtube.com/watch?v=o144w5b11nA","level":"A1","audioSha256":"1a7ff288f68342a83a21f0414012e1008a4728321f3291736ee48eff68b2efd3","sentences":[{"start":0.0,"end":13.706,"transcript":"Cell Phone Messages I need to check my messages.","wordTimings":"[{\"text\":\"Cell\",\"start\":8.5,\"end\":8.72},{\"text\":\"Phone\",\"start\":8.821,\"end\":9.061},{\"text\":\"Messages\",\"start\":9.141,\"end\":9.641},{\"text\":\"I\",\"start\":11.562,\"end\":11.582},{\"text\":\"need\",\"start\":11.722,\"end\":11.942},{\"text\":\"to\",\"start\":12.042,\"end\":12.142},{\"text\":\"check\",\"start\":12.262,\"end\":12.482},{\"text\":\"my\",\"start\":12.602,\"end\":12.722},{\"text\":\"messages.\",\"start\":12.842,\"end\":13.423}]"},{"start":13.754,"end":18.14,"transcript":"How are you going to do that? We are in the middle of the freeway.","wordTimings":"[{\"text\":\"How\",\"start\":13.843,\"end\":14.043},{\"text\":\"are\",\"start\":14.243,\"end\":14.323},{\"text\":\"you\",\"start\":14.383,\"end\":14.463},{\"text\":\"going\",\"start\":14.563,\"end\":14.843},{\"text\":\"to\",\"start\":14.903,\"end\":15.003},{\"text\":\"do\",\"start\":15.144,\"end\":15.264},{\"text\":\"that?\",\"start\":15.384,\"end\":15.584},{\"text\":\"We\",\"start\":16.084,\"end\":16.184},{\"text\":\"are\",\"start\":16.344,\"end\":16.424},{\"text\":\"in\",\"start\":16.524,\"end\":16.564},{\"text\":\"the\",\"start\":16.644,\"end\":16.724},{\"text\":\"middle\",\"start\":16.824,\"end\":17.104},{\"text\":\"of\",\"start\":17.224,\"end\":17.265},{\"text\":\"the\",\"start\":17.365,\"end\":17.445},{\"text\":\"freeway.\",\"start\":17.525,\"end\":17.965}]"},{"start":18.223,"end":22.89,"transcript":"I''m going to use my cell phone. Haven''t you ever done that?","wordTimings":"[{\"text\":\"I''m\",\"start\":18.385,\"end\":18.485},{\"text\":\"going\",\"start\":18.605,\"end\":18.945},{\"text\":\"to\",\"start\":19.005,\"end\":19.105},{\"text\":\"use\",\"start\":19.345,\"end\":19.546},{\"text\":\"my\",\"start\":19.606,\"end\":19.706},{\"text\":\"cell\",\"start\":19.886,\"end\":20.126},{\"text\":\"phone.\",\"start\":20.226,\"end\":20.546},{\"text\":\"Haven''t\",\"start\":21.006,\"end\":21.346},{\"text\":\"you\",\"start\":21.406,\"end\":21.506},{\"text\":\"ever\",\"start\":21.767,\"end\":21.967},{\"text\":\"done\",\"start\":22.087,\"end\":22.307},{\"text\":\"that?\",\"start\":22.387,\"end\":22.667}]"},{"start":23.06,"end":27.45,"transcript":"No, I just use my cell phone to talk to other people.","wordTimings":"[{\"text\":\"No,\",\"start\":23.367,\"end\":23.547},{\"text\":\"I\",\"start\":24.208,\"end\":24.228},{\"text\":\"just\",\"start\":24.368,\"end\":24.608},{\"text\":\"use\",\"start\":24.868,\"end\":25.028},{\"text\":\"my\",\"start\":25.148,\"end\":25.268},{\"text\":\"cell\",\"start\":25.368,\"end\":25.588},{\"text\":\"phone\",\"start\":25.668,\"end\":25.869},{\"text\":\"to\",\"start\":25.989,\"end\":26.109},{\"text\":\"talk\",\"start\":26.249,\"end\":26.449},{\"text\":\"to\",\"start\":26.549,\"end\":26.649},{\"text\":\"other\",\"start\":26.769,\"end\":26.929},{\"text\":\"people.\",\"start\":26.969,\"end\":27.269}]"},{"start":27.59,"end":33.62,"transcript":"Now you can also use a cell phone to send and receive short text messages.","wordTimings":"[{\"text\":\"Now\",\"start\":27.78,\"end\":28.06},{\"text\":\"you\",\"start\":28.2,\"end\":28.32},{\"text\":\"can\",\"start\":28.4,\"end\":28.52},{\"text\":\"also\",\"start\":28.78,\"end\":29.1},{\"text\":\"use\",\"start\":29.34,\"end\":29.48},{\"text\":\"a\",\"start\":29.621,\"end\":29.641},{\"text\":\"cell\",\"start\":29.741,\"end\":29.981},{\"text\":\"phone\",\"start\":30.081,\"end\":30.381},{\"text\":\"to\",\"start\":30.661,\"end\":30.781},{\"text\":\"send\",\"start\":30.961,\"end\":31.281},{\"text\":\"and\",\"start\":31.401,\"end\":31.481},{\"text\":\"receive\",\"start\":31.561,\"end\":32.002},{\"text\":\"short\",\"start\":32.122,\"end\":32.382},{\"text\":\"text\",\"start\":32.502,\"end\":32.782},{\"text\":\"messages.\",\"start\":32.882,\"end\":33.382}]"},{"start":33.87,"end":35.48,"transcript":"It''s very useful.","wordTimings":"[{\"text\":\"It''s\",\"start\":34.022,\"end\":34.183},{\"text\":\"very\",\"start\":34.363,\"end\":34.703},{\"text\":\"useful.\",\"start\":34.903,\"end\":35.283}]"},{"start":35.68,"end":38.16,"transcript":"How do you send a message that way?","wordTimings":"[{\"text\":\"How\",\"start\":35.823,\"end\":36.003},{\"text\":\"do\",\"start\":36.143,\"end\":36.243},{\"text\":\"you\",\"start\":36.323,\"end\":36.424},{\"text\":\"send\",\"start\":36.564,\"end\":36.784},{\"text\":\"a\",\"start\":36.904,\"end\":36.924},{\"text\":\"message\",\"start\":37.024,\"end\":37.404},{\"text\":\"that\",\"start\":37.504,\"end\":37.704},{\"text\":\"way?\",\"start\":37.784,\"end\":37.964}]"},{"start":38.34,"end":42.59,"transcript":"I just use the keys on the phone to type a short message.","wordTimings":"[{\"text\":\"I\",\"start\":38.544,\"end\":38.564},{\"text\":\"just\",\"start\":38.705,\"end\":38.945},{\"text\":\"use\",\"start\":39.165,\"end\":39.325},{\"text\":\"the\",\"start\":39.445,\"end\":39.545},{\"text\":\"keys\",\"start\":39.645,\"end\":39.985},{\"text\":\"on\",\"start\":40.105,\"end\":40.145},{\"text\":\"the\",\"start\":40.225,\"end\":40.305},{\"text\":\"phone\",\"start\":40.385,\"end\":40.705},{\"text\":\"to\",\"start\":40.885,\"end\":41.006},{\"text\":\"type\",\"start\":41.106,\"end\":41.386},{\"text\":\"a\",\"start\":41.486,\"end\":41.506},{\"text\":\"short\",\"start\":41.586,\"end\":41.826},{\"text\":\"message.\",\"start\":41.966,\"end\":42.406}]"},{"start":42.95,"end":44.98,"transcript":"Then I press the send button.","wordTimings":"[{\"text\":\"Then\",\"start\":43.106,\"end\":43.307},{\"text\":\"I\",\"start\":43.447,\"end\":43.467},{\"text\":\"press\",\"start\":43.587,\"end\":43.807},{\"text\":\"the\",\"start\":43.927,\"end\":44.007},{\"text\":\"send\",\"start\":44.087,\"end\":44.387},{\"text\":\"button.\",\"start\":44.487,\"end\":44.767}]"},{"start":45.35,"end":47.94,"transcript":"It''s cheaper than making a phone call.","wordTimings":"[{\"text\":\"It''s\",\"start\":45.508,\"end\":45.648},{\"text\":\"cheaper\",\"start\":45.808,\"end\":46.228},{\"text\":\"than\",\"start\":46.308,\"end\":46.448},{\"text\":\"making\",\"start\":46.568,\"end\":46.928},{\"text\":\"a\",\"start\":47.048,\"end\":47.068},{\"text\":\"phone\",\"start\":47.148,\"end\":47.408},{\"text\":\"call.\",\"start\":47.508,\"end\":47.789}]"},{"start":48.07,"end":49.92,"transcript":"That''s a great idea.","wordTimings":"[{\"text\":\"That''s\",\"start\":48.209,\"end\":48.469},{\"text\":\"a\",\"start\":48.709,\"end\":48.729},{\"text\":\"great\",\"start\":48.809,\"end\":49.169},{\"text\":\"idea.\",\"start\":49.349,\"end\":49.689}]"},{"start":50.06,"end":53.25,"transcript":"You can save both time and money that way.","wordTimings":"[{\"text\":\"You\",\"start\":50.181,\"end\":50.281},{\"text\":\"can\",\"start\":50.361,\"end\":50.482},{\"text\":\"save\",\"start\":50.622,\"end\":50.882},{\"text\":\"both\",\"start\":51.142,\"end\":51.363},{\"text\":\"time\",\"start\":51.643,\"end\":51.943},{\"text\":\"and\",\"start\":52.123,\"end\":52.244},{\"text\":\"money\",\"start\":52.384,\"end\":52.584},{\"text\":\"that\",\"start\":52.664,\"end\":52.844},{\"text\":\"way.\",\"start\":52.924,\"end\":53.085}]"},{"start":53.35,"end":58.32,"transcript":"Right. All my friends usually send me text messages now.","wordTimings":"[{\"text\":\"Right.\",\"start\":53.525,\"end\":53.845},{\"text\":\"All\",\"start\":54.566,\"end\":54.686},{\"text\":\"my\",\"start\":54.767,\"end\":54.907},{\"text\":\"friends\",\"start\":55.067,\"end\":55.447},{\"text\":\"usually\",\"start\":55.688,\"end\":56.148},{\"text\":\"send\",\"start\":56.288,\"end\":56.549},{\"text\":\"me\",\"start\":56.629,\"end\":56.729},{\"text\":\"text\",\"start\":56.869,\"end\":57.169},{\"text\":\"messages\",\"start\":57.289,\"end\":57.79},{\"text\":\"now.\",\"start\":57.91,\"end\":58.13}]"},{"start":58.61,"end":62.23,"transcript":"Thanks for telling me about this. I''ll have to try it.","wordTimings":"[{\"text\":\"Thanks\",\"start\":58.711,\"end\":58.971},{\"text\":\"for\",\"start\":59.051,\"end\":59.192},{\"text\":\"telling\",\"start\":59.312,\"end\":59.632},{\"text\":\"me\",\"start\":59.692,\"end\":59.772},{\"text\":\"about\",\"start\":59.872,\"end\":60.133},{\"text\":\"this.\",\"start\":60.233,\"end\":60.433},{\"text\":\"I''ll\",\"start\":60.974,\"end\":61.134},{\"text\":\"have\",\"start\":61.194,\"end\":61.394},{\"text\":\"to\",\"start\":61.474,\"end\":61.554},{\"text\":\"try\",\"start\":61.634,\"end\":61.875},{\"text\":\"it.\",\"start\":61.955,\"end\":61.995}]"},{"start":62.281,"end":65.97,"transcript":"You''re welcome. I think you''ll find it useful.","wordTimings":"[{\"text\":\"You''re\",\"start\":62.395,\"end\":62.676},{\"text\":\"welcome.\",\"start\":62.816,\"end\":63.356},{\"text\":\"I\",\"start\":63.917,\"end\":63.937},{\"text\":\"think\",\"start\":64.077,\"end\":64.298},{\"text\":\"you''ll\",\"start\":64.358,\"end\":64.658},{\"text\":\"find\",\"start\":64.758,\"end\":65.018},{\"text\":\"it\",\"start\":65.139,\"end\":65.179},{\"text\":\"useful.\",\"start\":65.419,\"end\":65.799}]"}]}',N'shadowing',57,N'bootstrap',N'2026-12-10T23:56:55.5145169+07:00');
INSERT dictation.[practice_content_versions]([id],[content_id],[version_number],[fingerprint],[audio_sha256],[payload],[origin_module],[origin_lesson_id],[created_by],[created_at]) VALUES(N'0E696C72-5D90-421B-A5A4-AB190137236F',N'70CE0B0A-8030-4CE0-BABA-6ECFC036751E',1,N'366bf643a9a8781175500c2233e0fcd68bdb8b0e99b287358d7519e5b5ce06db',N'1e2e2d2bf5b19faecdb650a49b66f8c07f434834b94b290205d0acb35f5b0c77',N'{"title":"Daily Dictation 4 - A1 - Easy Learning English","description":null,"youtubeUrl":"https://www.youtube.com/watch?v=FJEMYPdPXKM","level":"A1","audioSha256":"1e2e2d2bf5b19faecdb650a49b66f8c07f434834b94b290205d0acb35f5b0c77","sentences":[{"start":0.0,"end":14.73,"transcript":"Unit 4. Birdwatching I want to go birdwatching tomorrow.","wordTimings":"[{\"text\":\"Unit\",\"start\":8.74,\"end\":8.94},{\"text\":\"4.\",\"start\":9.04,\"end\":9.221},{\"text\":\"Birdwatching\",\"start\":9.821,\"end\":10.561},{\"text\":\"I\",\"start\":12.362,\"end\":12.382},{\"text\":\"want\",\"start\":12.522,\"end\":12.722},{\"text\":\"to\",\"start\":12.782,\"end\":12.862},{\"text\":\"go\",\"start\":12.922,\"end\":13.022},{\"text\":\"birdwatching\",\"start\":13.202,\"end\":13.923},{\"text\":\"tomorrow.\",\"start\":14.003,\"end\":14.523}]"},{"start":15.12,"end":17.7,"transcript":"Do you know a good area for birds?","wordTimings":"[{\"text\":\"Do\",\"start\":15.203,\"end\":15.303},{\"text\":\"you\",\"start\":15.383,\"end\":15.503},{\"text\":\"know\",\"start\":15.623,\"end\":15.783},{\"text\":\"a\",\"start\":15.883,\"end\":15.903},{\"text\":\"good\",\"start\":16.004,\"end\":16.224},{\"text\":\"area\",\"start\":16.404,\"end\":16.704},{\"text\":\"for\",\"start\":16.804,\"end\":16.924},{\"text\":\"birds?\",\"start\":17.024,\"end\":17.484}]"},{"start":18.44,"end":20.83,"transcript":"There is a quiet park near here.","wordTimings":"[{\"text\":\"There\",\"start\":18.525,\"end\":18.765},{\"text\":\"is\",\"start\":18.785,\"end\":18.885},{\"text\":\"a\",\"start\":18.965,\"end\":18.985},{\"text\":\"quiet\",\"start\":19.205,\"end\":19.585},{\"text\":\"park\",\"start\":19.745,\"end\":19.985},{\"text\":\"near\",\"start\":20.165,\"end\":20.345},{\"text\":\"here.\",\"start\":20.485,\"end\":20.706}]"},{"start":21.12,"end":24.41,"transcript":"There are always many beautiful birds there.","wordTimings":"[{\"text\":\"There\",\"start\":21.206,\"end\":21.386},{\"text\":\"are\",\"start\":21.486,\"end\":21.566},{\"text\":\"always\",\"start\":21.806,\"end\":22.166},{\"text\":\"many\",\"start\":22.366,\"end\":22.606},{\"text\":\"beautiful\",\"start\":22.766,\"end\":23.347},{\"text\":\"birds\",\"start\":23.507,\"end\":23.847},{\"text\":\"there.\",\"start\":23.967,\"end\":24.247}]"},{"start":24.92,"end":28.93,"transcript":"Will I be able to see different types of birds in this area?","wordTimings":"[{\"text\":\"Will\",\"start\":25.047,\"end\":25.268},{\"text\":\"I\",\"start\":25.408,\"end\":25.428},{\"text\":\"be\",\"start\":25.568,\"end\":25.688},{\"text\":\"able\",\"start\":25.828,\"end\":26.028},{\"text\":\"to\",\"start\":26.088,\"end\":26.188},{\"text\":\"see\",\"start\":26.248,\"end\":26.388},{\"text\":\"different\",\"start\":26.528,\"end\":26.888},{\"text\":\"types\",\"start\":26.948,\"end\":27.208},{\"text\":\"of\",\"start\":27.308,\"end\":27.348},{\"text\":\"birds\",\"start\":27.468,\"end\":27.829},{\"text\":\"in\",\"start\":27.909,\"end\":27.949},{\"text\":\"this\",\"start\":28.049,\"end\":28.209},{\"text\":\"area?\",\"start\":28.369,\"end\":28.689}]"},{"start":29.36,"end":31.06,"transcript":"Yes, I think so.","wordTimings":"[{\"text\":\"Yes,\",\"start\":29.54,\"end\":29.8},{\"text\":\"I\",\"start\":30.24,\"end\":30.26},{\"text\":\"think\",\"start\":30.38,\"end\":30.58},{\"text\":\"so.\",\"start\":30.72,\"end\":30.86}]"},{"start":31.39,"end":37.07,"transcript":"If you use binoculars, you can see the birds even if they are far away.","wordTimings":"[{\"text\":\"If\",\"start\":31.561,\"end\":31.601},{\"text\":\"you\",\"start\":31.701,\"end\":31.801},{\"text\":\"use\",\"start\":32.021,\"end\":32.181},{\"text\":\"binoculars,\",\"start\":32.261,\"end\":33.101},{\"text\":\"you\",\"start\":33.622,\"end\":33.742},{\"text\":\"can\",\"start\":33.842,\"end\":34.002},{\"text\":\"see\",\"start\":34.202,\"end\":34.362},{\"text\":\"the\",\"start\":34.462,\"end\":34.562},{\"text\":\"birds\",\"start\":34.642,\"end\":35.002},{\"text\":\"even\",\"start\":35.442,\"end\":35.662},{\"text\":\"if\",\"start\":35.743,\"end\":35.783},{\"text\":\"they\",\"start\":35.883,\"end\":36.003},{\"text\":\"are\",\"start\":36.043,\"end\":36.143},{\"text\":\"far\",\"start\":36.223,\"end\":36.423},{\"text\":\"away.\",\"start\":36.543,\"end\":36.843}]"},{"start":37.56,"end":38.37,"transcript":"Great!","wordTimings":"[{\"text\":\"Great!\",\"start\":37.663,\"end\":38.084}]"},{"start":38.78,"end":42.66,"transcript":"I have a book about all the different types of birds.","wordTimings":"[{\"text\":\"I\",\"start\":39.044,\"end\":39.064},{\"text\":\"have\",\"start\":39.184,\"end\":39.364},{\"text\":\"a\",\"start\":39.424,\"end\":39.444},{\"text\":\"book\",\"start\":39.604,\"end\":39.864},{\"text\":\"about\",\"start\":40.164,\"end\":40.405},{\"text\":\"all\",\"start\":40.685,\"end\":40.805},{\"text\":\"the\",\"start\":40.885,\"end\":40.965},{\"text\":\"different\",\"start\":41.045,\"end\":41.385},{\"text\":\"types\",\"start\":41.465,\"end\":41.765},{\"text\":\"of\",\"start\":41.845,\"end\":41.885},{\"text\":\"birds.\",\"start\":41.985,\"end\":42.445}]"},{"start":43.16,"end":46.67,"transcript":"It seems as if you really like birdwatching.","wordTimings":"[{\"text\":\"It\",\"start\":43.346,\"end\":43.386},{\"text\":\"seems\",\"start\":43.606,\"end\":43.926},{\"text\":\"as\",\"start\":44.106,\"end\":44.166},{\"text\":\"if\",\"start\":44.326,\"end\":44.366},{\"text\":\"you\",\"start\":44.506,\"end\":44.626},{\"text\":\"really\",\"start\":44.826,\"end\":45.187},{\"text\":\"like\",\"start\":45.307,\"end\":45.547},{\"text\":\"birdwatching.\",\"start\":45.687,\"end\":46.507}]"},{"start":47.02,"end":48.38,"transcript":"Yes, I do.","wordTimings":"[{\"text\":\"Yes,\",\"start\":47.187,\"end\":47.528},{\"text\":\"I\",\"start\":47.708,\"end\":47.748},{\"text\":\"do.\",\"start\":47.868,\"end\":48.068}]"},{"start":48.92,"end":51.37,"transcript":"Would you like to come with me tomorrow?","wordTimings":"[{\"text\":\"Would\",\"start\":49.028,\"end\":49.208},{\"text\":\"you\",\"start\":49.248,\"end\":49.368},{\"text\":\"like\",\"start\":49.488,\"end\":49.648},{\"text\":\"to\",\"start\":49.728,\"end\":49.809},{\"text\":\"come\",\"start\":49.949,\"end\":50.149},{\"text\":\"with\",\"start\":50.189,\"end\":50.309},{\"text\":\"me\",\"start\":50.409,\"end\":50.489},{\"text\":\"tomorrow?\",\"start\":50.589,\"end\":51.149}]"},{"start":51.78,"end":53.06,"transcript":"No, thank you.","wordTimings":"[{\"text\":\"No,\",\"start\":52.0,\"end\":52.14},{\"text\":\"thank\",\"start\":52.32,\"end\":52.54},{\"text\":\"you.\",\"start\":52.64,\"end\":52.9}]"},{"start":53.28,"end":55.82,"transcript":"I think birdwatching is boring.","wordTimings":"[{\"text\":\"I\",\"start\":53.481,\"end\":53.501},{\"text\":\"think\",\"start\":53.661,\"end\":53.841},{\"text\":\"birdwatching\",\"start\":54.001,\"end\":54.841},{\"text\":\"is\",\"start\":54.941,\"end\":54.981},{\"text\":\"boring.\",\"start\":55.182,\"end\":55.582}]"},{"start":56.27,"end":57.74,"transcript":"That''s not true.","wordTimings":"[{\"text\":\"That''s\",\"start\":56.502,\"end\":56.782},{\"text\":\"not\",\"start\":56.862,\"end\":57.042},{\"text\":\"true.\",\"start\":57.162,\"end\":57.483}]"},{"start":57.99,"end":60.2,"transcript":"Birds are very interesting.","wordTimings":"[{\"text\":\"Birds\",\"start\":58.223,\"end\":58.543},{\"text\":\"are\",\"start\":58.623,\"end\":58.683},{\"text\":\"very\",\"start\":58.823,\"end\":59.183},{\"text\":\"interesting.\",\"start\":59.384,\"end\":59.984}]"},{"start":60.71,"end":63.1,"transcript":"Some birds have colorful feathers.","wordTimings":"[{\"text\":\"Some\",\"start\":60.904,\"end\":61.184},{\"text\":\"birds\",\"start\":61.244,\"end\":61.525},{\"text\":\"have\",\"start\":61.585,\"end\":61.745},{\"text\":\"colorful\",\"start\":61.865,\"end\":62.325},{\"text\":\"feathers.\",\"start\":62.445,\"end\":62.925}]"},{"start":63.62,"end":66.01,"transcript":"Some birds sing beautiful songs.","wordTimings":"[{\"text\":\"Some\",\"start\":63.826,\"end\":64.086},{\"text\":\"birds\",\"start\":64.126,\"end\":64.386},{\"text\":\"sing\",\"start\":64.426,\"end\":64.586},{\"text\":\"beautiful\",\"start\":64.686,\"end\":65.166},{\"text\":\"songs.\",\"start\":65.286,\"end\":65.827}]"},{"start":66.7,"end":70.47,"transcript":"Some birds make special nests to lay eggs in.","wordTimings":"[{\"text\":\"Some\",\"start\":66.887,\"end\":67.127},{\"text\":\"birds\",\"start\":67.207,\"end\":67.467},{\"text\":\"make\",\"start\":67.527,\"end\":67.687},{\"text\":\"special\",\"start\":67.767,\"end\":68.168},{\"text\":\"nests\",\"start\":68.288,\"end\":68.728},{\"text\":\"to\",\"start\":69.108,\"end\":69.228},{\"text\":\"lay\",\"start\":69.288,\"end\":69.468},{\"text\":\"eggs\",\"start\":69.728,\"end\":69.948},{\"text\":\"in.\",\"start\":70.129,\"end\":70.209}]"},{"start":70.94,"end":75.78,"transcript":"Really? Maybe I will go birdwatching one day after all.","wordTimings":"[{\"text\":\"Really?\",\"start\":71.165,\"end\":71.586},{\"text\":\"Maybe\",\"start\":72.268,\"end\":72.629},{\"text\":\"I\",\"start\":72.749,\"end\":72.769},{\"text\":\"will\",\"start\":72.95,\"end\":73.231},{\"text\":\"go\",\"start\":73.311,\"end\":73.431},{\"text\":\"birdwatching\",\"start\":73.552,\"end\":74.294},{\"text\":\"one\",\"start\":74.494,\"end\":74.615},{\"text\":\"day\",\"start\":74.675,\"end\":74.855},{\"text\":\"after\",\"start\":75.016,\"end\":75.257},{\"text\":\"all.\",\"start\":75.477,\"end\":75.678}]"}]}',N'shadowing',54,N'bootstrap',N'2026-12-10T23:56:34.2835590+07:00');
INSERT dictation.[practice_content_versions]([id],[content_id],[version_number],[fingerprint],[audio_sha256],[payload],[origin_module],[origin_lesson_id],[created_by],[created_at]) VALUES(N'894782C4-C829-43D2-95E5-B7C9B13A2063',N'3DFA84AA-5B34-4B79-9B0E-93976218B2BA',1,N'b27b243c0f77fe84f49bc84055327b508f9d563c030f03e1a1e5ea667e5fbc9b',N'18d485a97ae01b758fa4d4536ea414864a18861e360e0d6d9f8ba11f0b143356',N'{"title":"Daily Dictation 6 - A1 - Easy Learning English","description":null,"youtubeUrl":"https://www.youtube.com/watch?v=kmLcLxJ6SNE","level":"A1","audioSha256":"18d485a97ae01b758fa4d4536ea414864a18861e360e0d6d9f8ba11f0b143356","sentences":[{"start":0.0,"end":12.79,"transcript":"An Easy Way to Shop Hey, Steve!","wordTimings":"[{\"text\":\"An\",\"start\":8.56,\"end\":8.6},{\"text\":\"Easy\",\"start\":8.8,\"end\":9.061},{\"text\":\"Way\",\"start\":9.161,\"end\":9.341},{\"text\":\"to\",\"start\":9.461,\"end\":9.581},{\"text\":\"Shop\",\"start\":9.661,\"end\":9.881},{\"text\":\"Hey,\",\"start\":11.782,\"end\":12.162},{\"text\":\"Steve!\",\"start\":12.222,\"end\":12.642}]"},{"start":12.91,"end":15.32,"transcript":"Look at my new MP3 player!","wordTimings":"[{\"text\":\"Look\",\"start\":13.062,\"end\":13.242},{\"text\":\"at\",\"start\":13.362,\"end\":13.402},{\"text\":\"my\",\"start\":13.502,\"end\":13.602},{\"text\":\"new\",\"start\":13.742,\"end\":13.883},{\"text\":\"player!\",\"start\":13.963,\"end\":14.523}]"},{"start":15.54,"end":19.23,"transcript":"Wow! It looks cool! Where did you buy it?","wordTimings":"[{\"text\":\"Wow!\",\"start\":15.763,\"end\":16.123},{\"text\":\"It\",\"start\":16.444,\"end\":16.484},{\"text\":\"looks\",\"start\":16.544,\"end\":16.784},{\"text\":\"cool!\",\"start\":16.944,\"end\":17.304},{\"text\":\"Where\",\"start\":17.884,\"end\":18.084},{\"text\":\"did\",\"start\":18.144,\"end\":18.264},{\"text\":\"you\",\"start\":18.304,\"end\":18.404},{\"text\":\"buy\",\"start\":18.504,\"end\":18.744},{\"text\":\"it?\",\"start\":18.945,\"end\":19.005}]"},{"start":19.6,"end":23.17,"transcript":"I bought it online at an electronics website.","wordTimings":"[{\"text\":\"I\",\"start\":19.765,\"end\":19.785},{\"text\":\"bought\",\"start\":19.965,\"end\":20.225},{\"text\":\"it\",\"start\":20.325,\"end\":20.365},{\"text\":\"online\",\"start\":20.605,\"end\":21.125},{\"text\":\"at\",\"start\":21.386,\"end\":21.446},{\"text\":\"an\",\"start\":21.526,\"end\":21.586},{\"text\":\"electronics\",\"start\":21.666,\"end\":22.386},{\"text\":\"website.\",\"start\":22.466,\"end\":23.006}]"},{"start":23.71,"end":29.57,"transcript":"I''m not very good at using a computer. Is it hard to buy things online?","wordTimings":"[{\"text\":\"I''m\",\"start\":23.967,\"end\":24.087},{\"text\":\"not\",\"start\":24.187,\"end\":24.347},{\"text\":\"very\",\"start\":24.467,\"end\":24.727},{\"text\":\"good\",\"start\":24.887,\"end\":25.087},{\"text\":\"at\",\"start\":25.147,\"end\":25.187},{\"text\":\"using\",\"start\":25.427,\"end\":25.687},{\"text\":\"a\",\"start\":25.787,\"end\":25.807},{\"text\":\"computer.\",\"start\":25.867,\"end\":26.488},{\"text\":\"Is\",\"start\":27.248,\"end\":27.328},{\"text\":\"it\",\"start\":27.448,\"end\":27.488},{\"text\":\"hard\",\"start\":27.648,\"end\":27.888},{\"text\":\"to\",\"start\":27.968,\"end\":28.068},{\"text\":\"buy\",\"start\":28.148,\"end\":28.328},{\"text\":\"things\",\"start\":28.468,\"end\":28.729},{\"text\":\"online?\",\"start\":28.869,\"end\":29.389}]"},{"start":30.29,"end":37.55,"transcript":"It''s really easy. All you do is go to the website and choose the item you want to look at.","wordTimings":"[{\"text\":\"It''s\",\"start\":30.459,\"end\":30.619},{\"text\":\"really\",\"start\":30.78,\"end\":31.16},{\"text\":\"easy.\",\"start\":31.4,\"end\":31.7},{\"text\":\"All\",\"start\":32.48,\"end\":32.6},{\"text\":\"you\",\"start\":32.66,\"end\":32.781},{\"text\":\"do\",\"start\":32.961,\"end\":33.141},{\"text\":\"is\",\"start\":33.301,\"end\":33.421},{\"text\":\"go\",\"start\":33.561,\"end\":33.701},{\"text\":\"to\",\"start\":33.821,\"end\":33.921},{\"text\":\"the\",\"start\":34.001,\"end\":34.081},{\"text\":\"website\",\"start\":34.161,\"end\":34.742},{\"text\":\"and\",\"start\":35.142,\"end\":35.222},{\"text\":\"choose\",\"start\":35.322,\"end\":35.622},{\"text\":\"the\",\"start\":35.682,\"end\":35.782},{\"text\":\"item\",\"start\":35.962,\"end\":36.162},{\"text\":\"you\",\"start\":36.242,\"end\":36.342},{\"text\":\"want\",\"start\":36.462,\"end\":36.663},{\"text\":\"to\",\"start\":36.723,\"end\":36.843},{\"text\":\"look\",\"start\":36.903,\"end\":37.083},{\"text\":\"at.\",\"start\":37.323,\"end\":37.383}]"},{"start":37.94,"end":41.59,"transcript":"There are so many items to choose from on the website.","wordTimings":"[{\"text\":\"There\",\"start\":38.023,\"end\":38.183},{\"text\":\"are\",\"start\":38.263,\"end\":38.343},{\"text\":\"so\",\"start\":38.543,\"end\":38.704},{\"text\":\"many\",\"start\":38.844,\"end\":39.044},{\"text\":\"items\",\"start\":39.304,\"end\":39.604},{\"text\":\"to\",\"start\":39.684,\"end\":39.784},{\"text\":\"choose\",\"start\":39.904,\"end\":40.224},{\"text\":\"from\",\"start\":40.324,\"end\":40.504},{\"text\":\"on\",\"start\":40.645,\"end\":40.705},{\"text\":\"the\",\"start\":40.785,\"end\":40.865},{\"text\":\"website.\",\"start\":40.925,\"end\":41.485}]"},{"start":42.15,"end":46.98,"transcript":"After you choose what you want to buy, you click on the checkout button.","wordTimings":"[{\"text\":\"After\",\"start\":42.345,\"end\":42.585},{\"text\":\"you\",\"start\":42.646,\"end\":42.766},{\"text\":\"choose\",\"start\":42.906,\"end\":43.226},{\"text\":\"what\",\"start\":43.306,\"end\":43.426},{\"text\":\"you\",\"start\":43.526,\"end\":43.606},{\"text\":\"want\",\"start\":43.706,\"end\":43.906},{\"text\":\"to\",\"start\":43.966,\"end\":44.046},{\"text\":\"buy,\",\"start\":44.126,\"end\":44.366},{\"text\":\"you\",\"start\":44.927,\"end\":45.027},{\"text\":\"click\",\"start\":45.187,\"end\":45.407},{\"text\":\"on\",\"start\":45.567,\"end\":45.607},{\"text\":\"the\",\"start\":45.707,\"end\":45.787},{\"text\":\"checkout\",\"start\":45.907,\"end\":46.347},{\"text\":\"button.\",\"start\":46.467,\"end\":46.788}]"},{"start":47.87,"end":49.77,"transcript":"That does seem easy.","wordTimings":"[{\"text\":\"That\",\"start\":48.028,\"end\":48.228},{\"text\":\"does\",\"start\":48.388,\"end\":48.689},{\"text\":\"seem\",\"start\":48.789,\"end\":49.029},{\"text\":\"easy.\",\"start\":49.189,\"end\":49.529}]"},{"start":50.08,"end":55.08,"transcript":"Yes, it is. It only takes about a week for your item to come.","wordTimings":"[{\"text\":\"Yes,\",\"start\":50.24,\"end\":50.501},{\"text\":\"it\",\"start\":50.701,\"end\":50.741},{\"text\":\"is.\",\"start\":50.921,\"end\":51.001},{\"text\":\"It\",\"start\":51.702,\"end\":51.762},{\"text\":\"only\",\"start\":51.902,\"end\":52.122},{\"text\":\"takes\",\"start\":52.282,\"end\":52.563},{\"text\":\"about\",\"start\":52.703,\"end\":53.023},{\"text\":\"a\",\"start\":53.063,\"end\":53.083},{\"text\":\"week\",\"start\":53.243,\"end\":53.424},{\"text\":\"for\",\"start\":53.644,\"end\":53.764},{\"text\":\"your\",\"start\":53.824,\"end\":53.964},{\"text\":\"item\",\"start\":54.124,\"end\":54.325},{\"text\":\"to\",\"start\":54.425,\"end\":54.485},{\"text\":\"come.\",\"start\":54.605,\"end\":54.885}]"},{"start":55.39,"end":60.65,"transcript":"Of course, if you are in a hurry, you can pay more to get it sent faster.","wordTimings":"[{\"text\":\"Of\",\"start\":55.546,\"end\":55.586},{\"text\":\"course,\",\"start\":55.666,\"end\":55.946},{\"text\":\"if\",\"start\":56.467,\"end\":56.507},{\"text\":\"you\",\"start\":56.587,\"end\":56.687},{\"text\":\"are\",\"start\":56.807,\"end\":56.907},{\"text\":\"in\",\"start\":57.007,\"end\":57.047},{\"text\":\"a\",\"start\":57.128,\"end\":57.148},{\"text\":\"hurry,\",\"start\":57.248,\"end\":57.528},{\"text\":\"you\",\"start\":57.968,\"end\":58.089},{\"text\":\"can\",\"start\":58.149,\"end\":58.289},{\"text\":\"pay\",\"start\":58.389,\"end\":58.569},{\"text\":\"more\",\"start\":58.709,\"end\":59.03},{\"text\":\"to\",\"start\":59.17,\"end\":59.25},{\"text\":\"get\",\"start\":59.31,\"end\":59.45},{\"text\":\"it\",\"start\":59.51,\"end\":59.55},{\"text\":\"sent\",\"start\":59.69,\"end\":59.89},{\"text\":\"faster.\",\"start\":59.991,\"end\":60.291}]"},{"start":61.31,"end":64.12,"transcript":"Do you pay for the item when it comes?","wordTimings":"[{\"text\":\"Do\",\"start\":61.492,\"end\":61.592},{\"text\":\"you\",\"start\":61.672,\"end\":61.772},{\"text\":\"pay\",\"start\":61.892,\"end\":62.093},{\"text\":\"for\",\"start\":62.213,\"end\":62.333},{\"text\":\"the\",\"start\":62.433,\"end\":62.513},{\"text\":\"item\",\"start\":62.733,\"end\":62.954},{\"text\":\"when\",\"start\":63.034,\"end\":63.174},{\"text\":\"it\",\"start\":63.254,\"end\":63.294},{\"text\":\"comes?\",\"start\":63.454,\"end\":63.875}]"},{"start":64.38,"end":68.49,"transcript":"No, you have to pay for it online with a credit card.","wordTimings":"[{\"text\":\"No,\",\"start\":64.615,\"end\":64.796},{\"text\":\"you\",\"start\":65.256,\"end\":65.356},{\"text\":\"have\",\"start\":65.476,\"end\":65.656},{\"text\":\"to\",\"start\":65.736,\"end\":65.797},{\"text\":\"pay\",\"start\":65.957,\"end\":66.197},{\"text\":\"for\",\"start\":66.297,\"end\":66.437},{\"text\":\"it\",\"start\":66.537,\"end\":66.577},{\"text\":\"online\",\"start\":66.818,\"end\":67.298},{\"text\":\"with\",\"start\":67.378,\"end\":67.518},{\"text\":\"a\",\"start\":67.558,\"end\":67.578},{\"text\":\"credit\",\"start\":67.679,\"end\":67.959},{\"text\":\"card.\",\"start\":68.059,\"end\":68.279}]"}]}',N'shadowing',56,N'bootstrap',N'2026-12-10T23:56:47.7519838+07:00');
INSERT dictation.[practice_content_versions]([id],[content_id],[version_number],[fingerprint],[audio_sha256],[payload],[origin_module],[origin_lesson_id],[created_by],[created_at]) VALUES(N'CE42B6C3-9D60-44AE-974D-FA7CBDEE6372',N'6F2C8F97-7A84-4E33-85EE-DAD8BD511C57',1,N'2486631f8d1162220e66970caabf2b932efbfb5533ddf41542eb42ca606e3318',N'3164a5c8ccc77b36c1df790e67f2b59741cefaba2c1f22cf273342b6d701e542',N'{"title":"Daily Dictation 3 - A1 - Easy Learning English","description":null,"youtubeUrl":"https://www.youtube.com/watch?v=pae_jccWYnA","level":"A1","audioSha256":"3164a5c8ccc77b36c1df790e67f2b59741cefaba2c1f22cf273342b6d701e542","sentences":[{"start":0.0,"end":11.08,"transcript":"Unit 3. Growing Roses","wordTimings":"[{\"text\":\"Unit\",\"start\":8.86,\"end\":9.08},{\"text\":\"3.\",\"start\":9.14,\"end\":9.32},{\"text\":\"Growing\",\"start\":9.941,\"end\":10.301},{\"text\":\"Roses\",\"start\":10.401,\"end\":10.881}]"},{"start":12.36,"end":13.95,"transcript":"Excuse me, ma''am.","wordTimings":"[{\"text\":\"Excuse\",\"start\":12.762,\"end\":13.182},{\"text\":\"me,\",\"start\":13.282,\"end\":13.382},{\"text\":\"ma''am.\",\"start\":13.482,\"end\":13.742}]"},{"start":14.17,"end":16.88,"transcript":"I have a problem with my rose bush.","wordTimings":"[{\"text\":\"I\",\"start\":14.343,\"end\":14.363},{\"text\":\"have\",\"start\":14.463,\"end\":14.683},{\"text\":\"a\",\"start\":14.843,\"end\":14.863},{\"text\":\"problem\",\"start\":14.963,\"end\":15.483},{\"text\":\"with\",\"start\":15.643,\"end\":15.783},{\"text\":\"my\",\"start\":15.903,\"end\":16.003},{\"text\":\"rose\",\"start\":16.123,\"end\":16.403},{\"text\":\"bush.\",\"start\":16.463,\"end\":16.684}]"},{"start":17.11,"end":23.49,"transcript":"It used to produce a lot of pink roses, but now it doesn''t produce any flowers at all.","wordTimings":"[{\"text\":\"It\",\"start\":17.244,\"end\":17.284},{\"text\":\"used\",\"start\":17.504,\"end\":17.664},{\"text\":\"to\",\"start\":17.744,\"end\":17.844},{\"text\":\"produce\",\"start\":17.984,\"end\":18.324},{\"text\":\"a\",\"start\":18.584,\"end\":18.624},{\"text\":\"lot\",\"start\":18.724,\"end\":18.905},{\"text\":\"of\",\"start\":19.005,\"end\":19.045},{\"text\":\"pink\",\"start\":19.185,\"end\":19.385},{\"text\":\"roses,\",\"start\":19.485,\"end\":19.865},{\"text\":\"but\",\"start\":20.405,\"end\":20.585},{\"text\":\"now\",\"start\":20.725,\"end\":20.925},{\"text\":\"it\",\"start\":21.045,\"end\":21.085},{\"text\":\"doesn''t\",\"start\":21.185,\"end\":21.506},{\"text\":\"produce\",\"start\":21.606,\"end\":21.966},{\"text\":\"any\",\"start\":22.126,\"end\":22.306},{\"text\":\"flowers\",\"start\":22.406,\"end\":22.846},{\"text\":\"at\",\"start\":23.006,\"end\":23.046},{\"text\":\"all.\",\"start\":23.186,\"end\":23.306}]"},{"start":23.58,"end":29.67,"transcript":"I see. That does seem like a problem. Do the leaves on the plant look healthy?","wordTimings":"[{\"text\":\"I\",\"start\":23.787,\"end\":23.807},{\"text\":\"see.\",\"start\":24.047,\"end\":24.267},{\"text\":\"That\",\"start\":24.807,\"end\":24.987},{\"text\":\"does\",\"start\":25.107,\"end\":25.327},{\"text\":\"seem\",\"start\":25.487,\"end\":25.687},{\"text\":\"like\",\"start\":25.827,\"end\":26.008},{\"text\":\"a\",\"start\":26.088,\"end\":26.128},{\"text\":\"problem.\",\"start\":26.188,\"end\":26.668},{\"text\":\"Do\",\"start\":27.228,\"end\":27.328},{\"text\":\"the\",\"start\":27.468,\"end\":27.548},{\"text\":\"leaves\",\"start\":27.648,\"end\":27.988},{\"text\":\"on\",\"start\":28.128,\"end\":28.188},{\"text\":\"the\",\"start\":28.288,\"end\":28.369},{\"text\":\"plant\",\"start\":28.429,\"end\":28.729},{\"text\":\"look\",\"start\":28.849,\"end\":29.009},{\"text\":\"healthy?\",\"start\":29.069,\"end\":29.469}]"},{"start":29.82,"end":36.99,"transcript":"Not really. The leaves used to be very green. Now most of them have turned brown.","wordTimings":"[{\"text\":\"Not\",\"start\":30.06,\"end\":30.32},{\"text\":\"really.\",\"start\":30.46,\"end\":30.82},{\"text\":\"The\",\"start\":31.541,\"end\":31.641},{\"text\":\"leaves\",\"start\":31.701,\"end\":32.001},{\"text\":\"used\",\"start\":32.321,\"end\":32.481},{\"text\":\"to\",\"start\":32.541,\"end\":32.661},{\"text\":\"be\",\"start\":32.801,\"end\":32.921},{\"text\":\"very\",\"start\":33.161,\"end\":33.421},{\"text\":\"green.\",\"start\":33.501,\"end\":33.781},{\"text\":\"Now\",\"start\":34.402,\"end\":34.662},{\"text\":\"most\",\"start\":34.922,\"end\":35.162},{\"text\":\"of\",\"start\":35.262,\"end\":35.302},{\"text\":\"them\",\"start\":35.382,\"end\":35.522},{\"text\":\"have\",\"start\":35.702,\"end\":36.022},{\"text\":\"turned\",\"start\":36.062,\"end\":36.323},{\"text\":\"brown.\",\"start\":36.443,\"end\":36.723}]"},{"start":37.08,"end":40.98,"transcript":"Well, I think your rose bush needs some fertilizer.","wordTimings":"[{\"text\":\"Well,\",\"start\":37.283,\"end\":37.563},{\"text\":\"I\",\"start\":37.843,\"end\":37.863},{\"text\":\"think\",\"start\":38.023,\"end\":38.223},{\"text\":\"your\",\"start\":38.303,\"end\":38.464},{\"text\":\"rose\",\"start\":38.564,\"end\":38.864},{\"text\":\"bush\",\"start\":38.964,\"end\":39.204},{\"text\":\"needs\",\"start\":39.344,\"end\":39.624},{\"text\":\"some\",\"start\":39.704,\"end\":39.864},{\"text\":\"fertilizer.\",\"start\":39.984,\"end\":40.744}]"},{"start":41.15,"end":45.25,"transcript":"OK. What sort of fertilizer do you think I should use?","wordTimings":"[{\"text\":\"OK.\",\"start\":41.305,\"end\":41.405},{\"text\":\"What\",\"start\":42.265,\"end\":42.425},{\"text\":\"sort\",\"start\":42.545,\"end\":42.745},{\"text\":\"of\",\"start\":42.845,\"end\":42.885},{\"text\":\"fertilizer\",\"start\":43.005,\"end\":43.626},{\"text\":\"do\",\"start\":43.846,\"end\":43.926},{\"text\":\"you\",\"start\":44.026,\"end\":44.106},{\"text\":\"think\",\"start\":44.186,\"end\":44.346},{\"text\":\"I\",\"start\":44.486,\"end\":44.526},{\"text\":\"should\",\"start\":44.606,\"end\":44.786},{\"text\":\"use?\",\"start\":44.926,\"end\":45.086}]"},{"start":45.46,"end":51.83,"transcript":"This liquid fertilizer is very good. It will help make your rose leaves green again.","wordTimings":"[{\"text\":\"This\",\"start\":45.627,\"end\":45.767},{\"text\":\"liquid\",\"start\":45.987,\"end\":46.367},{\"text\":\"fertilizer\",\"start\":46.467,\"end\":47.207},{\"text\":\"is\",\"start\":47.347,\"end\":47.407},{\"text\":\"very\",\"start\":47.547,\"end\":47.848},{\"text\":\"good.\",\"start\":47.948,\"end\":48.228},{\"text\":\"It\",\"start\":48.908,\"end\":48.968},{\"text\":\"will\",\"start\":49.048,\"end\":49.248},{\"text\":\"help\",\"start\":49.308,\"end\":49.508},{\"text\":\"make\",\"start\":49.668,\"end\":49.888},{\"text\":\"your\",\"start\":49.928,\"end\":50.089},{\"text\":\"rose\",\"start\":50.189,\"end\":50.469},{\"text\":\"leaves\",\"start\":50.589,\"end\":50.889},{\"text\":\"green\",\"start\":50.989,\"end\":51.269},{\"text\":\"again.\",\"start\":51.349,\"end\":51.609}]"},{"start":52.24,"end":59.09,"transcript":"Then the plant should produce roses quite soon. The fertilizer costs about $10.","wordTimings":"[{\"text\":\"Then\",\"start\":52.401,\"end\":52.581},{\"text\":\"the\",\"start\":52.682,\"end\":52.762},{\"text\":\"plant\",\"start\":52.842,\"end\":53.142},{\"text\":\"should\",\"start\":53.262,\"end\":53.502},{\"text\":\"produce\",\"start\":53.582,\"end\":53.963},{\"text\":\"roses\",\"start\":54.083,\"end\":54.523},{\"text\":\"quite\",\"start\":54.664,\"end\":54.924},{\"text\":\"soon.\",\"start\":55.044,\"end\":55.304},{\"text\":\"The\",\"start\":55.945,\"end\":56.065},{\"text\":\"fertilizer\",\"start\":56.165,\"end\":56.966},{\"text\":\"costs\",\"start\":57.106,\"end\":57.487},{\"text\":\"about\",\"start\":57.607,\"end\":57.887},{\"text\":\"$10.\",\"start\":58.007,\"end\":58.828}]"},{"start":59.3,"end":62.67,"transcript":"How long will it take for my rose bush to recover?","wordTimings":"[{\"text\":\"How\",\"start\":59.469,\"end\":59.609},{\"text\":\"long\",\"start\":59.709,\"end\":59.969},{\"text\":\"will\",\"start\":60.089,\"end\":60.249},{\"text\":\"it\",\"start\":60.329,\"end\":60.39},{\"text\":\"take\",\"start\":60.47,\"end\":60.71},{\"text\":\"for\",\"start\":60.85,\"end\":61.03},{\"text\":\"my\",\"start\":61.13,\"end\":61.27},{\"text\":\"rose\",\"start\":61.371,\"end\":61.591},{\"text\":\"bush\",\"start\":61.651,\"end\":61.851},{\"text\":\"to\",\"start\":61.931,\"end\":62.031},{\"text\":\"recover?\",\"start\":62.111,\"end\":62.512}]"},{"start":62.77,"end":64.8,"transcript":"About two weeks, I think.","wordTimings":"[{\"text\":\"About\",\"start\":62.952,\"end\":63.252},{\"text\":\"two\",\"start\":63.373,\"end\":63.553},{\"text\":\"weeks,\",\"start\":63.713,\"end\":64.033},{\"text\":\"I\",\"start\":64.193,\"end\":64.213},{\"text\":\"think.\",\"start\":64.334,\"end\":64.554}]"},{"start":64.883,"end":68.986,"transcript":"Great! I''ll take it. Thank you so much for your help.","wordTimings":"[{\"text\":\"Great!\",\"start\":65.014,\"end\":65.375},{\"text\":\"I''ll\",\"start\":65.975,\"end\":66.155},{\"text\":\"take\",\"start\":66.216,\"end\":66.436},{\"text\":\"it.\",\"start\":66.536,\"end\":66.576},{\"text\":\"Thank\",\"start\":67.096,\"end\":67.257},{\"text\":\"you\",\"start\":67.337,\"end\":67.437},{\"text\":\"so\",\"start\":67.637,\"end\":67.757},{\"text\":\"much\",\"start\":67.917,\"end\":68.117},{\"text\":\"for\",\"start\":68.238,\"end\":68.358},{\"text\":\"your\",\"start\":68.418,\"end\":68.558},{\"text\":\"help.\",\"start\":68.618,\"end\":68.798}]"},{"start":69.024,"end":70.1,"transcript":"You''re welcome.","wordTimings":"[{\"text\":\"You''re\",\"start\":69.119,\"end\":69.359},{\"text\":\"welcome.\",\"start\":69.419,\"end\":69.939}]"}]}',N'shadowing',53,N'bootstrap',N'2026-12-10T23:56:27.4009288+07:00');

-- Catalog dictation.practice_content_links: 18 dòng mới có phạm vi; không tài khoản/lịch sử/provider.
INSERT dictation.[practice_content_links]([module],[lesson_id],[version_id],[linked_at]) VALUES(N'dictation',53,N'B17E0957-4985-4F60-B14D-7E1847A9BDF3',N'2026-12-10T23:56:21.1927966+07:00');
INSERT dictation.[practice_content_links]([module],[lesson_id],[version_id],[linked_at]) VALUES(N'dictation',54,N'CE42B6C3-9D60-44AE-974D-FA7CBDEE6372',N'2026-12-10T23:56:27.4237256+07:00');
INSERT dictation.[practice_content_links]([module],[lesson_id],[version_id],[linked_at]) VALUES(N'dictation',55,N'0E696C72-5D90-421B-A5A4-AB190137236F',N'2026-12-10T23:56:34.3042079+07:00');
INSERT dictation.[practice_content_links]([module],[lesson_id],[version_id],[linked_at]) VALUES(N'dictation',56,N'8939B69C-42A1-4E69-AD6B-3E029FF2789A',N'2026-12-10T23:56:40.5722089+07:00');
INSERT dictation.[practice_content_links]([module],[lesson_id],[version_id],[linked_at]) VALUES(N'dictation',57,N'894782C4-C829-43D2-95E5-B7C9B13A2063',N'2026-12-10T23:56:47.7763627+07:00');
INSERT dictation.[practice_content_links]([module],[lesson_id],[version_id],[linked_at]) VALUES(N'dictation',58,N'7174EA6D-42E7-4F91-8D43-889F73F222AE',N'2026-12-10T23:56:55.5263567+07:00');
INSERT dictation.[practice_content_links]([module],[lesson_id],[version_id],[linked_at]) VALUES(N'dictation',59,N'76B56882-0B79-4939-B34E-001372D1EB06',N'2026-12-10T23:57:02.3356576+07:00');
INSERT dictation.[practice_content_links]([module],[lesson_id],[version_id],[linked_at]) VALUES(N'dictation',60,N'C36C27C5-5DAE-44C0-ACEC-3F094BFA1A8F',N'2026-12-10T23:57:09.8831801+07:00');
INSERT dictation.[practice_content_links]([module],[lesson_id],[version_id],[linked_at]) VALUES(N'dictation',61,N'C5825093-3A9E-4B0D-831E-505BBFF3E085',N'2026-12-10T23:57:15.8846269+07:00');
INSERT dictation.[practice_content_links]([module],[lesson_id],[version_id],[linked_at]) VALUES(N'shadowing',52,N'B17E0957-4985-4F60-B14D-7E1847A9BDF3',N'2026-12-10T23:56:21.1664390+07:00');
INSERT dictation.[practice_content_links]([module],[lesson_id],[version_id],[linked_at]) VALUES(N'shadowing',53,N'CE42B6C3-9D60-44AE-974D-FA7CBDEE6372',N'2026-12-10T23:56:27.4039278+07:00');
INSERT dictation.[practice_content_links]([module],[lesson_id],[version_id],[linked_at]) VALUES(N'shadowing',54,N'0E696C72-5D90-421B-A5A4-AB190137236F',N'2026-12-10T23:56:34.2876991+07:00');
INSERT dictation.[practice_content_links]([module],[lesson_id],[version_id],[linked_at]) VALUES(N'shadowing',55,N'8939B69C-42A1-4E69-AD6B-3E029FF2789A',N'2026-12-10T23:56:40.5585625+07:00');
INSERT dictation.[practice_content_links]([module],[lesson_id],[version_id],[linked_at]) VALUES(N'shadowing',56,N'894782C4-C829-43D2-95E5-B7C9B13A2063',N'2026-12-10T23:56:47.7554514+07:00');
INSERT dictation.[practice_content_links]([module],[lesson_id],[version_id],[linked_at]) VALUES(N'shadowing',57,N'7174EA6D-42E7-4F91-8D43-889F73F222AE',N'2026-12-10T23:56:55.5145169+07:00');
INSERT dictation.[practice_content_links]([module],[lesson_id],[version_id],[linked_at]) VALUES(N'shadowing',58,N'76B56882-0B79-4939-B34E-001372D1EB06',N'2026-12-10T23:57:02.3225475+07:00');
INSERT dictation.[practice_content_links]([module],[lesson_id],[version_id],[linked_at]) VALUES(N'shadowing',59,N'C36C27C5-5DAE-44C0-ACEC-3F094BFA1A8F',N'2026-12-10T23:57:09.8748918+07:00');
INSERT dictation.[practice_content_links]([module],[lesson_id],[version_id],[linked_at]) VALUES(N'shadowing',60,N'C5825093-3A9E-4B0D-831E-505BBFF3E085',N'2026-12-10T23:57:15.8714940+07:00');
GO
-- Kiểm tra inventory schema nghiệp vụ và trạng thái FK/CHECK/index trước commit.
IF (SELECT COUNT_BIG(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation')<>41
 THROW 51185,N'Số bảng v8 không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id WHERE t.is_ms_shipped=0 AND t.name<>N'bootstrap_installation')<>316
 THROW 51185,N'Số cột v8 không khớp.',1;
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1)
 OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1)
 OR EXISTS(SELECT 1 FROM sys.indexes WHERE is_disabled=1 OR is_hypothetical=1)
 THROW 51185,N'Constraint/index v8 không hợp lệ.',1;
-- Xác minh số dòng catalog mới trước READY; không xác nhận file media chỉ từ URL.
IF (SELECT COUNT_BIG(*) FROM [dictation].[module_topics])<>4 THROW 51231,N'Số dòng catalog v8 không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[module_topics])<>3 THROW 51231,N'Số dòng catalog v8 không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[dictation_lessons])<>9 THROW 51231,N'Số dòng catalog v8 không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[shadowing_lessons])<>9 THROW 51231,N'Số dòng catalog v8 không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[dictation_sentences])<>144 THROW 51231,N'Số dòng catalog v8 không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[shadowing_sentences])<>144 THROW 51231,N'Số dòng catalog v8 không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[dictation_lesson_topics])<>9 THROW 51231,N'Số dòng catalog v8 không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[practice_content_versions])<>9 THROW 51231,N'Số dòng catalog v8 không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[practice_content_links])<>18 THROW 51231,N'Số dòng catalog v8 không khớp.',1;
UPDATE dbo.bootstrap_installation SET status=N'READY' WHERE package_id=N'tnenglish-clean-20261210_v8';
COMMIT TRANSACTION;
SELECT DB_NAME() AS database_name,package_id,status FROM dbo.bootstrap_installation;
GO
SET NOEXEC OFF;
GO
