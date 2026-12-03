/* 193 - DDL đích của migration 182, không seed hay mở transaction độc lập.
Chỉ được include từ 182 sau khi kiểm tra target rỗng và mở transaction.
182 khóa nguồn và kiểm metadata ngay sau DDL này, trước bất kỳ copy nào.
Rollback: transaction ngoài của 182 rollback toàn bộ schema mới. Không dùng trực tiếp. */
IF @@TRANCOUNT=0 THROW 51182,N'DDL migration phải chạy bên trong transaction 182.',1;
GO
-- Tạo schema reading nếu chưa có trong target đã được xác minh rỗng.
IF SCHEMA_ID(N'reading') IS NULL EXEC(N'CREATE SCHEMA [reading] AUTHORIZATION dbo');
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
-- Khối schema 19: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 20: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 21: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 22: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 23: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 24: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 25: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 26: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 27: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 28: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 29: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 30: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 31: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 32: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 33: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 34: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 35: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 36: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 37: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
-- Khối schema 38: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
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
-- Khối schema 53: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 54: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [ix_reading_ai_usage_time] ON [reading].[reading_ai_usage]
(
	[created_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 55: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 56: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [ix_reading_ai_usage_user] ON [reading].[reading_ai_usage]
(
	[user_id] ASC,
	[created_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 57: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 58: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [ix_reading_history] ON [reading].[reading_attempts]
(
	[user_id] ASC,
	[updated_at] DESC,
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 59: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 60: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE UNIQUE NONCLUSTERED INDEX [uq_reading_active] ON [reading].[reading_attempts]
(
	[user_id] ASC,
	[lesson_id] ASC
)
WHERE ([status]='IN_PROGRESS')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 61: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 62: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [ix_reading_catalog] ON [reading].[reading_lesson_versions]
(
	[state] ASC,
	[level] ASC,
	[category_id] ASC,
	[published_at] DESC
)
INCLUDE([title],[word_count],[slot_count],[lesson_id]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 63: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE UNIQUE NONCLUSTERED INDEX [uq_reading_one_draft] ON [reading].[reading_lesson_versions]
(
	[lesson_id] ASC
)
WHERE ([state]='DRAFT')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 64: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE UNIQUE NONCLUSTERED INDEX [uq_reading_one_live] ON [reading].[reading_lesson_versions]
(
	[lesson_id] ASC
)
WHERE ([state]='PUBLISHED')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 65: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[module_topics] ADD  DEFAULT ((1)) FOR [is_active]
GO
-- Khối schema 66: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[module_topics] ADD  DEFAULT ((0)) FOR [topic_version]
GO
-- Khối schema 67: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_ai_explanations] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khối schema 68: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_ai_usage] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 69: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_attempt_answers] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khối schema 70: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_attempts] ADD  DEFAULT ('IN_PROGRESS') FOR [status]
GO
-- Khối schema 71: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_attempts] ADD  DEFAULT ((0)) FOR [attempt_revision]
GO
-- Khối schema 72: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_attempts] ADD  DEFAULT (sysutcdatetime()) FOR [started_at]
GO
-- Khối schema 73: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_attempts] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khối schema 74: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_attempts] ADD  DEFAULT ((1)) FOR [scoring_policy_version]
GO
-- Khối schema 75: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_attempts] ADD  DEFAULT ((0)) FOR [seen_feedback_before_start]
GO
-- Khối schema 76: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_content_audit] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 77: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_lesson_versions] ADD  DEFAULT ((0)) FOR [word_count]
GO
-- Khối schema 78: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_lesson_versions] ADD  DEFAULT ((0)) FOR [slot_count]
GO
-- Khối schema 79: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_lesson_versions] ADD  DEFAULT ((1)) FOR [schema_version]
GO
-- Khối schema 80: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_lesson_versions] ADD  DEFAULT ('EXACT_NORMALIZED_V1') FOR [normalizer_version]
GO
-- Khối schema 81: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_lesson_versions] ADD  DEFAULT ((0)) FOR [row_revision]
GO
-- Khối schema 82: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_lessons] ADD  DEFAULT ('DRAFT') FOR [lifecycle]
GO
-- Khối schema 83: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_lessons] ADD  DEFAULT ((0)) FOR [access_blocked]
GO
-- Khối schema 84: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_lessons] ADD  DEFAULT ((0)) FOR [row_revision]
GO
-- Khối schema 85: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_lessons] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 86: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_lessons] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khối schema 87: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_operations] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 88: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[module_topic_audit]  WITH CHECK ADD FOREIGN KEY([topic_id])
REFERENCES [reading].[module_topics] ([id])
GO
-- Khối schema 89: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_ai_explanations]  WITH CHECK ADD  CONSTRAINT [fk_reading_ai_result] FOREIGN KEY([attempt_id], [slot_id])
REFERENCES [reading].[reading_attempt_results] ([attempt_id], [slot_id])
GO
-- Khối schema 90: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_ai_explanations] CHECK CONSTRAINT [fk_reading_ai_result]
GO
-- Khối schema 91: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_attempt_answers]  WITH CHECK ADD FOREIGN KEY([attempt_id])
REFERENCES [reading].[reading_attempts] ([id])
GO
-- Khối schema 92: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_attempt_results]  WITH CHECK ADD FOREIGN KEY([attempt_id])
REFERENCES [reading].[reading_attempts] ([id])
GO
-- Khối schema 93: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_attempts]  WITH CHECK ADD  CONSTRAINT [fk_reading_attempt_version] FOREIGN KEY([lesson_id], [version_id])
REFERENCES [reading].[reading_lesson_versions] ([lesson_id], [id])
GO
-- Khối schema 94: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_attempts] CHECK CONSTRAINT [fk_reading_attempt_version]
GO
-- Khối schema 95: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_content_audit]  WITH CHECK ADD FOREIGN KEY([lesson_id])
REFERENCES [reading].[reading_lessons] ([id])
GO
-- Khối schema 96: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_lesson_versions]  WITH CHECK ADD FOREIGN KEY([category_id])
REFERENCES [reading].[module_topics] ([id])
GO
-- Khối schema 97: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_lesson_versions]  WITH CHECK ADD FOREIGN KEY([lesson_id])
REFERENCES [reading].[reading_lessons] ([id])
GO
-- Khối schema 98: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_lessons]  WITH CHECK ADD  CONSTRAINT [fk_reading_live_version] FOREIGN KEY([id], [published_version_id])
REFERENCES [reading].[reading_lesson_versions] ([lesson_id], [id])
GO
-- Khối schema 99: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_lessons] CHECK CONSTRAINT [fk_reading_live_version]
GO
-- Khối schema 100: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_ai_explanations]  WITH CHECK ADD  CONSTRAINT [ck_reading_ai_feedback] CHECK  (([feedback] IS NULL OR ([feedback]='UNCLEAR' OR [feedback]='HELPFUL')))
GO
-- Khối schema 101: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_ai_explanations] CHECK CONSTRAINT [ck_reading_ai_feedback]
GO
-- Khối schema 102: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_ai_explanations]  WITH CHECK ADD  CONSTRAINT [ck_reading_ai_language] CHECK  (([language]='en' OR [language]='vi'))
GO
-- Khối schema 103: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_ai_explanations] CHECK CONSTRAINT [ck_reading_ai_language]
GO
-- Khối schema 104: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_ai_explanations]  WITH CHECK ADD  CONSTRAINT [ck_reading_ai_payload] CHECK  (([payload_json] IS NULL OR isjson([payload_json])=(1)))
GO
-- Khối schema 105: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_ai_explanations] CHECK CONSTRAINT [ck_reading_ai_payload]
GO
-- Khối schema 106: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_ai_explanations]  WITH CHECK ADD  CONSTRAINT [ck_reading_ai_ready] CHECK  (([state]<>'READY' OR [payload_json] IS NOT NULL AND [expires_at] IS NOT NULL))
GO
-- Khối schema 107: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_ai_explanations] CHECK CONSTRAINT [ck_reading_ai_ready]
GO
-- Khối schema 108: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_ai_explanations]  WITH CHECK ADD  CONSTRAINT [ck_reading_ai_state] CHECK  (([state]='FAILED' OR [state]='READY' OR [state]='PENDING'))
GO
-- Khối schema 109: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_ai_explanations] CHECK CONSTRAINT [ck_reading_ai_state]
GO
-- Khối schema 110: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_attempt_answers]  WITH CHECK ADD  CONSTRAINT [ck_reading_answer_json] CHECK  ((isjson([answer_json])=(1)))
GO
-- Khối schema 111: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_attempt_answers] CHECK CONSTRAINT [ck_reading_answer_json]
GO
-- Khối schema 112: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_attempt_answers]  WITH CHECK ADD  CONSTRAINT [ck_reading_answer_state] CHECK  (([answer_state]='UNANSWERED' OR [answer_state]='ANSWERED'))
GO
-- Khối schema 113: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_attempt_answers] CHECK CONSTRAINT [ck_reading_answer_state]
GO
-- Khối schema 114: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_attempt_results]  WITH CHECK ADD  CONSTRAINT [ck_reading_result_json] CHECK  ((isjson([result_json])=(1)))
GO
-- Khối schema 115: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_attempt_results] CHECK CONSTRAINT [ck_reading_result_json]
GO
-- Khối schema 116: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_attempts]  WITH CHECK ADD  CONSTRAINT [ck_reading_attempt_status] CHECK  (([status]='CANCELLED' OR [status]='ABANDONED' OR [status]='SUBMITTED' OR [status]='IN_PROGRESS'))
GO
-- Khối schema 117: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_attempts] CHECK CONSTRAINT [ck_reading_attempt_status]
GO
-- Khối schema 118: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_attempts]  WITH CHECK ADD  CONSTRAINT [ck_reading_score] CHECK  (([status]='SUBMITTED' AND [correct_count] IS NOT NULL AND [total]>(0) AND ([correct_count]>=(0) AND [correct_count]<=[total]) AND ([percentage]>=(0) AND [percentage]<=(100)) OR [status]<>'SUBMITTED' AND [correct_count] IS NULL AND [total] IS NULL AND [percentage] IS NULL))
GO
-- Khối schema 119: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_attempts] CHECK CONSTRAINT [ck_reading_score]
GO
-- Khối schema 120: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_lesson_versions]  WITH CHECK ADD  CONSTRAINT [ck_reading_version_json] CHECK  ((isjson([metadata_json])=(1) AND isjson([public_content_json])=(1) AND isjson([private_key_json])=(1)))
GO
-- Khối schema 121: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_lesson_versions] CHECK CONSTRAINT [ck_reading_version_json]
GO
-- Khối schema 122: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_lesson_versions]  WITH CHECK ADD  CONSTRAINT [ck_reading_version_state] CHECK  (([state]='SUPERSEDED' OR [state]='PUBLISHED' OR [state]='DRAFT'))
GO
-- Khối schema 123: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_lesson_versions] CHECK CONSTRAINT [ck_reading_version_state]
GO
-- Khối schema 124: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_lessons]  WITH CHECK ADD  CONSTRAINT [ck_reading_lifecycle] CHECK  (([lifecycle]='ARCHIVED' OR [lifecycle]='PUBLISHED' OR [lifecycle]='DRAFT'))
GO
-- Khối schema 125: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_lessons] CHECK CONSTRAINT [ck_reading_lifecycle]
GO
-- Khối schema 126: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_operations]  WITH CHECK ADD  CONSTRAINT [ck_reading_receipt_json] CHECK  ((isjson([receipt_json])=(1)))
GO
-- Khối schema 127: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [reading].[reading_operations] CHECK CONSTRAINT [ck_reading_receipt_json]
GO
-- Tạo schema writing nếu chưa có trong target đã được xác minh rỗng.
IF SCHEMA_ID(N'writing') IS NULL EXEC(N'CREATE SCHEMA [writing] AUTHORIZATION dbo');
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
-- Khối schema 60: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
-- Giữ ANSI_PADDING ON cho filtered index và INSERT; không dùng SET OFF do SMO sinh.
SET ANSI_PADDING ON
GO
-- Khối schema 61: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 62: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [ix_writing_jobs] ON [writing].[writing_evaluations]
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
CREATE NONCLUSTERED INDEX [ix_writing_quota] ON [writing].[writing_evaluations]
(
	[quota_date] ASC,
	[user_id] ASC,
	[is_retry] ASC
)
INCLUDE([state],[reservation_state]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 65: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE UNIQUE NONCLUSTERED INDEX [uq_writing_draft] ON [writing].[writing_lesson_versions]
(
	[lesson_id] ASC
)
WHERE ([state]='DRAFT')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 66: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE UNIQUE NONCLUSTERED INDEX [uq_writing_live] ON [writing].[writing_lesson_versions]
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
CREATE NONCLUSTERED INDEX [ix_writing_history] ON [writing].[writing_works]
(
	[user_id] ASC,
	[updated_at] DESC,
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 69: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE UNIQUE NONCLUSTERED INDEX [uq_writing_edit_ref] ON [writing].[writing_works]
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
CREATE UNIQUE NONCLUSTERED INDEX [uq_writing_open] ON [writing].[writing_works]
(
	[user_id] ASC,
	[lesson_id] ASC
)
WHERE ([lifecycle]='OPEN')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 72: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[module_topics] ADD  DEFAULT ((1)) FOR [is_active]
GO
-- Khối schema 73: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[module_topics] ADD  DEFAULT ((0)) FOR [topic_version]
GO
-- Khối schema 74: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_content_audit] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 75: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_evaluation_results] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 76: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_evaluations] ADD  DEFAULT ('QUEUED') FOR [state]
GO
-- Khối schema 77: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_evaluations] ADD  DEFAULT ('TN_GENERAL_WRITING_V1') FOR [prompt_version]
GO
-- Khối schema 78: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_evaluations] ADD  DEFAULT ('RESERVED') FOR [reservation_state]
GO
-- Khối schema 79: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_evaluations] ADD  DEFAULT ('UNKNOWN') FOR [usage_state]
GO
-- Khối schema 80: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_evaluations] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 81: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_lesson_versions] ADD  DEFAULT ('DRAFT') FOR [state]
GO
-- Khối schema 82: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_lesson_versions] ADD  DEFAULT ((0)) FOR [row_revision]
GO
-- Khối schema 83: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_lessons] ADD  DEFAULT ('DRAFT') FOR [lifecycle]
GO
-- Khối schema 84: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_lessons] ADD  DEFAULT ((0)) FOR [access_blocked]
GO
-- Khối schema 85: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_lessons] ADD  DEFAULT ((0)) FOR [row_revision]
GO
-- Khối schema 86: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_lessons] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 87: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_lessons] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khối schema 88: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_operations] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 89: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_submissions] ADD  DEFAULT (sysutcdatetime()) FOR [submitted_at]
GO
-- Khối schema 90: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_task_type_audit] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 91: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_task_types] ADD  DEFAULT (N'') FOR [description_vi]
GO
-- Khối schema 92: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_task_types] ADD  DEFAULT (N'') FOR [description_en]
GO
-- Khối schema 93: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_task_types] ADD  DEFAULT ((0)) FOR [sort_order]
GO
-- Khối schema 94: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_task_types] ADD  DEFAULT ((1)) FOR [active]
GO
-- Khối schema 95: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_task_types] ADD  DEFAULT ((0)) FOR [row_revision]
GO
-- Khối schema 96: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_task_types] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 97: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_task_types] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khối schema 98: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_works] ADD  DEFAULT ('OPEN') FOR [lifecycle]
GO
-- Khối schema 99: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_works] ADD  DEFAULT ('EDITING') FOR [mode]
GO
-- Khối schema 100: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_works] ADD  DEFAULT (N'') FOR [draft_text]
GO
-- Khối schema 101: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_works] ADD  DEFAULT ((0)) FOR [row_revision]
GO
-- Khối schema 102: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_works] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 103: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_works] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khối schema 104: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[module_topic_audit]  WITH CHECK ADD FOREIGN KEY([topic_id])
REFERENCES [writing].[module_topics] ([id])
GO
-- Khối schema 105: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_content_audit]  WITH CHECK ADD FOREIGN KEY([lesson_id])
REFERENCES [writing].[writing_lessons] ([id])
GO
-- Khối schema 106: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_evaluation_results]  WITH CHECK ADD FOREIGN KEY([evaluation_id])
REFERENCES [writing].[writing_evaluations] ([id])
GO
-- Khối schema 107: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_evaluations]  WITH CHECK ADD FOREIGN KEY([submission_id])
REFERENCES [writing].[writing_submissions] ([id])
GO
-- Khối schema 108: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_lesson_versions]  WITH CHECK ADD FOREIGN KEY([category_id])
REFERENCES [writing].[module_topics] ([id])
GO
-- Khối schema 109: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_lesson_versions]  WITH CHECK ADD FOREIGN KEY([lesson_id])
REFERENCES [writing].[writing_lessons] ([id])
GO
-- Khối schema 110: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_lesson_versions]  WITH CHECK ADD  CONSTRAINT [fk_writing_version_type] FOREIGN KEY([task_type])
REFERENCES [writing].[writing_task_types] ([code])
GO
-- Khối schema 111: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_lesson_versions] CHECK CONSTRAINT [fk_writing_version_type]
GO
-- Khối schema 112: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_lessons]  WITH CHECK ADD  CONSTRAINT [fk_writing_live] FOREIGN KEY([id], [published_version_id])
REFERENCES [writing].[writing_lesson_versions] ([lesson_id], [id])
GO
-- Khối schema 113: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_lessons] CHECK CONSTRAINT [fk_writing_live]
GO
-- Khối schema 114: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_submissions]  WITH CHECK ADD FOREIGN KEY([work_id])
REFERENCES [writing].[writing_works] ([id])
GO
-- Khối schema 115: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_task_type_audit]  WITH CHECK ADD FOREIGN KEY([type_id])
REFERENCES [writing].[writing_task_types] ([id])
GO
-- Khối schema 116: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_works]  WITH CHECK ADD  CONSTRAINT [fk_writing_work_version] FOREIGN KEY([lesson_id], [version_id])
REFERENCES [writing].[writing_lesson_versions] ([lesson_id], [id])
GO
-- Khối schema 117: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_works] CHECK CONSTRAINT [fk_writing_work_version]
GO
-- Khối schema 118: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_evaluation_results]  WITH CHECK ADD  CONSTRAINT [ck_writing_result_json] CHECK  ((isjson([report_json])=(1)))
GO
-- Khối schema 119: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_evaluation_results] CHECK CONSTRAINT [ck_writing_result_json]
GO
-- Khối schema 120: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_evaluation_results]  WITH CHECK ADD  CONSTRAINT [ck_writing_scores] CHECK  (([outcome]='SCORED' AND ([task_score]>=(0) AND [task_score]<=(5)) AND ([organisation_score]>=(0) AND [organisation_score]<=(5)) AND ([vocabulary_score]>=(0) AND [vocabulary_score]<=(5)) AND ([grammar_score]>=(0) AND [grammar_score]<=(5)) AND [practice_score]=(5)*((([task_score]+[organisation_score])+[vocabulary_score])+[grammar_score]) AND [practice_score] IS NOT NULL AND [task_score] IS NOT NULL AND [organisation_score] IS NOT NULL AND [vocabulary_score] IS NOT NULL AND [grammar_score] IS NOT NULL OR [outcome]='NOT_ASSESSABLE' AND [task_score] IS NULL AND [organisation_score] IS NULL AND [vocabulary_score] IS NULL AND [grammar_score] IS NULL AND [practice_score] IS NULL))
GO
-- Khối schema 121: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_evaluation_results] CHECK CONSTRAINT [ck_writing_scores]
GO
-- Khối schema 122: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_evaluations]  WITH CHECK ADD  CONSTRAINT [ck_writing_evaluation] CHECK  ((([state]='FAILED' OR [state]='NOT_ASSESSABLE' OR [state]='SUCCEEDED' OR [state]='RUNNING' OR [state]='QUEUED') AND ([reservation_state]='UNKNOWN' OR [reservation_state]='RELEASED' OR [reservation_state]='CONSUMED' OR [reservation_state]='RESERVED') AND ([usage_state]='UNKNOWN' OR [usage_state]='REPORTED')))
GO
-- Khối schema 123: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_evaluations] CHECK CONSTRAINT [ck_writing_evaluation]
GO
-- Khối schema 124: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_lesson_versions]  WITH CHECK ADD  CONSTRAINT [ck_writing_document] CHECK  ((isjson([document_json])=(1)))
GO
-- Khối schema 125: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_lesson_versions] CHECK CONSTRAINT [ck_writing_document]
GO
-- Khối schema 126: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_lesson_versions]  WITH CHECK ADD  CONSTRAINT [ck_writing_level] CHECK  (([level]='C2' OR [level]='C1' OR [level]='B2' OR [level]='B1' OR [level]='A2' OR [level]='A1'))
GO
-- Khối schema 127: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_lesson_versions] CHECK CONSTRAINT [ck_writing_level]
GO
-- Khối schema 128: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_lesson_versions]  WITH CHECK ADD  CONSTRAINT [ck_writing_version_state] CHECK  (([state]='SUPERSEDED' OR [state]='PUBLISHED' OR [state]='DRAFT'))
GO
-- Khối schema 129: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_lesson_versions] CHECK CONSTRAINT [ck_writing_version_state]
GO
-- Khối schema 130: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_lessons]  WITH CHECK ADD  CONSTRAINT [ck_writing_lifecycle] CHECK  (([lifecycle]='ARCHIVED' OR [lifecycle]='PUBLISHED' OR [lifecycle]='DRAFT'))
GO
-- Khối schema 131: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_lessons] CHECK CONSTRAINT [ck_writing_lifecycle]
GO
-- Khối schema 132: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_operations]  WITH CHECK ADD  CONSTRAINT [ck_writing_receipt] CHECK  ((isjson([receipt_json])=(1)))
GO
-- Khối schema 133: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_operations] CHECK CONSTRAINT [ck_writing_receipt]
GO
-- Khối schema 134: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_submissions]  WITH CHECK ADD  CONSTRAINT [ck_writing_submission] CHECK  (([word_count]>=(5) AND [word_count]<=(1000) AND datalength([submitted_text])<=(20000) AND isjson([segments_json])=(1)))
GO
-- Khối schema 135: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_submissions] CHECK CONSTRAINT [ck_writing_submission]
GO
-- Khối schema 136: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_task_type_audit]  WITH CHECK ADD  CONSTRAINT [ck_writing_type_audit_json] CHECK  ((isjson([document_json])=(1)))
GO
-- Khối schema 137: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_task_type_audit] CHECK CONSTRAINT [ck_writing_type_audit_json]
GO
-- Khối schema 138: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_task_types]  WITH CHECK ADD  CONSTRAINT [ck_writing_task_type_code] CHECK  ((NOT [code] like ('%[^A-Z0-9_]%') collate Latin1_General_100_BIN2 AND [code] like ('[A-Z]%') collate Latin1_General_100_BIN2))
GO
-- Khối schema 139: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_task_types] CHECK CONSTRAINT [ck_writing_task_type_code]
GO
-- Khối schema 140: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_task_types]  WITH CHECK ADD  CONSTRAINT [ck_writing_task_type_fields] CHECK  ((len(ltrim(rtrim([name_vi])))>(0) AND len(ltrim(rtrim([name_en])))>(0) AND ([sort_order]>=(0) AND [sort_order]<=(9999)) AND [row_revision]>=(0)))
GO
-- Khối schema 141: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_task_types] CHECK CONSTRAINT [ck_writing_task_type_fields]
GO
-- Khối schema 142: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_works]  WITH CHECK ADD  CONSTRAINT [ck_writing_draft_length] CHECK  ((datalength([draft_text])<=(20000)))
GO
-- Khối schema 143: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_works] CHECK CONSTRAINT [ck_writing_draft_length]
GO
-- Khối schema 144: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_works]  WITH CHECK ADD  CONSTRAINT [ck_writing_edit_ref] CHECK  (([lifecycle]='OPEN' AND [mode]='EDITING' AND [active_edit_ref] IS NOT NULL OR ([lifecycle]<>'OPEN' OR [mode]='REVIEW') AND [active_edit_ref] IS NULL))
GO
-- Khối schema 145: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_works] CHECK CONSTRAINT [ck_writing_edit_ref]
GO
-- Khối schema 146: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_works]  WITH CHECK ADD  CONSTRAINT [ck_writing_work_state] CHECK  ((([lifecycle]='CANCELLED' OR [lifecycle]='CLOSED' OR [lifecycle]='OPEN') AND ([mode]='REVIEW' OR [mode]='EDITING')))
GO
-- Khối schema 147: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_works] CHECK CONSTRAINT [ck_writing_work_state]
GO
-- Khối schema 148: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 149: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 150: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.

-- Bản đã publish chỉ được đổi trạng thái; nội dung/identity/version không bị viết đè.
CREATE   TRIGGER [writing].[writing_version_immutable] ON [writing].[writing_lesson_versions] AFTER UPDATE AS
BEGIN
 IF EXISTS(SELECT 1 FROM deleted d JOIN inserted i ON i.id=d.id WHERE d.state<>'DRAFT' AND (i.document_json<>d.document_json OR i.lesson_id<>d.lesson_id OR i.version_number<>d.version_number OR i.title<>d.title OR i.level<>d.level OR i.task_type<>d.task_type)) THROW 51002,N'Published Writing content is immutable.',1;
END;

GO
-- Khối schema 151: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_lesson_versions] ENABLE TRIGGER [writing_version_immutable]
GO
-- Khối schema 152: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 153: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 154: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.

-- Chặn sửa/xóa snapshot bằng lệnh thông thường; purge do chủ dự án duyệt cần quy trình riêng có backup.
CREATE   TRIGGER [writing].[writing_submission_immutable] ON [writing].[writing_submissions] INSTEAD OF UPDATE,DELETE AS THROW 51001,N'Writing submissions are immutable; approved privacy purge required.',1;

GO
-- Khối schema 155: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [writing].[writing_submissions] ENABLE TRIGGER [writing_submission_immutable]
GO
