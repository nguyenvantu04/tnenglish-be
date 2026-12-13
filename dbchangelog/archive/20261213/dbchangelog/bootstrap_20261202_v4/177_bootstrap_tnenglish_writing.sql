/* 177 - Bootstrap sạch tnenglish_writing, gói tnenglish-clean-20261202_v4.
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
IF DB_ID(N'tnenglish_writing') IS NULL EXEC(N'CREATE DATABASE [tnenglish_writing] COLLATE SQL_Latin1_General_CP1_CI_AS');
GO
USE [tnenglish_writing];
GO
-- Guard fail-closed: chỉ cho DB rỗng, hoặc bỏ qua DB READY đúng gói.
IF OBJECT_ID(N'dbo.bootstrap_installation',N'U') IS NOT NULL
BEGIN
 DECLARE @ready bit=0;
 EXEC sys.sp_executesql N'SELECT @r=1 FROM dbo.bootstrap_installation WHERE package_id=N''tnenglish-clean-20261202_v4'' AND status=N''READY''',N'@r bit OUTPUT',@r=@ready OUTPUT;
 IF @ready<>1 THROW 51148,N'Marker bootstrap không hợp lệ; không ghi đè.',1;
 PRINT N'BOOTSTRAP_SKIP_READY tnenglish_writing';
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
CREATE TABLE [dbo].[module_topic_audit](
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
CREATE TABLE [dbo].[module_topics](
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
CREATE TABLE [dbo].[writing_content_audit](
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
CREATE TABLE [dbo].[writing_evaluation_results](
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
CREATE TABLE [dbo].[writing_evaluations](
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
CREATE TABLE [dbo].[writing_lesson_versions](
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
CREATE TABLE [dbo].[writing_lessons](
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
SET ANSI_PADDING ON
GO
-- Khối schema 39: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [dbo].[writing_operations](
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
-- Khối schema 40: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 41: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 42: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 43: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 44: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [dbo].[writing_submissions](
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
-- Khối schema 45: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 46: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 47: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 48: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 49: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [dbo].[writing_task_type_audit](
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
-- Khối schema 50: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 51: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 52: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 53: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 54: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [dbo].[writing_task_types](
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
-- Khối schema 55: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 56: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 57: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 58: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 59: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE TABLE [dbo].[writing_works](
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
-- Khối schema 60: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 61: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 62: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [ix_writing_jobs] ON [dbo].[writing_evaluations]
(
	[state] ASC,
	[created_at] ASC,
	[id] ASC
)
INCLUDE([user_id],[submission_id],[lease_until]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 63: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 64: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [ix_writing_quota] ON [dbo].[writing_evaluations]
(
	[quota_date] ASC,
	[user_id] ASC,
	[is_retry] ASC
)
INCLUDE([state],[reservation_state]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 65: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE UNIQUE NONCLUSTERED INDEX [uq_writing_draft] ON [dbo].[writing_lesson_versions]
(
	[lesson_id] ASC
)
WHERE ([state]='DRAFT')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 66: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE UNIQUE NONCLUSTERED INDEX [uq_writing_live] ON [dbo].[writing_lesson_versions]
(
	[lesson_id] ASC
)
WHERE ([state]='PUBLISHED')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 67: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 68: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [ix_writing_history] ON [dbo].[writing_works]
(
	[user_id] ASC,
	[updated_at] DESC,
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 69: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE UNIQUE NONCLUSTERED INDEX [uq_writing_edit_ref] ON [dbo].[writing_works]
(
	[active_edit_ref] ASC
)
WHERE ([active_edit_ref] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 70: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 71: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE UNIQUE NONCLUSTERED INDEX [uq_writing_open] ON [dbo].[writing_works]
(
	[user_id] ASC,
	[lesson_id] ASC
)
WHERE ([lifecycle]='OPEN')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 72: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[module_topics] ADD  DEFAULT ((1)) FOR [is_active]
GO
-- Khối schema 73: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[module_topics] ADD  DEFAULT ((0)) FOR [topic_version]
GO
-- Khối schema 74: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_content_audit] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 75: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_evaluation_results] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 76: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_evaluations] ADD  DEFAULT ('QUEUED') FOR [state]
GO
-- Khối schema 77: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_evaluations] ADD  DEFAULT ('TN_GENERAL_WRITING_V1') FOR [prompt_version]
GO
-- Khối schema 78: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_evaluations] ADD  DEFAULT ('RESERVED') FOR [reservation_state]
GO
-- Khối schema 79: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_evaluations] ADD  DEFAULT ('UNKNOWN') FOR [usage_state]
GO
-- Khối schema 80: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_evaluations] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 81: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_lesson_versions] ADD  DEFAULT ('DRAFT') FOR [state]
GO
-- Khối schema 82: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_lesson_versions] ADD  DEFAULT ((0)) FOR [row_revision]
GO
-- Khối schema 83: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_lessons] ADD  DEFAULT ('DRAFT') FOR [lifecycle]
GO
-- Khối schema 84: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_lessons] ADD  DEFAULT ((0)) FOR [access_blocked]
GO
-- Khối schema 85: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_lessons] ADD  DEFAULT ((0)) FOR [row_revision]
GO
-- Khối schema 86: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_lessons] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 87: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_lessons] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khối schema 88: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_operations] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 89: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_submissions] ADD  DEFAULT (sysutcdatetime()) FOR [submitted_at]
GO
-- Khối schema 90: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_task_type_audit] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 91: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_task_types] ADD  DEFAULT (N'') FOR [description_vi]
GO
-- Khối schema 92: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_task_types] ADD  DEFAULT (N'') FOR [description_en]
GO
-- Khối schema 93: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_task_types] ADD  DEFAULT ((0)) FOR [sort_order]
GO
-- Khối schema 94: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_task_types] ADD  DEFAULT ((1)) FOR [active]
GO
-- Khối schema 95: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_task_types] ADD  DEFAULT ((0)) FOR [row_revision]
GO
-- Khối schema 96: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_task_types] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 97: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_task_types] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khối schema 98: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_works] ADD  DEFAULT ('OPEN') FOR [lifecycle]
GO
-- Khối schema 99: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_works] ADD  DEFAULT ('EDITING') FOR [mode]
GO
-- Khối schema 100: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_works] ADD  DEFAULT (N'') FOR [draft_text]
GO
-- Khối schema 101: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_works] ADD  DEFAULT ((0)) FOR [row_revision]
GO
-- Khối schema 102: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_works] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 103: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_works] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khối schema 104: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[module_topic_audit]  WITH CHECK ADD FOREIGN KEY([topic_id])
REFERENCES [dbo].[module_topics] ([id])
GO
-- Khối schema 105: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_content_audit]  WITH CHECK ADD FOREIGN KEY([lesson_id])
REFERENCES [dbo].[writing_lessons] ([id])
GO
-- Khối schema 106: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_evaluation_results]  WITH CHECK ADD FOREIGN KEY([evaluation_id])
REFERENCES [dbo].[writing_evaluations] ([id])
GO
-- Khối schema 107: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_evaluations]  WITH CHECK ADD FOREIGN KEY([submission_id])
REFERENCES [dbo].[writing_submissions] ([id])
GO
-- Khối schema 108: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_lesson_versions]  WITH CHECK ADD FOREIGN KEY([category_id])
REFERENCES [dbo].[module_topics] ([id])
GO
-- Khối schema 109: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_lesson_versions]  WITH CHECK ADD FOREIGN KEY([lesson_id])
REFERENCES [dbo].[writing_lessons] ([id])
GO
-- Khối schema 110: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_lesson_versions]  WITH CHECK ADD  CONSTRAINT [fk_writing_version_type] FOREIGN KEY([task_type])
REFERENCES [dbo].[writing_task_types] ([code])
GO
-- Khối schema 111: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_lesson_versions] CHECK CONSTRAINT [fk_writing_version_type]
GO
-- Khối schema 112: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_lessons]  WITH CHECK ADD  CONSTRAINT [fk_writing_live] FOREIGN KEY([id], [published_version_id])
REFERENCES [dbo].[writing_lesson_versions] ([lesson_id], [id])
GO
-- Khối schema 113: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_lessons] CHECK CONSTRAINT [fk_writing_live]
GO
-- Khối schema 114: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_submissions]  WITH CHECK ADD FOREIGN KEY([work_id])
REFERENCES [dbo].[writing_works] ([id])
GO
-- Khối schema 115: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_task_type_audit]  WITH CHECK ADD FOREIGN KEY([type_id])
REFERENCES [dbo].[writing_task_types] ([id])
GO
-- Khối schema 116: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_works]  WITH CHECK ADD  CONSTRAINT [fk_writing_work_version] FOREIGN KEY([lesson_id], [version_id])
REFERENCES [dbo].[writing_lesson_versions] ([lesson_id], [id])
GO
-- Khối schema 117: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_works] CHECK CONSTRAINT [fk_writing_work_version]
GO
-- Khối schema 118: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_evaluation_results]  WITH CHECK ADD  CONSTRAINT [ck_writing_result_json] CHECK  ((isjson([report_json])=(1)))
GO
-- Khối schema 119: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_evaluation_results] CHECK CONSTRAINT [ck_writing_result_json]
GO
-- Khối schema 120: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_evaluation_results]  WITH CHECK ADD  CONSTRAINT [ck_writing_scores] CHECK  (([outcome]='SCORED' AND ([task_score]>=(0) AND [task_score]<=(5)) AND ([organisation_score]>=(0) AND [organisation_score]<=(5)) AND ([vocabulary_score]>=(0) AND [vocabulary_score]<=(5)) AND ([grammar_score]>=(0) AND [grammar_score]<=(5)) AND [practice_score]=(5)*((([task_score]+[organisation_score])+[vocabulary_score])+[grammar_score]) AND [practice_score] IS NOT NULL AND [task_score] IS NOT NULL AND [organisation_score] IS NOT NULL AND [vocabulary_score] IS NOT NULL AND [grammar_score] IS NOT NULL OR [outcome]='NOT_ASSESSABLE' AND [task_score] IS NULL AND [organisation_score] IS NULL AND [vocabulary_score] IS NULL AND [grammar_score] IS NULL AND [practice_score] IS NULL))
GO
-- Khối schema 121: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_evaluation_results] CHECK CONSTRAINT [ck_writing_scores]
GO
-- Khối schema 122: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_evaluations]  WITH CHECK ADD  CONSTRAINT [ck_writing_evaluation] CHECK  ((([state]='FAILED' OR [state]='NOT_ASSESSABLE' OR [state]='SUCCEEDED' OR [state]='RUNNING' OR [state]='QUEUED') AND ([reservation_state]='UNKNOWN' OR [reservation_state]='RELEASED' OR [reservation_state]='CONSUMED' OR [reservation_state]='RESERVED') AND ([usage_state]='UNKNOWN' OR [usage_state]='REPORTED')))
GO
-- Khối schema 123: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_evaluations] CHECK CONSTRAINT [ck_writing_evaluation]
GO
-- Khối schema 124: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_lesson_versions]  WITH CHECK ADD  CONSTRAINT [ck_writing_document] CHECK  ((isjson([document_json])=(1)))
GO
-- Khối schema 125: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_lesson_versions] CHECK CONSTRAINT [ck_writing_document]
GO
-- Khối schema 126: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_lesson_versions]  WITH CHECK ADD  CONSTRAINT [ck_writing_level] CHECK  (([level]='C2' OR [level]='C1' OR [level]='B2' OR [level]='B1' OR [level]='A2' OR [level]='A1'))
GO
-- Khối schema 127: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_lesson_versions] CHECK CONSTRAINT [ck_writing_level]
GO
-- Khối schema 128: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_lesson_versions]  WITH CHECK ADD  CONSTRAINT [ck_writing_version_state] CHECK  (([state]='SUPERSEDED' OR [state]='PUBLISHED' OR [state]='DRAFT'))
GO
-- Khối schema 129: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_lesson_versions] CHECK CONSTRAINT [ck_writing_version_state]
GO
-- Khối schema 130: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_lessons]  WITH CHECK ADD  CONSTRAINT [ck_writing_lifecycle] CHECK  (([lifecycle]='ARCHIVED' OR [lifecycle]='PUBLISHED' OR [lifecycle]='DRAFT'))
GO
-- Khối schema 131: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_lessons] CHECK CONSTRAINT [ck_writing_lifecycle]
GO
-- Khối schema 132: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_operations]  WITH CHECK ADD  CONSTRAINT [ck_writing_receipt] CHECK  ((isjson([receipt_json])=(1)))
GO
-- Khối schema 133: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_operations] CHECK CONSTRAINT [ck_writing_receipt]
GO
-- Khối schema 134: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_submissions]  WITH CHECK ADD  CONSTRAINT [ck_writing_submission] CHECK  (([word_count]>=(5) AND [word_count]<=(1000) AND datalength([submitted_text])<=(20000) AND isjson([segments_json])=(1)))
GO
-- Khối schema 135: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_submissions] CHECK CONSTRAINT [ck_writing_submission]
GO
-- Khối schema 136: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_task_type_audit]  WITH CHECK ADD  CONSTRAINT [ck_writing_type_audit_json] CHECK  ((isjson([document_json])=(1)))
GO
-- Khối schema 137: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_task_type_audit] CHECK CONSTRAINT [ck_writing_type_audit_json]
GO
-- Khối schema 138: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_task_types]  WITH CHECK ADD  CONSTRAINT [ck_writing_task_type_code] CHECK  ((NOT [code] like ('%[^A-Z0-9_]%') collate Latin1_General_100_BIN2 AND [code] like ('[A-Z]%') collate Latin1_General_100_BIN2))
GO
-- Khối schema 139: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_task_types] CHECK CONSTRAINT [ck_writing_task_type_code]
GO
-- Khối schema 140: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_task_types]  WITH CHECK ADD  CONSTRAINT [ck_writing_task_type_fields] CHECK  ((len(ltrim(rtrim([name_vi])))>(0) AND len(ltrim(rtrim([name_en])))>(0) AND ([sort_order]>=(0) AND [sort_order]<=(9999)) AND [row_revision]>=(0)))
GO
-- Khối schema 141: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_task_types] CHECK CONSTRAINT [ck_writing_task_type_fields]
GO
-- Khối schema 142: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_works]  WITH CHECK ADD  CONSTRAINT [ck_writing_draft_length] CHECK  ((datalength([draft_text])<=(20000)))
GO
-- Khối schema 143: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_works] CHECK CONSTRAINT [ck_writing_draft_length]
GO
-- Khối schema 144: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_works]  WITH CHECK ADD  CONSTRAINT [ck_writing_edit_ref] CHECK  (([lifecycle]='OPEN' AND [mode]='EDITING' AND [active_edit_ref] IS NOT NULL OR ([lifecycle]<>'OPEN' OR [mode]='REVIEW') AND [active_edit_ref] IS NULL))
GO
-- Khối schema 145: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_works] CHECK CONSTRAINT [ck_writing_edit_ref]
GO
-- Khối schema 146: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_works]  WITH CHECK ADD  CONSTRAINT [ck_writing_work_state] CHECK  ((([lifecycle]='CANCELLED' OR [lifecycle]='CLOSED' OR [lifecycle]='OPEN') AND ([mode]='REVIEW' OR [mode]='EDITING')))
GO
-- Khối schema 147: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_works] CHECK CONSTRAINT [ck_writing_work_state]
GO
-- Khối schema 148: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 149: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 150: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.

-- Bản đã publish chỉ được đổi trạng thái; nội dung/identity/version không bị viết đè.
CREATE   TRIGGER [dbo].[writing_version_immutable] ON [dbo].[writing_lesson_versions] AFTER UPDATE AS
BEGIN
 IF EXISTS(SELECT 1 FROM deleted d JOIN inserted i ON i.id=d.id WHERE d.state<>'DRAFT' AND (i.document_json<>d.document_json OR i.lesson_id<>d.lesson_id OR i.version_number<>d.version_number OR i.title<>d.title OR i.level<>d.level OR i.task_type<>d.task_type)) THROW 51002,N'Published Writing content is immutable.',1;
END;

GO
-- Khối schema 151: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_lesson_versions] ENABLE TRIGGER [writing_version_immutable]
GO
-- Khối schema 152: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 153: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 154: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.

-- Chặn sửa/xóa snapshot bằng lệnh thông thường; purge do chủ dự án duyệt cần quy trình riêng có backup.
CREATE   TRIGGER [dbo].[writing_submission_immutable] ON [dbo].[writing_submissions] INSTEAD OF UPDATE,DELETE AS THROW 51001,N'Writing submissions are immutable; approved privacy purge required.',1;

GO
-- Khối schema 155: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[writing_submissions] ENABLE TRIGGER [writing_submission_immutable]
GO
-- Tạm tắt constraint của dbo.module_topic_audit trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[module_topic_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.module_topics trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[module_topics] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.writing_content_audit trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[writing_content_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.writing_evaluation_results trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[writing_evaluation_results] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.writing_evaluations trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[writing_evaluations] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.writing_lesson_versions trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[writing_lesson_versions] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.writing_lessons trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[writing_lessons] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.writing_operations trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[writing_operations] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.writing_submissions trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[writing_submissions] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.writing_task_type_audit trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[writing_task_type_audit] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.writing_task_types trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[writing_task_types] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.writing_works trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[writing_works] NOCHECK CONSTRAINT ALL;
GO
-- Seed dbo.writing_lesson_versions: 15 dòng CATALOG; giữ ID nội dung, không mang dữ liệu người học/provider.
INSERT dbo.[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'11110000-0000-4000-8000-000000000001',N'11100000-0000-4000-8000-000000000001',1,N'PUBLISHED',N'A place near my home',N'A1',N'DESCRIPTION',NULL,N'{"title":"A place near my home","level":"A1","type":"DESCRIPTION","categoryId":null,"summary":{"vi":"Giới thiệu một địa điểm quen thuộc và lý do bạn thích nơi đó.","en":"Describe a familiar place and explain why you like it."},"prompt":"Describe a place near your home. You may invent the place. Say where it is, what you can do there and why you like it.","recipient":"A new neighbour","purpose":"Describe a familiar place","points":[{"id":"point-1","text":"What is the place, and where is it?"},{"id":"point-2","text":"What can you do there?"},{"id":"point-3","text":"Why do you like it?"}],"min":30,"max":60,"minutes":10,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Review level suitability and AI feedback quality before public release.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:09:39.1857381');
INSERT dbo.[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'11110000-0000-4000-8000-000000000002',N'11100000-0000-4000-8000-000000000002',1,N'PUBLISHED',N'An invitation for Saturday',N'A1',N'EMAIL',NULL,N'{"title":"An invitation for Saturday","level":"A1","type":"EMAIL","categoryId":null,"summary":{"vi":"Viết lời nhắn ngắn mời một người bạn tham gia hoạt động cuối tuần.","en":"Write a short message inviting a friend to a weekend activity."},"prompt":"Write a short message to your friend Sam. Invite Sam to do an activity with you on Saturday. Say what the activity is, where and when to meet, and what to bring. You may invent the details.","recipient":"Your friend Sam","purpose":"Make a clear and friendly invitation","points":[{"id":"point-1","text":"What do you want to do together?"},{"id":"point-2","text":"Where and when can you meet?"},{"id":"point-3","text":"What should Sam bring?"}],"min":30,"max":60,"minutes":10,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Review level suitability and AI feedback quality before public release.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:09:39.1857381');
INSERT dbo.[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'11110000-0000-4000-8000-000000000003',N'11100000-0000-4000-8000-000000000003',1,N'PUBLISHED',N'Meet our new club member',N'A1',N'DESCRIPTION',NULL,N'{"title":"Meet our new club member","level":"A1","type":"DESCRIPTION","categoryId":null,"summary":{"vi":"Giới thiệu một nhân vật giả định với câu lạc bộ tiếng Anh.","en":"Introduce an imaginary person to your English club."},"prompt":"Your English club has a new member. Invent a person and write a short introduction for the club noticeboard. Give a first name, say what the person likes doing, and describe when they can join club activities. Do not use real contact details.","recipient":"Members of an English club","purpose":"Introduce a person using simple familiar information","points":[{"id":"point-1","text":"What is the person’s first name?"},{"id":"point-2","text":"What does this person like doing?"},{"id":"point-3","text":"When can the person come to the club?"}],"min":30,"max":60,"minutes":10,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Review level suitability and AI feedback quality before public release.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:09:39.1867378');
INSERT dbo.[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'11110000-0000-4000-8000-000000000004',N'11100000-0000-4000-8000-000000000004',1,N'SUPERSEDED',N'A weekend worth sharing',N'A2',N'EMAIL',NULL,N'{"title":"A weekend worth sharing","level":"A2","type":"EMAIL","categoryId":null,"summary":{"vi":"Kể về chuyến đi cuối tuần và rủ bạn cùng đi lần tới.","en":"Describe a weekend visit and invite a friend next time."},"prompt":"Your friend Alex wants to hear about your weekend. Write an email about a place you visited. Tell Alex what you did, say what you enjoyed, and invite Alex to go there with you next time. The visit may be real or imagined.","recipient":"Your friend Alex","purpose":"Share an experience and make an invitation","points":[{"id":"point-1","text":"Where did you go, and what did you do?"},{"id":"point-2","text":"What did you enjoy about the visit?"},{"id":"point-3","text":"When could you go there with Alex?"}],"min":60,"max":100,"minutes":15,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Review level suitability and AI feedback quality before public release.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:09:39.1867378');
INSERT dbo.[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'11110000-0000-4000-8000-000000000005',N'11100000-0000-4000-8000-000000000005',1,N'PUBLISHED',N'A change to our plans',N'A2',N'EMAIL',NULL,N'{"title":"A change to our plans","level":"A2","type":"EMAIL","categoryId":null,"summary":{"vi":"Giải thích một thay đổi trong kế hoạch và đề xuất thời gian gặp mới.","en":"Explain a change of plan and suggest a new meeting time."},"prompt":"You planned to meet your friend Jamie at a park on Friday, but you cannot go. Write Jamie an email. Explain the change, give a simple reason, and suggest another day and an activity. You may use an imaginary reason.","recipient":"Your friend Jamie","purpose":"Explain a change and agree on a new plan","points":[{"id":"point-1","text":"What plan has changed?"},{"id":"point-2","text":"Why can you not meet on Friday?"},{"id":"point-3","text":"What new day and activity do you suggest?"}],"min":60,"max":100,"minutes":15,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Review level suitability and AI feedback quality before public release.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:09:39.1867378');
INSERT dbo.[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'11110000-0000-4000-8000-000000000006',N'11100000-0000-4000-8000-000000000006',1,N'PUBLISHED',N'A useful new skill',N'A2',N'DESCRIPTION',NULL,N'{"title":"A useful new skill","level":"A2","type":"DESCRIPTION","categoryId":null,"summary":{"vi":"Kể cách bạn học một kỹ năng đơn giản và khi nào kỹ năng đó hữu ích.","en":"Describe learning a simple skill and when it is useful."},"prompt":"A student newsletter is collecting short pieces about learning something new. Describe a simple skill you learned, how you practised it, and a time it helped you. The experience may be real or imagined.","recipient":"Readers of a student newsletter","purpose":"Describe a learning experience in a simple sequence","points":[{"id":"point-1","text":"What skill did you learn?"},{"id":"point-2","text":"How did you practise it?"},{"id":"point-3","text":"When was the skill useful?"}],"min":60,"max":100,"minutes":15,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Review level suitability and AI feedback quality before public release.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:09:39.1867378');
INSERT dbo.[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'11110000-0000-4000-8000-000000000007',N'11100000-0000-4000-8000-000000000007',1,N'PUBLISHED',N'A small problem, a clear request',N'B1',N'EMAIL',NULL,N'{"title":"A small problem, a clear request","level":"B1","type":"EMAIL","categoryId":null,"summary":{"vi":"Giải thích một vấn đề tại nơi lưu trú và đề nghị hỗ trợ lịch sự.","en":"Explain a problem at your accommodation and ask politely for help."},"prompt":"You are staying in a guesthouse. The desk lamp in your room does not work, and you need it for an evening course. Write an email to the manager explaining the problem, why it matters and what help you would like. You may invent all details.","recipient":"The guesthouse manager","purpose":"Explain a problem and request help politely","points":[{"id":"point-1","text":"Explain the problem and when it started."},{"id":"point-2","text":"Say why you need the lamp."},{"id":"point-3","text":"Make a clear, polite request."}],"min":100,"max":160,"minutes":20,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Review level suitability and AI feedback quality before public release.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:09:39.1867378');
INSERT dbo.[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'11110000-0000-4000-8000-000000000008',N'11100000-0000-4000-8000-000000000008',1,N'PUBLISHED',N'An unexpected lesson',N'B1',N'DESCRIPTION',NULL,N'{"title":"An unexpected lesson","level":"B1","type":"DESCRIPTION","categoryId":null,"summary":{"vi":"Kể một lần kế hoạch thay đổi và điều bạn học từ trải nghiệm đó.","en":"Describe a changed plan and what you learned from the experience."},"prompt":"Write for a student magazine about a real or imagined occasion when a plan changed unexpectedly. Explain what you had planned, what happened instead, how you reacted and what you learned from the experience.","recipient":"Readers of a student magazine","purpose":"Tell a connected story and reflect on it","points":[{"id":"point-1","text":"Describe the original plan."},{"id":"point-2","text":"Explain what changed and how you reacted."},{"id":"point-3","text":"Say what you learned."}],"min":100,"max":160,"minutes":20,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Review level suitability and AI feedback quality before public release.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:09:39.1867378');
INSERT dbo.[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'11110000-0000-4000-8000-000000000009',N'11100000-0000-4000-8000-000000000009',1,N'PUBLISHED',N'A club activity that welcomes everyone',N'B1',N'OPINION',NULL,N'{"title":"A club activity that welcomes everyone","level":"B1","type":"OPINION","categoryId":null,"summary":{"vi":"Đề xuất hoạt động câu lạc bộ và giải thích cách giúp người mới tham gia.","en":"Recommend a club activity and explain how newcomers could join."},"prompt":"Your English club can add one monthly activity. Some members want a film discussion; others want a simple board-game evening. Write a short proposal recommending one option. Explain your reasons, consider a possible difficulty and suggest how to welcome new members.","recipient":"The English club organiser","purpose":"Recommend an activity with reasons and practical support","points":[{"id":"point-1","text":"Recommend one activity and give reasons."},{"id":"point-2","text":"Consider a difficulty for some members."},{"id":"point-3","text":"Explain how new members could take part."}],"min":100,"max":160,"minutes":20,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Review level suitability and AI feedback quality before public release.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:09:39.1867378');
INSERT dbo.[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'11110000-0000-4000-8000-000000000010',N'11100000-0000-4000-8000-000000000010',1,N'PUBLISHED',N'Should our town try a car-free day?',N'B2',N'OPINION',NULL,N'{"title":"Should our town try a car-free day?","level":"B2","type":"OPINION","categoryId":null,"summary":{"vi":"Cân nhắc lợi ích, khó khăn và cách tổ chức một ngày không ô tô.","en":"Weigh the benefits, difficulties and practicalities of a car-free day."},"prompt":"Your local community website is discussing a monthly car-free day in the town centre. Write a short article giving your opinion. Consider a benefit and a difficulty, then suggest how the town could make the idea work fairly for different residents.","recipient":"Readers of a community website","purpose":"Develop and support a balanced opinion","points":[{"id":"point-1","text":"State your opinion and explain a benefit."},{"id":"point-2","text":"Consider a difficulty for some residents."},{"id":"point-3","text":"Suggest a practical way forward."}],"min":160,"max":250,"minutes":25,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Review level suitability and AI feedback quality before public release.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:09:39.1877391');
INSERT dbo.[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'11110000-0000-4000-8000-000000000011',N'11100000-0000-4000-8000-000000000011',1,N'PUBLISHED',N'A better shared space',N'B2',N'OPINION',NULL,N'{"title":"A better shared space","level":"B2","type":"OPINION","categoryId":null,"summary":{"vi":"Cân nhắc nhu cầu học yên tĩnh và sinh hoạt nhóm trong một phòng dùng chung.","en":"Balance quiet study and group activities in a shared room."},"prompt":"A community centre has one empty room. Some residents want a quiet study space; others prefer a space for group activities. Give your opinion, discuss both needs and propose a realistic arrangement. Explain how the room could be managed fairly.","recipient":"The community centre committee","purpose":"Compare different needs and justify a practical proposal","points":[{"id":"point-1","text":"Explain the needs of both groups."},{"id":"point-2","text":"Support your preferred arrangement."},{"id":"point-3","text":"Suggest how the room could be managed fairly."}],"min":160,"max":250,"minutes":25,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Review level suitability and AI feedback quality before public release.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:09:39.1877391');
INSERT dbo.[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'11110000-0000-4000-8000-000000000012',N'11100000-0000-4000-8000-000000000012',1,N'PUBLISHED',N'Making flexible study work',N'B2',N'EMAIL',NULL,N'{"title":"Making flexible study work","level":"B2","type":"EMAIL","categoryId":null,"summary":{"vi":"Đánh giá đề xuất học linh hoạt và đưa ra khuyến nghị có cân nhắc.","en":"Evaluate a flexible-study proposal and make a balanced recommendation."},"prompt":"Your evening-course coordinator proposes replacing one weekly classroom session with independent online study. Write an email responding to the proposal. Evaluate a benefit and a concern for different learners, recommend a suitable approach and suggest how the course could judge whether it works.","recipient":"The evening-course coordinator","purpose":"Evaluate a proposal and make a reasoned recommendation","points":[{"id":"point-1","text":"Evaluate a benefit and a concern for learners."},{"id":"point-2","text":"Recommend an approach and justify your view."},{"id":"point-3","text":"Suggest a practical way to review the results."}],"min":160,"max":250,"minutes":25,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Review level suitability and AI feedback quality before public release.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:09:39.1877391');
INSERT dbo.[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'711ccb04-9d4b-434d-913d-2320f9085800',N'11100000-0000-4000-8000-000000000004',4,N'PUBLISHED',N'A weekend worth sharing',N'A2',N'STORY',NULL,N'{"title":"A weekend worth sharing","level":"A2","type":"STORY","categoryId":null,"summary":{"vi":"Kể về chuyến đi cuối tuần và rủ bạn cùng đi lần tới.","en":"Describe a weekend visit and invite a friend next time."},"prompt":"Your friend Alex wants to hear about your weekend. Write an email about a place you visited. Tell Alex what you did, say what you enjoyed, and invite Alex to go there with you next time. The visit may be real or imagined.","recipient":"Your friend Alex","purpose":"Share an experience and make an invitation","points":[{"id":"point-1","text":"Where did you go, and what did you do?"},{"id":"point-2","text":"What did you enjoy about the visit?"},{"id":"point-3","text":"When could you go there with Alex?"}],"min":60,"max":100,"minutes":15,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout; original editorial content. Independent pedagogical calibration and public privacy review are pending.","rubricVersion":"TN_GENERAL_WRITING_V1"}',1,N'2026-11-29T18:38:28.5569110');
INSERT dbo.[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'd9342dac-e9f5-4cb1-8fb1-95084f154b42',N'11100000-0000-4000-8000-000000000004',2,N'SUPERSEDED',N'A weekend worth sharing',N'A2',N'EMAIL',NULL,N'{"title":"A weekend worth sharing","level":"A2","type":"EMAIL","categoryId":null,"summary":{"vi":"Kể về chuyến đi cuối tuần và rủ bạn cùng đi lần tới.","en":"Describe a weekend visit and invite a friend next time."},"prompt":"Your friend Alex wants to hear about your weekend. Write an email about a place you visited. Tell Alex what you did, say what you enjoyed, and invite Alex to go there with you next time. The visit may be real or imagined.","recipient":"Your friend Alex","purpose":"Share an experience and make an invitation","points":[{"id":"point-1","text":"Where did you go, and what did you do?"},{"id":"point-2","text":"What did you enjoy about the visit?"},{"id":"point-3","text":"When could you go there with Alex?"}],"min":60,"max":100,"minutes":15,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout. Original editorial task reviewed for clarity and privacy; independent pedagogical calibration is still pending.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T21:31:44.5196545');
INSERT dbo.[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) VALUES(N'2a93c50c-9e7a-423d-a6d0-f336b752b6a8',N'11100000-0000-4000-8000-000000000004',3,N'SUPERSEDED',N'A weekend worth sharing',N'A2',N'EMAIL',NULL,N'{"title":"A weekend worth sharing","level":"A2","type":"EMAIL","categoryId":null,"summary":{"vi":"Kể về chuyến đi cuối tuần và rủ bạn cùng đi lần tới.","en":"Describe a weekend visit and invite a friend next time."},"prompt":"Your friend Alex wants to hear about your weekend. Write an email about a place you visited. Tell Alex what you did, say what you enjoyed, and invite Alex to go there with you next time. The visit may be real or imagined.","recipient":"Your friend Alex","purpose":"Share an experience and make an invitation","points":[{"id":"point-1","text":"Where did you go, and what did you do?"},{"id":"point-2","text":"What did you enjoy about the visit?"},{"id":"point-3","text":"When could you go there with Alex?"}],"min":60,"max":100,"minutes":15,"checklist":[{"vi":"Tôi đã đề cập đủ các ý trong đề.","en":"I have covered the required content points."},{"vi":"Tôi đã kiểm tra cách nối ý, câu và dấu câu.","en":"I have checked the order of ideas, sentences and punctuation."}],"rights":"TNEnglish original editorial task, authored for this project in November 2026; no third-party exercise text or personal learner data. Local editorial review; independent pedagogical calibration pending.","editorialNotes":"Local rollout; original editorial content. Independent pedagogical calibration and public privacy review are pending.","rubricVersion":"TN_GENERAL_WRITING_V1"}',0,N'2026-11-28T22:03:37.1796514');
GO
-- Seed dbo.writing_lessons: 12 dòng CATALOG; giữ ID nội dung, không mang dữ liệu người học/provider.
INSERT dbo.[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'11100000-0000-4000-8000-000000000001',N'PUBLISHED',N'11110000-0000-4000-8000-000000000001',0,0,N'2026-11-28T21:09:39.1846719',N'2026-11-28T21:09:39.1846719');
INSERT dbo.[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'11100000-0000-4000-8000-000000000002',N'PUBLISHED',N'11110000-0000-4000-8000-000000000002',0,0,N'2026-11-28T21:09:39.1857381',N'2026-11-28T21:09:39.1857381');
INSERT dbo.[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'11100000-0000-4000-8000-000000000003',N'PUBLISHED',N'11110000-0000-4000-8000-000000000003',0,0,N'2026-11-28T21:09:39.1867378',N'2026-11-28T21:09:39.1867378');
INSERT dbo.[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'11100000-0000-4000-8000-000000000004',N'PUBLISHED',N'711ccb04-9d4b-434d-913d-2320f9085800',0,11,N'2026-11-28T21:09:39.1867378',N'2026-11-29T18:38:28.5618553');
INSERT dbo.[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'11100000-0000-4000-8000-000000000005',N'PUBLISHED',N'11110000-0000-4000-8000-000000000005',0,0,N'2026-11-28T21:09:39.1867378',N'2026-11-28T21:09:39.1867378');
INSERT dbo.[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'11100000-0000-4000-8000-000000000006',N'PUBLISHED',N'11110000-0000-4000-8000-000000000006',0,0,N'2026-11-28T21:09:39.1867378',N'2026-11-28T21:09:39.1867378');
INSERT dbo.[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'11100000-0000-4000-8000-000000000007',N'PUBLISHED',N'11110000-0000-4000-8000-000000000007',0,0,N'2026-11-28T21:09:39.1867378',N'2026-11-28T21:09:39.1867378');
INSERT dbo.[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'11100000-0000-4000-8000-000000000008',N'PUBLISHED',N'11110000-0000-4000-8000-000000000008',0,0,N'2026-11-28T21:09:39.1867378',N'2026-11-28T21:09:39.1867378');
INSERT dbo.[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'11100000-0000-4000-8000-000000000009',N'PUBLISHED',N'11110000-0000-4000-8000-000000000009',0,0,N'2026-11-28T21:09:39.1867378',N'2026-11-28T21:09:39.1867378');
INSERT dbo.[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'11100000-0000-4000-8000-000000000010',N'PUBLISHED',N'11110000-0000-4000-8000-000000000010',0,0,N'2026-11-28T21:09:39.1867378',N'2026-11-28T21:09:39.1867378');
INSERT dbo.[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'11100000-0000-4000-8000-000000000011',N'PUBLISHED',N'11110000-0000-4000-8000-000000000011',0,0,N'2026-11-28T21:09:39.1877391',N'2026-11-28T21:09:39.1877391');
INSERT dbo.[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) VALUES(N'11100000-0000-4000-8000-000000000012',N'PUBLISHED',N'11110000-0000-4000-8000-000000000012',0,0,N'2026-11-28T21:09:39.1877391',N'2026-11-28T21:09:39.1877391');
GO
-- Seed dbo.writing_task_types: 4 dòng CATALOG; giữ ID nội dung, không mang dữ liệu người học/provider.
INSERT dbo.[writing_task_types]([id],[code],[name_vi],[name_en],[description_vi],[description_en],[sort_order],[active],[row_revision],[created_at],[updated_at]) VALUES(N'2d0c8adf-f0a6-43df-8673-31e3a8231466',N'DESCRIPTION',N'Miêu tả và kể chuyện',N'Description and narrative',N'',N'',20,1,0,N'2026-11-29T18:19:44.4092092',N'2026-11-29T18:19:44.4092092');
INSERT dbo.[writing_task_types]([id],[code],[name_vi],[name_en],[description_vi],[description_en],[sort_order],[active],[row_revision],[created_at],[updated_at]) VALUES(N'5453528e-c166-4e4d-92fa-6a71612effb7',N'EMAIL',N'Email và lời nhắn',N'Email and messages',N'',N'',10,1,0,N'2026-11-29T18:19:44.4092092',N'2026-11-29T18:19:44.4092092');
INSERT dbo.[writing_task_types]([id],[code],[name_vi],[name_en],[description_vi],[description_en],[sort_order],[active],[row_revision],[created_at],[updated_at]) VALUES(N'ac5791c6-f9a2-4e3c-bd9a-98c16d8b22d2',N'STORY',N'Kể chuyện',N'Story',N'',N'',1,1,1,N'2026-11-29T18:21:47.0962801',N'2026-11-29T18:21:50.3602758');
INSERT dbo.[writing_task_types]([id],[code],[name_vi],[name_en],[description_vi],[description_en],[sort_order],[active],[row_revision],[created_at],[updated_at]) VALUES(N'1f8c5b90-f048-4abf-adad-bb41b12f4118',N'OPINION',N'Trình bày quan điểm',N'Opinion',N'',N'',30,1,0,N'2026-11-29T18:19:44.4092092',N'2026-11-29T18:19:44.4092092');
GO
-- Xác minh FK/CHECK dbo.module_topic_audit trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[module_topic_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.module_topics trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[module_topics] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.writing_content_audit trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[writing_content_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.writing_evaluation_results trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[writing_evaluation_results] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.writing_evaluations trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[writing_evaluations] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.writing_lesson_versions trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[writing_lesson_versions] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.writing_lessons trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[writing_lessons] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.writing_operations trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[writing_operations] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.writing_submissions trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[writing_submissions] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.writing_task_type_audit trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[writing_task_type_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.writing_task_types trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[writing_task_types] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.writing_works trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[writing_works] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh đầy đủ số bảng và số dòng trước khi xác nhận READY.
IF (SELECT COUNT_BIG(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation')<>12 THROW 51148,N'Số bảng bootstrap không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[module_topic_audit])<>0 THROW 51148,N'Số dòng module_topic_audit không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[module_topics])<>0 THROW 51148,N'Số dòng module_topics không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[writing_content_audit])<>0 THROW 51148,N'Số dòng writing_content_audit không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[writing_evaluation_results])<>0 THROW 51148,N'Số dòng writing_evaluation_results không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[writing_evaluations])<>0 THROW 51148,N'Số dòng writing_evaluations không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[writing_lesson_versions])<>15 THROW 51148,N'Số dòng writing_lesson_versions không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[writing_lessons])<>12 THROW 51148,N'Số dòng writing_lessons không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[writing_operations])<>0 THROW 51148,N'Số dòng writing_operations không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[writing_submissions])<>0 THROW 51148,N'Số dòng writing_submissions không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[writing_task_type_audit])<>0 THROW 51148,N'Số dòng writing_task_type_audit không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[writing_task_types])<>4 THROW 51148,N'Số dòng writing_task_types không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[writing_works])<>0 THROW 51148,N'Số dòng writing_works không khớp.',1;
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) THROW 51148,N'Constraint chưa trusted.',1;
UPDATE dbo.bootstrap_installation SET status=N'READY' WHERE package_id=N'tnenglish-clean-20261202_v4';
COMMIT TRANSACTION;
SELECT DB_NAME() AS database_name,package_id,status FROM dbo.bootstrap_installation;
GO
SET NOEXEC OFF;
GO
