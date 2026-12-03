/* 173 - Bootstrap sạch tnenglish_shadowing, gói tnenglish-clean-20261202_v4.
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
IF DB_ID(N'tnenglish_shadowing') IS NULL EXEC(N'CREATE DATABASE [tnenglish_shadowing] COLLATE SQL_Latin1_General_CP1_CI_AS');
GO
USE [tnenglish_shadowing];
GO
-- Guard fail-closed: chỉ cho DB rỗng, hoặc bỏ qua DB READY đúng gói.
IF OBJECT_ID(N'dbo.bootstrap_installation',N'U') IS NOT NULL
BEGIN
 DECLARE @ready bit=0;
 EXEC sys.sp_executesql N'SELECT @r=1 FROM dbo.bootstrap_installation WHERE package_id=N''tnenglish-clean-20261202_v4'' AND status=N''READY''',N'@r bit OUTPUT',@r=@ready OUTPUT;
 IF @ready<>1 THROW 51148,N'Marker bootstrap không hợp lệ; không ghi đè.',1;
 PRINT N'BOOTSTRAP_SKIP_READY tnenglish_shadowing';
 SET NOEXEC ON;
END
ELSE IF EXISTS(SELECT 1 FROM sys.tables WHERE is_ms_shipped=0) THROW 51148,N'DB đã có bảng; cần migration, không chạy bootstrap.',1;
GO
BEGIN TRANSACTION;
GO
-- Marker và toàn bộ schema/seed cùng transaction; READY chỉ sau xác minh.
CREATE TABLE dbo.bootstrap_installation(package_id nvarchar(100) NOT NULL PRIMARY KEY,status nvarchar(20) NOT NULL CHECK(status IN(N'INSTALLING',N'READY')),installed_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME());
INSERT dbo.bootstrap_installation(package_id,status) VALUES(N'tnenglish-clean-20261202_v4',N'INSTALLING');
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
CREATE TABLE [dbo].[audio_quality_reviews](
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
-- Khối schema 9: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 10: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 11: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 12: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 13: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 14: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 15: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 16: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 17: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 18: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 19: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 20: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 21: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 22: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 23: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 24: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 25: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 26: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
CREATE TABLE [dbo].[personal_media](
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
CREATE TABLE [dbo].[personal_media_attempts](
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
CREATE TABLE [dbo].[personal_media_operations](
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
CREATE TABLE [dbo].[personal_media_progress](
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
CREATE TABLE [dbo].[personal_media_tickets](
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
CREATE TABLE [dbo].[personal_media_usage](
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
CREATE TABLE [dbo].[personal_media_versions](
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
CREATE TABLE [dbo].[shadowing_attempts](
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
CREATE TABLE [dbo].[shadowing_catalog_audit](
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
CREATE TABLE [dbo].[shadowing_lessons](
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
CREATE TABLE [dbo].[shadowing_runtime_settings](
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
CREATE TABLE [dbo].[shadowing_sentences](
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
CREATE TABLE [dbo].[shadowing_settings_audit](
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
CREATE UNIQUE NONCLUSTERED INDEX [UX_audio_review_active] ON [dbo].[audio_quality_reviews]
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
CREATE NONCLUSTERED INDEX [IX_personal_media_jobs] ON [dbo].[personal_media]
(
	[state] ASC,
	[created_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 83: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 84: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_personal_media_owner] ON [dbo].[personal_media]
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
CREATE NONCLUSTERED INDEX [IX_personal_attempt_owner] ON [dbo].[personal_media_attempts]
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
CREATE NONCLUSTERED INDEX [IX_personal_operations_media] ON [dbo].[personal_media_operations]
(
	[user_id] ASC,
	[media_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 89: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 90: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_personal_usage_owner_month] ON [dbo].[personal_media_usage]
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
CREATE NONCLUSTERED INDEX [IX_shadowing_attempts_status_created] ON [dbo].[shadowing_attempts]
(
	[status] ASC,
	[created_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 93: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 94: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_shadowing_attempts_user_sentence] ON [dbo].[shadowing_attempts]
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
CREATE NONCLUSTERED INDEX [IX_shadowing_lesson_catalog] ON [dbo].[shadowing_lessons]
(
	[status] ASC,
	[topic_id] ASC,
	[updated_at] DESC,
	[id] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 97: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_shadowing_sentence_lesson] ON [dbo].[shadowing_sentences]
(
	[lesson_id] ASC,
	[archived] ASC,
	[order_index] ASC,
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 98: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_shadowing_settings_audit_created_at] ON [dbo].[shadowing_settings_audit]
(
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 99: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[content_classification_audit] ADD  DEFAULT (sysdatetimeoffset()) FOR [created_at]
GO
-- Khối schema 100: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[content_classifications] ADD  DEFAULT ((0)) FOR [classification_version]
GO
-- Khối schema 101: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[module_topics] ADD  CONSTRAINT [DF_module_topics_active]  DEFAULT ((1)) FOR [is_active]
GO
-- Khối schema 102: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[module_topics] ADD  CONSTRAINT [DF_module_topics_version]  DEFAULT ((0)) FOR [topic_version]
GO
-- Khối schema 103: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[module_topics] ADD  CONSTRAINT [DF_module_topics_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 104: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media] ADD  DEFAULT ((0)) FOR [source_bytes]
GO
-- Khối schema 105: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media] ADD  DEFAULT ((0)) FOR [storage_bytes]
GO
-- Khối schema 106: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media] ADD  DEFAULT ((0)) FOR [duration_seconds]
GO
-- Khối schema 107: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media] ADD  DEFAULT ((0)) FOR [version]
GO
-- Khối schema 108: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media] ADD  DEFAULT ((1)) FOR [revision]
GO
-- Khối schema 109: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 110: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khối schema 111: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media] ADD  CONSTRAINT [DF_personal_media_cover_auto_attempted]  DEFAULT ((0)) FOR [cover_auto_attempted]
GO
-- Khối schema 112: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media_attempts] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 113: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media_attempts] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khối schema 114: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media_operations] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 115: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media_progress] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khối schema 116: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media_usage] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 117: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media_versions] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 118: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_lessons] ADD  CONSTRAINT [DF_shadowing_lesson_status]  DEFAULT (N'DRAFT') FOR [status]
GO
-- Khối schema 119: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_lessons] ADD  CONSTRAINT [DF_shadowing_lesson_version]  DEFAULT ((0)) FOR [content_version]
GO
-- Khối schema 120: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_runtime_settings] ADD  CONSTRAINT [DF_shadowing_runtime_settings_updated_at]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khối schema 121: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_runtime_settings] ADD  CONSTRAINT [DF_shadowing_runtime_settings_row_version]  DEFAULT ((0)) FOR [row_version]
GO
-- Khối schema 122: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_sentences] ADD  CONSTRAINT [DF_shadowing_sentence_archived]  DEFAULT ((0)) FOR [archived]
GO
-- Khối schema 123: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_settings_audit] ADD  CONSTRAINT [DF_shadowing_settings_audit_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 124: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[content_learning_goals]  WITH CHECK ADD FOREIGN KEY([goal_code])
REFERENCES [dbo].[learning_goals] ([code])
GO
-- Khối schema 125: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media_attempts]  WITH CHECK ADD  CONSTRAINT [FK_personal_attempt_version] FOREIGN KEY([media_id], [version])
REFERENCES [dbo].[personal_media_versions] ([media_id], [version])
GO
-- Khối schema 126: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media_attempts] CHECK CONSTRAINT [FK_personal_attempt_version]
GO
-- Khối schema 127: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media_progress]  WITH CHECK ADD  CONSTRAINT [FK_personal_progress_version] FOREIGN KEY([media_id], [version])
REFERENCES [dbo].[personal_media_versions] ([media_id], [version])
GO
-- Khối schema 128: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media_progress] CHECK CONSTRAINT [FK_personal_progress_version]
GO
-- Khối schema 129: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media_tickets]  WITH CHECK ADD  CONSTRAINT [FK_personal_ticket_media] FOREIGN KEY([media_id])
REFERENCES [dbo].[personal_media] ([id])
GO
-- Khối schema 130: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media_tickets] CHECK CONSTRAINT [FK_personal_ticket_media]
GO
-- Khối schema 131: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media_versions]  WITH CHECK ADD  CONSTRAINT [FK_personal_media_versions_media] FOREIGN KEY([media_id])
REFERENCES [dbo].[personal_media] ([id])
GO
-- Khối schema 132: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media_versions] CHECK CONSTRAINT [FK_personal_media_versions_media]
GO
-- Khối schema 133: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_lessons]  WITH CHECK ADD  CONSTRAINT [FK_shadowing_lesson_topic] FOREIGN KEY([topic_id])
REFERENCES [dbo].[module_topics] ([id])
GO
-- Khối schema 134: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_lessons] CHECK CONSTRAINT [FK_shadowing_lesson_topic]
GO
-- Khối schema 135: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_sentences]  WITH CHECK ADD  CONSTRAINT [FK_shadowing_sentence_lesson] FOREIGN KEY([lesson_id])
REFERENCES [dbo].[shadowing_lessons] ([id])
GO
-- Khối schema 136: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_sentences] CHECK CONSTRAINT [FK_shadowing_sentence_lesson]
GO
-- Khối schema 137: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[cefr_levels]  WITH CHECK ADD CHECK  (([code]='C2' OR [code]='C1' OR [code]='B2' OR [code]='B1' OR [code]='A2' OR [code]='A1'))
GO
-- Khối schema 138: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[content_classifications]  WITH CHECK ADD CHECK  (([classification_version]>=(0)))
GO
-- Khối schema 139: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[content_classifications]  WITH CHECK ADD CHECK  (([level_basis]='CONFLICT' OR [level_basis]='NOT_APPLICABLE' OR [level_basis]='UNSPECIFIED' OR [level_basis]='UNREVIEWED' OR [level_basis]='EDITORIAL' OR [level_basis]='SOURCE'))
GO
-- Khối schema 140: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media]  WITH CHECK ADD  CONSTRAINT [CK_personal_media_source] CHECK  (([source_kind]='YOUTUBE' OR [source_kind]='VIDEO' OR [source_kind]='AUDIO'))
GO
-- Khối schema 141: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media] CHECK CONSTRAINT [CK_personal_media_source]
GO
-- Khối schema 142: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media]  WITH CHECK ADD  CONSTRAINT [CK_personal_media_state] CHECK  (([state]='DELETED' OR [state]='FAILED' OR [state]='READY' OR [state]='REVIEW' OR [state]='TRANSCRIBING' OR [state]='PROCESSING' OR [state]='QUEUED'))
GO
-- Khối schema 143: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media] CHECK CONSTRAINT [CK_personal_media_state]
GO
-- Khối schema 144: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media_usage]  WITH CHECK ADD  CONSTRAINT [CK_personal_usage_seconds] CHECK  (([seconds]>(0)))
GO
-- Khối schema 145: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media_usage] CHECK CONSTRAINT [CK_personal_usage_seconds]
GO
-- Khối schema 146: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media_usage]  WITH CHECK ADD  CONSTRAINT [CK_personal_usage_state] CHECK  (([state]='RELEASED' OR [state]='CONSUMED' OR [state]='RESERVED'))
GO
-- Khối schema 147: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[personal_media_usage] CHECK CONSTRAINT [CK_personal_usage_state]
GO
-- Khối schema 148: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_lessons]  WITH CHECK ADD  CONSTRAINT [CK_shadowing_lesson_status] CHECK  (([status]=N'FAILED' OR [status]=N'PROCESSING' OR [status]=N'ARCHIVED' OR [status]=N'PUBLISHED' OR [status]=N'DRAFT'))
GO
-- Khối schema 149: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_lessons] CHECK CONSTRAINT [CK_shadowing_lesson_status]
GO
-- Khối schema 150: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_runtime_settings]  WITH CHECK ADD  CONSTRAINT [CK_shadowing_runtime_settings_singleton] CHECK  (([id]=(1)))
GO
-- Khối schema 151: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_runtime_settings] CHECK CONSTRAINT [CK_shadowing_runtime_settings_singleton]
GO
-- Khối schema 152: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_sentences]  WITH CHECK ADD  CONSTRAINT [CK_shadowing_sentence_times] CHECK  (([start_time]>=(0) AND [end_time]>[start_time]))
GO
-- Khối schema 153: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_sentences] CHECK CONSTRAINT [CK_shadowing_sentence_times]
GO
-- Tạm tắt constraint của dbo.audio_quality_reviews trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[audio_quality_reviews] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.cefr_levels trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[cefr_levels] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.content_classification_audit trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[content_classification_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.content_classifications trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[content_classifications] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.content_learning_goals trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[content_learning_goals] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.learning_goals trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[learning_goals] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.module_topic_audit trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[module_topic_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.module_topics trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[module_topics] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.personal_media trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[personal_media] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.personal_media_attempts trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[personal_media_attempts] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.personal_media_operations trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[personal_media_operations] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.personal_media_progress trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[personal_media_progress] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.personal_media_tickets trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[personal_media_tickets] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.personal_media_usage trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[personal_media_usage] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.personal_media_versions trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[personal_media_versions] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.shadowing_attempts trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[shadowing_attempts] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.shadowing_catalog_audit trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[shadowing_catalog_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.shadowing_lessons trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[shadowing_lessons] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.shadowing_runtime_settings trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[shadowing_runtime_settings] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.shadowing_sentences trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[shadowing_sentences] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.shadowing_settings_audit trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[shadowing_settings_audit] NOCHECK CONSTRAINT ALL;
GO
-- Seed dbo.cefr_levels: 6 dòng CATALOG; giữ ID nội dung, không mang dữ liệu người học/provider.
INSERT dbo.[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES(N'A1',1,N'Sơ cấp',N'Beginner',N'Hiểu và dùng các cách diễn đạt rất cơ bản trong tình huống quen thuộc.',N'Understands and uses very basic expressions in familiar situations.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
INSERT dbo.[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES(N'A2',2,N'Cơ bản',N'Elementary',N'Giao tiếp đơn giản về nhu cầu trực tiếp và các hoạt động thường ngày.',N'Communicates simply about immediate needs and routine activities.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
INSERT dbo.[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES(N'B1',3,N'Trung cấp',N'Intermediate',N'Hiểu ý chính và xử lý nhiều tình huống quen thuộc trong học tập, công việc và đời sống.',N'Understands main points and handles many familiar study, work and everyday situations.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
INSERT dbo.[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES(N'B2',4,N'Trung cấp cao',N'Upper-intermediate',N'Hiểu nội dung phức tạp và tương tác tương đối tự nhiên, trình bày quan điểm rõ ràng.',N'Understands complex content, interacts with relative fluency and explains viewpoints clearly.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
INSERT dbo.[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES(N'C1',5,N'Nâng cao',N'Advanced',N'Sử dụng ngôn ngữ linh hoạt, hiệu quả với nội dung dài, phức tạp và hàm ý.',N'Uses language flexibly and effectively with extended, complex and implicit content.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
INSERT dbo.[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES(N'C2',6,N'Thành thạo',N'Proficient',N'Hiểu gần như mọi nội dung và diễn đạt chính xác các sắc thái tinh tế.',N'Understands virtually all content and expresses fine shades of meaning precisely.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
GO
-- Seed dbo.learning_goals: 5 dòng CATALOG; giữ ID nội dung, không mang dữ liệu người học/provider.
INSERT dbo.[learning_goals]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en]) VALUES(N'COMMUNICATION',2,N'Giao tiếp',N'Communication',N'Luyện giao tiếp trong các tình huống thực tế.',N'Practises communication in real-life situations.');
INSERT dbo.[learning_goals]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en]) VALUES(N'GENERAL',1,N'Tiếng Anh tổng quát',N'General English',N'Phát triển tiếng Anh nền tảng theo kỹ năng.',N'Develops general English across language skills.');
INSERT dbo.[learning_goals]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en]) VALUES(N'IELTS',5,N'IELTS',N'IELTS',N'Nội dung hướng tới IELTS; không tự gán band điểm hoặc mức CEFR.',N'IELTS-oriented content; no automatic band or CEFR assignment.');
INSERT dbo.[learning_goals]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en]) VALUES(N'TOEIC',4,N'TOEIC',N'TOEIC',N'Nội dung hướng tới TOEIC; không tự quy đổi sang CEFR hoặc điểm mục tiêu.',N'TOEIC-oriented content; no automatic CEFR or target-score conversion.');
INSERT dbo.[learning_goals]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en]) VALUES(N'WORKPLACE',3,N'Tiếng Anh công việc',N'Workplace English',N'Tiếng Anh phục vụ công việc và môi trường nghề nghiệp.',N'English for work and professional situations.');
GO
-- Seed dbo.module_topics: 2 dòng CATALOG; giữ ID nội dung, không mang dữ liệu người học/provider.
SET IDENTITY_INSERT dbo.[module_topics] ON;
INSERT dbo.[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES(1,N'Du lịch',N'Travel',N'du-lich-8eae3849c75540bcaa800e1fb5cd44a0',N'Sân bay, khách sạn và những chuyến đi.',1,4,N'2026-11-26T17:39:18.5415510+00:00');
INSERT dbo.[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES(3,N'Thiên nhiên và môi trường',N'Nature and environment',N'thien-nhien-moi-truong',N'Thiên nhiên, làm vườn, dã ngoại và bảo vệ môi trường.',1,0,N'2026-11-28T03:35:09.7974100+07:00');
SET IDENTITY_INSERT dbo.[module_topics] OFF;
GO
-- Xác minh FK/CHECK dbo.audio_quality_reviews trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[audio_quality_reviews] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.cefr_levels trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[cefr_levels] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.content_classification_audit trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[content_classification_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.content_classifications trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[content_classifications] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.content_learning_goals trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[content_learning_goals] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.learning_goals trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[learning_goals] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.module_topic_audit trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[module_topic_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.module_topics trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[module_topics] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.personal_media trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[personal_media] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.personal_media_attempts trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[personal_media_attempts] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.personal_media_operations trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[personal_media_operations] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.personal_media_progress trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[personal_media_progress] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.personal_media_tickets trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[personal_media_tickets] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.personal_media_usage trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[personal_media_usage] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.personal_media_versions trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[personal_media_versions] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.shadowing_attempts trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[shadowing_attempts] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.shadowing_catalog_audit trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[shadowing_catalog_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.shadowing_lessons trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[shadowing_lessons] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.shadowing_runtime_settings trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[shadowing_runtime_settings] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.shadowing_sentences trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[shadowing_sentences] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.shadowing_settings_audit trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[shadowing_settings_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh đầy đủ số bảng và số dòng trước khi xác nhận READY.
IF (SELECT COUNT_BIG(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation')<>21 THROW 51148,N'Số bảng bootstrap không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[audio_quality_reviews])<>0 THROW 51148,N'Số dòng audio_quality_reviews không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[cefr_levels])<>6 THROW 51148,N'Số dòng cefr_levels không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[content_classification_audit])<>0 THROW 51148,N'Số dòng content_classification_audit không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[content_classifications])<>0 THROW 51148,N'Số dòng content_classifications không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[content_learning_goals])<>0 THROW 51148,N'Số dòng content_learning_goals không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[learning_goals])<>5 THROW 51148,N'Số dòng learning_goals không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[module_topic_audit])<>0 THROW 51148,N'Số dòng module_topic_audit không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[module_topics])<>2 THROW 51148,N'Số dòng module_topics không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[personal_media])<>0 THROW 51148,N'Số dòng personal_media không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[personal_media_attempts])<>0 THROW 51148,N'Số dòng personal_media_attempts không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[personal_media_operations])<>0 THROW 51148,N'Số dòng personal_media_operations không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[personal_media_progress])<>0 THROW 51148,N'Số dòng personal_media_progress không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[personal_media_tickets])<>0 THROW 51148,N'Số dòng personal_media_tickets không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[personal_media_usage])<>0 THROW 51148,N'Số dòng personal_media_usage không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[personal_media_versions])<>0 THROW 51148,N'Số dòng personal_media_versions không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[shadowing_attempts])<>0 THROW 51148,N'Số dòng shadowing_attempts không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[shadowing_catalog_audit])<>0 THROW 51148,N'Số dòng shadowing_catalog_audit không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[shadowing_lessons])<>0 THROW 51148,N'Số dòng shadowing_lessons không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[shadowing_runtime_settings])<>0 THROW 51148,N'Số dòng shadowing_runtime_settings không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[shadowing_sentences])<>0 THROW 51148,N'Số dòng shadowing_sentences không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[shadowing_settings_audit])<>0 THROW 51148,N'Số dòng shadowing_settings_audit không khớp.',1;
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) THROW 51148,N'Constraint chưa trusted.',1;
UPDATE dbo.bootstrap_installation SET status=N'READY' WHERE package_id=N'tnenglish-clean-20261202_v4';
COMMIT TRANSACTION;
SELECT DB_NAME() AS database_name,package_id,status FROM dbo.bootstrap_installation;
GO
SET NOEXEC OFF;
GO
