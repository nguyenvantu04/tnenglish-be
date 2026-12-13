/*
088 — ảnh chụp khởi tạo sạch cho tnenglish_shadowing, gói tnenglish-clean-2026-11-28-v1.
Chỉ dành cho MÁY MỚI / DATABASE CHƯA TỒN TẠI, KHÔNG phải nâng cấp database đang chạy.
Được xuất read-only từ SQL Server hiện tại; giữ đủ bảng nghiệp vụ, cột, PK/FK, index,
CHECK/default/collation. Không đưa bảng backup/changelog nội bộ vào máy mới.
Dữ liệu: chỉ catalog/nội dung học đã duyệt; không users/token/payment/lịch sử/khóa API.
Chạy bằng database-bootstrap/install.py; trình cài thay duy nhất placeholder tên DB.
TÊN DB phải khớp tên service hoặc prefix DB tạm đã chọn. Không chạy tuần tự SQL 001–084.
Không BREAKING với dữ liệu hiện hữu: file từ chối mọi DB đích đã tồn tại.
ROLLBACK chi tiết: dừng các service trỏ DB mới; xác nhận marker bootstrap_installation
thuộc gói này. Nếu đã học/đã sửa nội dung, sao lưu DB mới và không xóa dữ liệu đó.
Chỉ người vận hành mới được xóa DB mới tạo bằng SSMS sau khi xác nhận tên đích;
không được xóa/restore đè bất kỳ DB đã có trước lần cài. Media chỉ xóa bản đã chép
khi hash còn trùng manifest và không còn DB tham chiếu. DB nguồn không bị thay đổi.
Lỗi khi tạo schema/seed tự rollback transaction; marker INSTALLING giữ lại để
người vận hành nhận diện DB cài lỗi, không tự drop hoặc ghi đè khi chạy lại.
*/
SET NOCOUNT ON;
SET XACT_ABORT ON;
USE [master];
GO
-- Bảo vệ tên và DB đã có: không DROP, không ghi đè, không dùng đường dẫn vật lý máy nguồn.
IF N'__TNENGLISH_BOOTSTRAP_DATABASE__' NOT LIKE N'tnenglish%' OR N'__TNENGLISH_BOOTSTRAP_DATABASE__' LIKE N'%[^a-zA-Z0-9_]%' COLLATE Latin1_General_100_BIN2
 THROW 51085,N'Tên DB bootstrap không hợp lệ.',1;
IF DB_ID(N'__TNENGLISH_BOOTSTRAP_DATABASE__') IS NOT NULL
 THROW 51085,N'Database đích đã tồn tại; dừng để giữ dữ liệu. Dùng trình cài để nhận diện lần cài hoàn tất.',1;
CREATE DATABASE [__TNENGLISH_BOOTSTRAP_DATABASE__] COLLATE SQL_Latin1_General_CP1_CI_AS;
GO
USE [__TNENGLISH_BOOTSTRAP_DATABASE__];
GO
-- Marker riêng cho bộ khởi tạo, không sao chép control/backup từ máy nguồn.
CREATE TABLE dbo.bootstrap_installation(
 package_id nvarchar(100) NOT NULL PRIMARY KEY,
 source_database nvarchar(128) NOT NULL,
 status nvarchar(20) NOT NULL CHECK(status IN(N'INSTALLING',N'READY')),
 installed_at datetimeoffset NOT NULL DEFAULT SYSDATETIMEOFFSET()
);
INSERT dbo.bootstrap_installation(package_id,source_database,status) VALUES(N'tnenglish-clean-2026-11-28-v1',N'tnenglish_shadowing',N'INSTALLING');
GO
SET XACT_ABORT ON;
SET NOCOUNT ON;
BEGIN TRANSACTION;
GO
-- Khối schema 1: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 2: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 3: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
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
-- Khối schema 4: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 5: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 6: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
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
-- Khối schema 7: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 8: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 9: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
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
-- Khối schema 10: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 11: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 12: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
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
-- Khối schema 13: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 14: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 15: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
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
-- Khối schema 16: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 17: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 18: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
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
-- Khối schema 19: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 20: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 21: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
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
-- Khối schema 22: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 23: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 24: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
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
-- Khối schema 25: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 26: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 27: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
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
-- Khối schema 28: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 29: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 30: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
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
 CONSTRAINT [PK_shadowing_lessons] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)
GO
-- Khối schema 31: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 32: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 33: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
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
-- Khối schema 34: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 35: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 36: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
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
-- Khối schema 37: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 38: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 39: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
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
-- Khối schema 40: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 41: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_shadowing_attempts_status_created] ON [dbo].[shadowing_attempts]
(
	[status] ASC,
	[created_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 42: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 43: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_shadowing_attempts_user_sentence] ON [dbo].[shadowing_attempts]
(
	[user_id] ASC,
	[sentence_id] ASC
)
INCLUDE([created_at],[status],[accuracy_score]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 44: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 45: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_shadowing_lesson_catalog] ON [dbo].[shadowing_lessons]
(
	[status] ASC,
	[topic_id] ASC,
	[updated_at] DESC,
	[id] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 46: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_shadowing_sentence_lesson] ON [dbo].[shadowing_sentences]
(
	[lesson_id] ASC,
	[archived] ASC,
	[order_index] ASC,
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 47: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_shadowing_settings_audit_created_at] ON [dbo].[shadowing_settings_audit]
(
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 48: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[content_classification_audit] ADD  DEFAULT (sysdatetimeoffset()) FOR [created_at]
GO
-- Khối schema 49: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[content_classifications] ADD  DEFAULT ((0)) FOR [classification_version]
GO
-- Khối schema 50: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[module_topics] ADD  CONSTRAINT [DF_module_topics_active]  DEFAULT ((1)) FOR [is_active]
GO
-- Khối schema 51: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[module_topics] ADD  CONSTRAINT [DF_module_topics_version]  DEFAULT ((0)) FOR [topic_version]
GO
-- Khối schema 52: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[module_topics] ADD  CONSTRAINT [DF_module_topics_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 53: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_lessons] ADD  CONSTRAINT [DF_shadowing_lesson_status]  DEFAULT (N'DRAFT') FOR [status]
GO
-- Khối schema 54: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_lessons] ADD  CONSTRAINT [DF_shadowing_lesson_version]  DEFAULT ((0)) FOR [content_version]
GO
-- Khối schema 55: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_runtime_settings] ADD  CONSTRAINT [DF_shadowing_runtime_settings_updated_at]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khối schema 56: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_runtime_settings] ADD  CONSTRAINT [DF_shadowing_runtime_settings_row_version]  DEFAULT ((0)) FOR [row_version]
GO
-- Khối schema 57: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_sentences] ADD  CONSTRAINT [DF_shadowing_sentence_archived]  DEFAULT ((0)) FOR [archived]
GO
-- Khối schema 58: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_settings_audit] ADD  CONSTRAINT [DF_shadowing_settings_audit_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 59: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[content_learning_goals]  WITH CHECK ADD FOREIGN KEY([goal_code])
REFERENCES [dbo].[learning_goals] ([code])
GO
-- Khối schema 60: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_lessons]  WITH CHECK ADD  CONSTRAINT [FK_shadowing_lesson_topic] FOREIGN KEY([topic_id])
REFERENCES [dbo].[module_topics] ([id])
GO
-- Khối schema 61: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_lessons] CHECK CONSTRAINT [FK_shadowing_lesson_topic]
GO
-- Khối schema 62: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_sentences]  WITH CHECK ADD  CONSTRAINT [FK_shadowing_sentence_lesson] FOREIGN KEY([lesson_id])
REFERENCES [dbo].[shadowing_lessons] ([id])
GO
-- Khối schema 63: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_sentences] CHECK CONSTRAINT [FK_shadowing_sentence_lesson]
GO
-- Khối schema 64: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[cefr_levels]  WITH CHECK ADD CHECK  (([code]='C2' OR [code]='C1' OR [code]='B2' OR [code]='B1' OR [code]='A2' OR [code]='A1'))
GO
-- Khối schema 65: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[content_classifications]  WITH CHECK ADD CHECK  (([classification_version]>=(0)))
GO
-- Khối schema 66: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[content_classifications]  WITH CHECK ADD CHECK  (([level_basis]='CONFLICT' OR [level_basis]='NOT_APPLICABLE' OR [level_basis]='UNSPECIFIED' OR [level_basis]='UNREVIEWED' OR [level_basis]='EDITORIAL' OR [level_basis]='SOURCE'))
GO
-- Khối schema 67: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_lessons]  WITH CHECK ADD  CONSTRAINT [CK_shadowing_lesson_status] CHECK  (([status]=N'FAILED' OR [status]=N'PROCESSING' OR [status]=N'ARCHIVED' OR [status]=N'PUBLISHED' OR [status]=N'DRAFT'))
GO
-- Khối schema 68: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_lessons] CHECK CONSTRAINT [CK_shadowing_lesson_status]
GO
-- Khối schema 69: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_runtime_settings]  WITH CHECK ADD  CONSTRAINT [CK_shadowing_runtime_settings_singleton] CHECK  (([id]=(1)))
GO
-- Khối schema 70: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_runtime_settings] CHECK CONSTRAINT [CK_shadowing_runtime_settings_singleton]
GO
-- Khối schema 71: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_sentences]  WITH CHECK ADD  CONSTRAINT [CK_shadowing_sentence_times] CHECK  (([start_time]>=(0) AND [end_time]>[start_time]))
GO
-- Khối schema 72: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[shadowing_sentences] CHECK CONSTRAINT [CK_shadowing_sentence_times]
GO
-- Dữ liệu khởi tạo cefr_levels: 6 dòng; giữ ID nội dung, không mang lịch sử người học.
INSERT dbo.[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) VALUES
(N'A1',1,N'Sơ cấp',N'Beginner',N'Hiểu và dùng các cách diễn đạt rất cơ bản trong tình huống quen thuộc.',N'Understands and uses very basic expressions in familiar situations.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'A2',2,N'Cơ bản',N'Elementary',N'Giao tiếp đơn giản về nhu cầu trực tiếp và các hoạt động thường ngày.',N'Communicates simply about immediate needs and routine activities.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'B1',3,N'Trung cấp',N'Intermediate',N'Hiểu ý chính và xử lý nhiều tình huống quen thuộc trong học tập, công việc và đời sống.',N'Understands main points and handles many familiar study, work and everyday situations.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'B2',4,N'Trung cấp cao',N'Upper-intermediate',N'Hiểu nội dung phức tạp và tương tác tương đối tự nhiên, trình bày quan điểm rõ ràng.',N'Understands complex content, interacts with relative fluency and explains viewpoints clearly.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'C1',5,N'Nâng cao',N'Advanced',N'Sử dụng ngôn ngữ linh hoạt, hiệu quả với nội dung dài, phức tạp và hàm ý.',N'Uses language flexibly and effectively with extended, complex and implicit content.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'C2',6,N'Thành thạo',N'Proficient',N'Hiểu gần như mọi nội dung và diễn đạt chính xác các sắc thái tinh tế.',N'Understands virtually all content and expresses fine shades of meaning precisely.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');
GO
-- Dữ liệu khởi tạo learning_goals: 5 dòng; giữ ID nội dung, không mang lịch sử người học.
INSERT dbo.[learning_goals]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en]) VALUES
(N'COMMUNICATION',2,N'Giao tiếp',N'Communication',N'Luyện giao tiếp trong các tình huống thực tế.',N'Practises communication in real-life situations.'),
(N'GENERAL',1,N'Tiếng Anh tổng quát',N'General English',N'Phát triển tiếng Anh nền tảng theo kỹ năng.',N'Develops general English across language skills.'),
(N'IELTS',5,N'IELTS',N'IELTS',N'Nội dung hướng tới IELTS; không tự gán band điểm hoặc mức CEFR.',N'IELTS-oriented content; no automatic band or CEFR assignment.'),
(N'TOEIC',4,N'TOEIC',N'TOEIC',N'Nội dung hướng tới TOEIC; không tự quy đổi sang CEFR hoặc điểm mục tiêu.',N'TOEIC-oriented content; no automatic CEFR or target-score conversion.'),
(N'WORKPLACE',3,N'Tiếng Anh công việc',N'Workplace English',N'Tiếng Anh phục vụ công việc và môi trường nghề nghiệp.',N'English for work and professional situations.');
GO
-- Dữ liệu khởi tạo module_topics: 2 dòng; giữ ID nội dung, không mang lịch sử người học.
SET IDENTITY_INSERT dbo.[module_topics] ON;
INSERT dbo.[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES
(1,N'Du lịch',N'Travel',N'du-lich-8eae3849c75540bcaa800e1fb5cd44a0',N'Sân bay, khách sạn và những chuyến đi.',1,4,N'2026-11-26T17:39:18.541551Z'),
(3,N'Thiên nhiên và môi trường',N'Nature and environment',N'thien-nhien-moi-truong',N'Thiên nhiên, làm vườn, dã ngoại và bảo vệ môi trường.',1,0,N'2026-11-28T03:35:09.797410+07:00');
SET IDENTITY_INSERT dbo.[module_topics] OFF;
GO
-- Dữ liệu khởi tạo content_classifications: 3 dòng; giữ ID nội dung, không mang lịch sử người học.
INSERT dbo.[content_classifications]([content_kind],[content_id],[level_basis],[evidence],[reviewed_level],[classification_version]) VALUES
(N'SHADOWING',N'41',N'SOURCE',N'Giữ nhãn A1 hiện có; tiêu đề nguồn ghi LEVEL A1. Chưa đánh giá độc lập.',N'A1',0),
(N'SHADOWING',N'43',N'SOURCE',N'Cùng URL nguồn và cùng transcript với bài 41 đã có A1; nguồn ghi LEVEL A1. Đây là nhãn nguồn, chưa phải đánh giá độc lập.',N'A1',0),
(N'SHADOWING',N'44',N'CONFLICT',N'Giữ B1 hiện có. Tiêu đề video ghi A1 nhưng transcript có used to, rose bush, fertilizer; chưa đủ căn cứ để tự thay mức. Cần biên tập viên thẩm định nội dung và âm thanh.',N'B1',0);
GO
-- Dữ liệu khởi tạo shadowing_runtime_settings: 1 dòng; giữ ID nội dung, không mang lịch sử người học.
INSERT dbo.[shadowing_runtime_settings]([id],[azure_region],[azure_speech_key],[stt_base_url],[stt_model],[stt_api_key],[forced_alignment_enabled],[ytdlp_cookies_file],[ytdlp_cookies_from_browser],[ytdlp_proxy],[ytdlp_pot_provider_url],[ytdlp_force_ipv4],[updated_by],[updated_at],[row_version]) VALUES
(1,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,N'2026-11-28T00:00:00+00:00',0);
GO
-- Dữ liệu khởi tạo shadowing_lessons: 3 dòng; giữ ID nội dung, không mang lịch sử người học.
SET IDENTITY_INSERT dbo.[shadowing_lessons] ON;
INSERT dbo.[shadowing_lessons]([id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[topic_id],[content_version],[source_dictation_id],[created_at],[updated_at],[error_message]) VALUES
(41,N'Daily Dictation 1 - Nghe Chép Chính Tả - LEVEL A1 - Easy Learning English',N'Hội thoại về buổi dã ngoại bên sông và thu gom rác để bảo vệ môi trường.',N'https://www.youtube.com/watch?v=1SEp8N_5i3A&list=PLptMitTY6w6HQjsjNnG0RhVvEq_cEPxM_',N'/shadowing/catalog-media/41/full.mp3',N'/shadowing/catalog-media/41/thumbnail.jpg',N'A1',N'PUBLISHED',3,1,41,N'2026-10-24T15:06:23.250679Z',N'2026-11-28T03:35:09.799969+07:00',NULL),
(43,N'Daily Dictation 1 - Nghe Chép Chính Tả - LEVEL A1 - Easy Learning English',N'Hội thoại về buổi dã ngoại bên sông và thu gom rác để bảo vệ môi trường.',N'https://www.youtube.com/watch?v=1SEp8N_5i3A&list=PLptMitTY6w6HQjsjNnG0RhVvEq_cEPxM_',N'/shadowing/catalog-media/43/full.mp3',N'/shadowing/catalog-media/43/thumbnail.jpg',N'A1',N'PUBLISHED',3,1,43,N'2026-10-24T20:37:08.142760Z',N'2026-11-28T03:35:09.802011+07:00',NULL),
(44,N'Daily Dictation 3 - Nghe Chép Chính Tả - LEVEL A1 - Easy Learning English',N'Hội thoại về chăm sóc cây hoa hồng và sử dụng phân bón.',N'https://www.youtube.com/watch?v=pae_jccWYnA&list=PLptMitTY6w6HQjsjNnG0RhVvEq_cEPxM_&index=3',N'/shadowing/catalog-media/44/full.mp3',N'/shadowing/catalog-media/44/thumbnail.jpg',N'B1',N'PUBLISHED',3,1,44,N'2026-11-03T15:21:10.711920Z',N'2026-11-28T03:35:09.802011+07:00',NULL);
SET IDENTITY_INSERT dbo.[shadowing_lessons] OFF;
GO
-- Dữ liệu khởi tạo content_learning_goals: 3 dòng; giữ ID nội dung, không mang lịch sử người học.
INSERT dbo.[content_learning_goals]([content_kind],[content_id],[goal_code]) VALUES
(N'SHADOWING',N'41',N'COMMUNICATION'),
(N'SHADOWING',N'43',N'COMMUNICATION'),
(N'SHADOWING',N'44',N'COMMUNICATION');
GO
-- Dữ liệu khởi tạo shadowing_sentences: 45 dòng; giữ ID nội dung, không mang lịch sử người học.
SET IDENTITY_INSERT dbo.[shadowing_sentences] ON;
INSERT dbo.[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) VALUES
(337,41,1,0.0,9.97,NULL,N'Unit 1. A picnic by the river.',N'[{"text":"Unit","start":7.5,"end":7.56},{"text":"1.","start":7.56,"end":8.12},{"text":"A","start":8.12,"end":8.7},{"text":"picnic","start":8.7,"end":8.96},{"text":"by","start":8.96,"end":9.34},{"text":"the","start":9.34,"end":9.52},{"text":"river.","start":9.52,"end":10.02}]',0,N'2026-10-24T15:07:59.591950Z'),
(338,41,2,11.278,16.434,NULL,N'This is a good spot. Let''s stop and have our picnic next to the river.',N'[{"text":"This","start":11.42,"end":11.62},{"text":"is","start":11.62,"end":11.9},{"text":"a","start":11.9,"end":12.06},{"text":"good","start":12.06,"end":12.26},{"text":"spot.","start":12.26,"end":12.62},{"text":"Let''s","start":12.62,"end":13.52},{"text":"stop","start":13.52,"end":13.88},{"text":"and","start":13.88,"end":14.12},{"text":"have","start":14.12,"end":14.36},{"text":"our","start":14.36,"end":14.56},{"text":"picnic","start":14.56,"end":14.9},{"text":"next","start":14.9,"end":15.42},{"text":"to","start":15.42,"end":15.66},{"text":"the","start":15.66,"end":15.8},{"text":"river.","start":15.8,"end":16.14}]',0,N'2026-10-24T15:07:59.594949Z'),
(339,41,3,16.654,21.02,NULL,N'Good idea. Walking always makes me hungry. I''m ready for lunch.',N'[{"text":"Good","start":16.66,"end":16.84},{"text":"idea.","start":16.84,"end":17.46},{"text":"Walking","start":17.46,"end":18.08},{"text":"always","start":18.08,"end":18.64},{"text":"makes","start":18.64,"end":19.0},{"text":"me","start":19.0,"end":19.22},{"text":"hungry.","start":19.22,"end":19.78},{"text":"I''m","start":19.78,"end":20.08},{"text":"ready","start":20.08,"end":20.36},{"text":"for","start":20.36,"end":20.6},{"text":"lunch.","start":20.6,"end":21.02}]',0,N'2026-10-24T15:07:59.596950Z'),
(340,41,4,21.3,23.06,NULL,N'We can sit here on the grass.',N'[{"text":"We","start":21.3,"end":21.54},{"text":"can","start":21.54,"end":21.78},{"text":"sit","start":21.78,"end":22.04},{"text":"here","start":22.04,"end":22.36},{"text":"on","start":22.36,"end":22.6},{"text":"the","start":22.6,"end":22.7},{"text":"grass.","start":22.7,"end":23.38}]',0,N'2026-10-24T15:07:59.597951Z'),
(341,41,5,23.06,28.562,NULL,N'Oh, no! Someone forgot to throw these empty paper bags away.',N'[{"text":"Oh,","start":22.74,"end":24.14},{"text":"no!","start":24.14,"end":24.24},{"text":"Someone","start":24.24,"end":25.32},{"text":"forgot","start":25.32,"end":25.76},{"text":"to","start":25.76,"end":26.1},{"text":"throw","start":26.1,"end":26.32},{"text":"these","start":26.32,"end":26.6},{"text":"empty","start":26.6,"end":27.06},{"text":"paper","start":27.06,"end":27.48},{"text":"bags","start":27.48,"end":27.92},{"text":"away.","start":27.92,"end":28.24}]',0,N'2026-10-24T15:07:59.597951Z'),
(342,41,6,28.846,30.802,NULL,N'There is litter everywhere.',N'[{"text":"There","start":28.88,"end":29.02},{"text":"is","start":29.02,"end":29.22},{"text":"litter","start":29.22,"end":29.52},{"text":"everywhere.","start":29.52,"end":30.76}]',0,N'2026-10-24T15:07:59.598951Z'),
(343,41,7,30.958,33.97,NULL,N'Why do people always leave litter around?',N'[{"text":"Why","start":31.02,"end":31.26},{"text":"do","start":31.26,"end":31.48},{"text":"people","start":31.48,"end":31.84},{"text":"always","start":31.84,"end":32.36},{"text":"leave","start":32.36,"end":32.84},{"text":"litter","start":32.84,"end":33.14},{"text":"around?","start":33.14,"end":33.6}]',0,N'2026-10-24T15:07:59.599950Z'),
(344,41,8,34.158,35.84,NULL,N'It''s not a nice thing to do.',N'[{"text":"It''s","start":34.18,"end":34.4},{"text":"not","start":34.4,"end":34.7},{"text":"a","start":34.7,"end":34.9},{"text":"nice","start":34.9,"end":35.12},{"text":"thing","start":35.12,"end":35.38},{"text":"to","start":35.38,"end":35.56},{"text":"do.","start":35.56,"end":35.84}]',0,N'2026-10-24T15:07:59.599950Z'),
(345,41,9,36.14,38.14,NULL,N'It spoils other people''s picnics.',N'[{"text":"It","start":36.14,"end":36.28},{"text":"spoils","start":36.28,"end":36.78},{"text":"other","start":36.78,"end":37.12},{"text":"people''s","start":37.12,"end":37.62},{"text":"picnics.","start":37.62,"end":38.14}]',0,N'2026-10-24T15:07:59.601032Z'),
(346,41,10,38.46,42.45,NULL,N'I think they are lazy, or maybe they just don''t care.',N'[{"text":"I","start":38.46,"end":38.72},{"text":"think","start":38.72,"end":39.0},{"text":"they","start":39.0,"end":39.26},{"text":"are","start":39.26,"end":39.42},{"text":"lazy,","start":39.42,"end":39.88},{"text":"or","start":39.88,"end":40.4},{"text":"maybe","start":40.4,"end":40.78},{"text":"they","start":40.78,"end":41.08},{"text":"just","start":41.08,"end":41.44},{"text":"don''t","start":41.44,"end":41.8},{"text":"care.","start":41.8,"end":42.14}]',0,N'2026-10-24T15:07:59.601032Z'),
(347,41,11,42.766,48.05,NULL,N'Look, there are some empty cans and glass bottles under that tree, too.',N'[{"text":"Look,","start":42.86,"end":43.28},{"text":"there","start":43.28,"end":43.68},{"text":"are","start":43.68,"end":43.84},{"text":"some","start":43.84,"end":44.08},{"text":"empty","start":44.08,"end":44.52},{"text":"cans","start":44.52,"end":45.02},{"text":"and","start":45.02,"end":45.24},{"text":"glass","start":45.24,"end":45.62},{"text":"bottles","start":45.62,"end":46.12},{"text":"under","start":46.12,"end":46.62},{"text":"that","start":46.62,"end":46.94},{"text":"tree,","start":46.94,"end":47.32},{"text":"too.","start":47.32,"end":47.68}]',0,N'2026-10-24T15:07:59.603032Z'),
(348,41,12,48.206,52.68,NULL,N'People should clean up before they leave and not leave litter lying around.',N'[{"text":"People","start":48.22,"end":48.5},{"text":"should","start":48.5,"end":48.76},{"text":"clean","start":48.76,"end":49.08},{"text":"up","start":49.08,"end":49.34},{"text":"before","start":49.34,"end":49.74},{"text":"they","start":49.74,"end":50.0},{"text":"leave","start":50.0,"end":50.34},{"text":"and","start":50.34,"end":50.84},{"text":"not","start":50.84,"end":51.22},{"text":"leave","start":51.22,"end":51.52},{"text":"litter","start":51.52,"end":51.78},{"text":"lying","start":51.78,"end":52.18},{"text":"around.","start":52.18,"end":52.68}]',0,N'2026-10-24T15:07:59.603032Z'),
(349,41,13,53.02,54.034,NULL,N'That''s right.',N'[{"text":"That''s","start":53.02,"end":53.38},{"text":"right.","start":53.38,"end":53.7}]',0,N'2026-10-24T15:07:59.604033Z'),
(350,41,14,54.222,60.306,NULL,N'Well, after our picnic, let''s pick up all the litter we can and take it out of here.',N'[{"text":"Well,","start":54.3,"end":54.74},{"text":"after","start":54.74,"end":55.04},{"text":"our","start":55.04,"end":55.28},{"text":"picnic,","start":55.28,"end":56.24},{"text":"let''s","start":56.24,"end":56.52},{"text":"pick","start":56.52,"end":56.78},{"text":"up","start":56.78,"end":57.02},{"text":"all","start":57.02,"end":57.3},{"text":"the","start":57.3,"end":57.5},{"text":"litter","start":57.5,"end":57.74},{"text":"we","start":57.74,"end":58.02},{"text":"can","start":58.02,"end":58.4},{"text":"and","start":58.4,"end":58.9},{"text":"take","start":58.9,"end":59.2},{"text":"it","start":59.2,"end":59.4},{"text":"out","start":59.4,"end":59.64},{"text":"of","start":59.64,"end":59.84},{"text":"here.","start":59.84,"end":60.12}]',0,N'2026-10-24T15:07:59.604033Z'),
(351,41,15,60.558,65.202,NULL,N'OK. And next week, let''s come back with friends and pick up some more.',N'[{"text":"OK.","start":60.58,"end":60.82},{"text":"And","start":60.82,"end":61.56},{"text":"next","start":61.56,"end":61.88},{"text":"week,","start":61.88,"end":62.16},{"text":"let''s","start":62.16,"end":62.6},{"text":"come","start":62.6,"end":62.78},{"text":"back","start":62.78,"end":63.06},{"text":"with","start":63.06,"end":63.3},{"text":"friends","start":63.3,"end":63.66},{"text":"and","start":63.66,"end":64.04},{"text":"pick","start":64.04,"end":64.34},{"text":"up","start":64.34,"end":64.5},{"text":"some","start":64.5,"end":64.66},{"text":"more.","start":64.66,"end":65.0}]',0,N'2026-10-24T15:07:59.605033Z'),
(352,41,16,65.326,66.06,NULL,N'Good idea!',N'[{"text":"Good","start":65.4,"end":65.68},{"text":"idea!","start":65.68,"end":66.06}]',0,N'2026-10-24T15:07:59.606033Z'),
(353,43,1,0.0,9.97,NULL,N'Unit 1. A picnic by the river.',N'[{"text":"Unit","start":7.5,"end":7.56},{"text":"1.","start":7.56,"end":8.12},{"text":"A","start":8.12,"end":8.7},{"text":"picnic","start":8.7,"end":8.96},{"text":"by","start":8.96,"end":9.34},{"text":"the","start":9.34,"end":9.52},{"text":"river.","start":9.52,"end":10.02}]',0,N'2026-10-24T20:37:16.982922Z'),
(354,43,2,11.278,16.434,NULL,N'This is a good spot. Let''s stop and have our picnic next to the river.',N'[{"text":"This","start":11.42,"end":11.62},{"text":"is","start":11.62,"end":11.9},{"text":"a","start":11.9,"end":12.06},{"text":"good","start":12.06,"end":12.26},{"text":"spot.","start":12.26,"end":12.62},{"text":"Let''s","start":12.62,"end":13.52},{"text":"stop","start":13.52,"end":13.88},{"text":"and","start":13.88,"end":14.12},{"text":"have","start":14.12,"end":14.36},{"text":"our","start":14.36,"end":14.56},{"text":"picnic","start":14.56,"end":14.9},{"text":"next","start":14.9,"end":15.42},{"text":"to","start":15.42,"end":15.66},{"text":"the","start":15.66,"end":15.8},{"text":"river.","start":15.8,"end":16.14}]',0,N'2026-10-24T20:37:16.988171Z'),
(355,43,3,16.654,21.02,NULL,N'Good idea. Walking always makes me hungry. I''m ready for lunch.',N'[{"text":"Good","start":16.66,"end":16.84},{"text":"idea.","start":16.84,"end":17.46},{"text":"Walking","start":17.46,"end":18.08},{"text":"always","start":18.08,"end":18.64},{"text":"makes","start":18.64,"end":19.0},{"text":"me","start":19.0,"end":19.22},{"text":"hungry.","start":19.22,"end":19.78},{"text":"I''m","start":19.78,"end":20.08},{"text":"ready","start":20.08,"end":20.36},{"text":"for","start":20.36,"end":20.6},{"text":"lunch.","start":20.6,"end":21.02}]',0,N'2026-10-24T20:37:16.988171Z'),
(356,43,4,21.3,23.06,NULL,N'We can sit here on the grass.',N'[{"text":"We","start":21.3,"end":21.54},{"text":"can","start":21.54,"end":21.78},{"text":"sit","start":21.78,"end":22.04},{"text":"here","start":22.04,"end":22.36},{"text":"on","start":22.36,"end":22.6},{"text":"the","start":22.6,"end":22.7},{"text":"grass.","start":22.7,"end":23.38}]',0,N'2026-10-24T20:37:16.988171Z'),
(357,43,5,23.06,28.562,NULL,N'Oh, no! Someone forgot to throw these empty paper bags away.',N'[{"text":"Oh,","start":22.74,"end":24.14},{"text":"no!","start":24.14,"end":24.24},{"text":"Someone","start":24.24,"end":25.32},{"text":"forgot","start":25.32,"end":25.76},{"text":"to","start":25.76,"end":26.1},{"text":"throw","start":26.1,"end":26.32},{"text":"these","start":26.32,"end":26.6},{"text":"empty","start":26.6,"end":27.06},{"text":"paper","start":27.06,"end":27.48},{"text":"bags","start":27.48,"end":27.92},{"text":"away.","start":27.92,"end":28.24}]',0,N'2026-10-24T20:37:16.988171Z'),
(358,43,6,28.846,30.802,NULL,N'There is litter everywhere.',N'[{"text":"There","start":28.88,"end":29.02},{"text":"is","start":29.02,"end":29.22},{"text":"litter","start":29.22,"end":29.52},{"text":"everywhere.","start":29.52,"end":30.76}]',0,N'2026-10-24T20:37:16.988171Z'),
(359,43,7,30.958,33.97,NULL,N'Why do people always leave litter around?',N'[{"text":"Why","start":31.02,"end":31.26},{"text":"do","start":31.26,"end":31.48},{"text":"people","start":31.48,"end":31.84},{"text":"always","start":31.84,"end":32.36},{"text":"leave","start":32.36,"end":32.84},{"text":"litter","start":32.84,"end":33.14},{"text":"around?","start":33.14,"end":33.6}]',0,N'2026-10-24T20:37:16.988171Z'),
(360,43,8,34.158,35.84,NULL,N'It''s not a nice thing to do.',N'[{"text":"It''s","start":34.18,"end":34.4},{"text":"not","start":34.4,"end":34.7},{"text":"a","start":34.7,"end":34.9},{"text":"nice","start":34.9,"end":35.12},{"text":"thing","start":35.12,"end":35.38},{"text":"to","start":35.38,"end":35.56},{"text":"do.","start":35.56,"end":35.84}]',0,N'2026-10-24T20:37:16.988171Z'),
(361,43,9,36.14,38.14,NULL,N'It spoils other people''s picnics.',N'[{"text":"It","start":36.14,"end":36.28},{"text":"spoils","start":36.28,"end":36.78},{"text":"other","start":36.78,"end":37.12},{"text":"people''s","start":37.12,"end":37.62},{"text":"picnics.","start":37.62,"end":38.14}]',0,N'2026-10-24T20:37:16.988171Z'),
(362,43,10,38.46,42.45,NULL,N'I think they are lazy, or maybe they just don''t care.',N'[{"text":"I","start":38.46,"end":38.72},{"text":"think","start":38.72,"end":39.0},{"text":"they","start":39.0,"end":39.26},{"text":"are","start":39.26,"end":39.42},{"text":"lazy,","start":39.42,"end":39.88},{"text":"or","start":39.88,"end":40.4},{"text":"maybe","start":40.4,"end":40.78},{"text":"they","start":40.78,"end":41.08},{"text":"just","start":41.08,"end":41.44},{"text":"don''t","start":41.44,"end":41.8},{"text":"care.","start":41.8,"end":42.14}]',0,N'2026-10-24T20:37:16.988171Z'),
(363,43,11,42.766,48.05,NULL,N'Look, there are some empty cans and glass bottles under that tree, too.',N'[{"text":"Look,","start":42.86,"end":43.28},{"text":"there","start":43.28,"end":43.68},{"text":"are","start":43.68,"end":43.84},{"text":"some","start":43.84,"end":44.08},{"text":"empty","start":44.08,"end":44.52},{"text":"cans","start":44.52,"end":45.02},{"text":"and","start":45.02,"end":45.24},{"text":"glass","start":45.24,"end":45.62},{"text":"bottles","start":45.62,"end":46.12},{"text":"under","start":46.12,"end":46.62},{"text":"that","start":46.62,"end":46.94},{"text":"tree,","start":46.94,"end":47.32},{"text":"too.","start":47.32,"end":47.68}]',0,N'2026-10-24T20:37:16.988171Z'),
(364,43,12,48.206,52.68,NULL,N'People should clean up before they leave and not leave litter lying around.',N'[{"text":"People","start":48.22,"end":48.5},{"text":"should","start":48.5,"end":48.76},{"text":"clean","start":48.76,"end":49.08},{"text":"up","start":49.08,"end":49.34},{"text":"before","start":49.34,"end":49.74},{"text":"they","start":49.74,"end":50.0},{"text":"leave","start":50.0,"end":50.34},{"text":"and","start":50.34,"end":50.84},{"text":"not","start":50.84,"end":51.22},{"text":"leave","start":51.22,"end":51.52},{"text":"litter","start":51.52,"end":51.78},{"text":"lying","start":51.78,"end":52.18},{"text":"around.","start":52.18,"end":52.68}]',0,N'2026-10-24T20:37:17.004813Z'),
(365,43,13,53.02,54.034,NULL,N'That''s right.',N'[{"text":"That''s","start":53.02,"end":53.38},{"text":"right.","start":53.38,"end":53.7}]',0,N'2026-10-24T20:37:17.004813Z'),
(366,43,14,54.222,60.306,NULL,N'Well, after our picnic, let''s pick up all the litter we can and take it out of here.',N'[{"text":"Well,","start":54.3,"end":54.74},{"text":"after","start":54.74,"end":55.04},{"text":"our","start":55.04,"end":55.28},{"text":"picnic,","start":55.28,"end":56.24},{"text":"let''s","start":56.24,"end":56.52},{"text":"pick","start":56.52,"end":56.78},{"text":"up","start":56.78,"end":57.02},{"text":"all","start":57.02,"end":57.3},{"text":"the","start":57.3,"end":57.5},{"text":"litter","start":57.5,"end":57.74},{"text":"we","start":57.74,"end":58.02},{"text":"can","start":58.02,"end":58.4},{"text":"and","start":58.4,"end":58.9},{"text":"take","start":58.9,"end":59.2},{"text":"it","start":59.2,"end":59.4},{"text":"out","start":59.4,"end":59.64},{"text":"of","start":59.64,"end":59.84},{"text":"here.","start":59.84,"end":60.12}]',0,N'2026-10-24T20:37:17.004813Z'),
(367,43,15,60.558,65.202,NULL,N'OK. And next week, let''s come back with friends and pick up some more.',N'[{"text":"OK.","start":60.58,"end":60.82},{"text":"And","start":60.82,"end":61.56},{"text":"next","start":61.56,"end":61.88},{"text":"week,","start":61.88,"end":62.16},{"text":"let''s","start":62.16,"end":62.6},{"text":"come","start":62.6,"end":62.78},{"text":"back","start":62.78,"end":63.06},{"text":"with","start":63.06,"end":63.3},{"text":"friends","start":63.3,"end":63.66},{"text":"and","start":63.66,"end":64.04},{"text":"pick","start":64.04,"end":64.34},{"text":"up","start":64.34,"end":64.5},{"text":"some","start":64.5,"end":64.66},{"text":"more.","start":64.66,"end":65.0}]',0,N'2026-10-24T20:37:17.004813Z'),
(368,43,16,65.326,66.06,NULL,N'Good idea!',N'[{"text":"Good","start":65.4,"end":65.68},{"text":"idea!","start":65.68,"end":66.06}]',0,N'2026-10-24T20:37:17.004813Z'),
(369,44,1,0.0,14.002,NULL,N'Unit 3. Growing Roses Excuse me, ma''am.',N'[{"text":"Unit","start":8.84,"end":8.96},{"text":"3.","start":8.96,"end":9.62},{"text":"Growing","start":9.62,"end":10.2},{"text":"Roses","start":10.2,"end":10.72},{"text":"Excuse","start":12.64,"end":13.02},{"text":"me,","start":13.02,"end":13.64},{"text":"ma''am.","start":13.64,"end":13.92}]',0,N'2026-11-03T15:21:30.493227Z'),
(370,44,2,14.222,16.914,NULL,N'I have a problem with my rose bush.',N'[{"text":"I","start":13.92,"end":14.36},{"text":"have","start":14.36,"end":14.66},{"text":"a","start":14.66,"end":14.88},{"text":"problem","start":14.88,"end":15.34},{"text":"with","start":15.34,"end":15.78},{"text":"my","start":15.78,"end":16.0},{"text":"rose","start":16.0,"end":16.42},{"text":"bush.","start":16.42,"end":16.86}]',0,N'2026-11-03T15:21:30.498241Z'),
(371,44,3,17.166,23.48,NULL,N'It used to produce a lot of pink roses, but now it doesn''t produce any flowers at all.',N'[{"text":"It","start":17.14,"end":17.34},{"text":"used","start":17.34,"end":17.68},{"text":"to","start":17.68,"end":17.88},{"text":"produce","start":17.88,"end":18.3},{"text":"a","start":18.3,"end":18.66},{"text":"lot","start":18.66,"end":18.86},{"text":"of","start":18.86,"end":19.08},{"text":"pink","start":19.08,"end":19.38},{"text":"roses,","start":19.38,"end":20.02},{"text":"but","start":20.02,"end":20.52},{"text":"now","start":20.52,"end":20.86},{"text":"it","start":20.86,"end":21.1},{"text":"doesn''t","start":21.1,"end":21.48},{"text":"produce","start":21.48,"end":21.92},{"text":"any","start":21.92,"end":22.26},{"text":"flowers","start":22.26,"end":22.72},{"text":"at","start":22.72,"end":23.08},{"text":"all.","start":23.08,"end":23.48}]',0,N'2026-11-03T15:21:30.500239Z'),
(372,44,4,23.68,29.714,NULL,N'I see. That does seem like a problem. Do the leaves on the plant look healthy?',N'[{"text":"I","start":23.68,"end":23.86},{"text":"see.","start":23.86,"end":24.5},{"text":"That","start":24.5,"end":24.98},{"text":"does","start":24.98,"end":25.34},{"text":"seem","start":25.34,"end":25.68},{"text":"like","start":25.68,"end":26.02},{"text":"a","start":26.02,"end":26.14},{"text":"problem.","start":26.14,"end":26.54},{"text":"Do","start":26.54,"end":27.3},{"text":"the","start":27.3,"end":27.54},{"text":"leaves","start":27.54,"end":27.92},{"text":"on","start":27.92,"end":28.22},{"text":"the","start":28.22,"end":28.36},{"text":"plant","start":28.36,"end":28.68},{"text":"look","start":28.68,"end":28.98},{"text":"healthy?","start":28.98,"end":29.66}]',0,N'2026-11-03T15:21:30.502238Z'),
(373,44,5,29.87,37.01,NULL,N'Not really. The leaves used to be very green. Now most of them have turned brown.',N'[{"text":"Not","start":30.0,"end":30.28},{"text":"really.","start":30.28,"end":30.98},{"text":"The","start":30.98,"end":31.62},{"text":"leaves","start":31.62,"end":31.94},{"text":"used","start":31.94,"end":32.4},{"text":"to","start":32.4,"end":32.66},{"text":"be","start":32.66,"end":32.94},{"text":"very","start":32.94,"end":33.36},{"text":"green.","start":33.36,"end":34.08},{"text":"Now","start":34.08,"end":34.58},{"text":"most","start":34.58,"end":35.06},{"text":"of","start":35.06,"end":35.36},{"text":"them","start":35.36,"end":35.54},{"text":"have","start":35.54,"end":35.86},{"text":"turned","start":35.86,"end":36.26},{"text":"brown.","start":36.26,"end":36.98}]',0,N'2026-11-03T15:21:30.503238Z'),
(374,44,6,37.134,40.978,NULL,N'Well, I think your rose bush needs some fertilizer.',N'[{"text":"Well,","start":37.18,"end":37.7},{"text":"I","start":37.7,"end":37.9},{"text":"think","start":37.9,"end":38.2},{"text":"your","start":38.2,"end":38.48},{"text":"rose","start":38.48,"end":38.88},{"text":"bush","start":38.88,"end":39.14},{"text":"needs","start":39.14,"end":39.64},{"text":"some","start":39.64,"end":39.88},{"text":"fertilizer.","start":39.88,"end":40.36}]',0,N'2026-11-03T15:21:30.505241Z'),
(375,44,7,41.198,45.298,NULL,N'OK. What sort of fertilizer do you think I should use?',N'[{"text":"OK.","start":41.2,"end":41.5},{"text":"What","start":41.5,"end":42.4},{"text":"sort","start":42.4,"end":42.72},{"text":"of","start":42.72,"end":42.94},{"text":"fertilizer","start":42.94,"end":43.44},{"text":"do","start":43.44,"end":43.9},{"text":"you","start":43.9,"end":44.08},{"text":"think","start":44.08,"end":44.32},{"text":"I","start":44.32,"end":44.52},{"text":"should","start":44.52,"end":44.72},{"text":"use?","start":44.72,"end":45.14}]',0,N'2026-11-03T15:21:30.507252Z'),
(376,44,8,45.518,51.89,NULL,N'This liquid fertilizer is very good. It will help make your rose leaves green again.',N'[{"text":"This","start":45.58,"end":45.84},{"text":"liquid","start":45.84,"end":46.32},{"text":"fertilizer","start":46.32,"end":46.82},{"text":"is","start":46.82,"end":47.42},{"text":"very","start":47.42,"end":47.78},{"text":"good.","start":47.78,"end":48.2},{"text":"It","start":48.2,"end":48.96},{"text":"will","start":48.96,"end":49.2},{"text":"help","start":49.2,"end":49.52},{"text":"make","start":49.52,"end":49.86},{"text":"your","start":49.86,"end":50.06},{"text":"rose","start":50.06,"end":50.42},{"text":"leaves","start":50.42,"end":50.84},{"text":"green","start":50.84,"end":51.18},{"text":"again.","start":51.18,"end":51.52}]',0,N'2026-11-03T15:21:30.509253Z'),
(377,44,9,52.302,59.122,NULL,N'Then the plant should produce roses quite soon. The fertilizer costs about $10.',N'[{"text":"Then","start":52.38,"end":52.6},{"text":"the","start":52.6,"end":52.78},{"text":"plant","start":52.78,"end":53.12},{"text":"should","start":53.12,"end":53.44},{"text":"produce","start":53.44,"end":53.94},{"text":"roses","start":53.94,"end":54.36},{"text":"quite","start":54.36,"end":54.84},{"text":"soon.","start":54.84,"end":55.3},{"text":"The","start":55.3,"end":56.04},{"text":"fertilizer","start":56.04,"end":56.76},{"text":"costs","start":56.76,"end":57.46},{"text":"about $10.","start":57.46,"end":58.2}]',0,N'2026-11-03T15:21:30.511252Z'),
(378,44,10,59.342,62.706,NULL,N'How long will it take for my rosebush to recover?',N'[{"text":"How","start":59.42,"end":59.54},{"text":"long","start":59.54,"end":59.88},{"text":"will","start":59.88,"end":60.18},{"text":"it","start":60.18,"end":60.36},{"text":"take","start":60.36,"end":60.66},{"text":"for","start":60.66,"end":60.98},{"text":"my","start":60.98,"end":61.3},{"text":"rosebush","start":61.3,"end":61.8},{"text":"to","start":61.8,"end":62.02},{"text":"recover?","start":62.02,"end":62.66}]',0,N'2026-11-03T15:21:30.512251Z'),
(379,44,11,62.83,64.818,NULL,N'About two weeks, I think.',N'[{"text":"About","start":62.84,"end":63.18},{"text":"two","start":63.18,"end":63.56},{"text":"weeks,","start":63.56,"end":64.18},{"text":"I","start":64.18,"end":64.26},{"text":"think.","start":64.26,"end":64.82}]',0,N'2026-11-03T15:21:30.514255Z'),
(380,44,12,64.942,68.96,NULL,N'Great! I''ll take it. Thank you so much for your help.',N'[{"text":"Great!","start":64.98,"end":65.58},{"text":"I''ll","start":65.58,"end":66.08},{"text":"take","start":66.08,"end":66.38},{"text":"it.","start":66.38,"end":66.76},{"text":"Thank","start":66.76,"end":67.24},{"text":"you","start":67.24,"end":67.42},{"text":"so","start":67.42,"end":67.7},{"text":"much","start":67.7,"end":68.06},{"text":"for","start":68.06,"end":68.34},{"text":"your","start":68.34,"end":68.5},{"text":"help.","start":68.5,"end":68.96}]',0,N'2026-11-03T15:21:30.516252Z'),
(381,44,13,69.08,69.76,NULL,N'You''re welcome.',N'[{"text":"You''re","start":69.08,"end":69.34},{"text":"welcome.","start":69.34,"end":69.76}]',0,N'2026-11-03T15:21:30.517764Z');
SET IDENTITY_INSERT dbo.[shadowing_sentences] OFF;
GO
-- Xác minh số bảng, cột và mọi số dòng ngay trong transaction; sai thì không COMMIT.
IF (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0)<>14 THROW 51085,N'Số bảng khởi tạo không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[cefr_levels])<>6 THROW 51085,N'Số dòng cefr_levels không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[content_classification_audit])<>0 THROW 51085,N'Số dòng content_classification_audit không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[content_classifications])<>3 THROW 51085,N'Số dòng content_classifications không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[content_learning_goals])<>3 THROW 51085,N'Số dòng content_learning_goals không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[learning_goals])<>5 THROW 51085,N'Số dòng learning_goals không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[module_topic_audit])<>0 THROW 51085,N'Số dòng module_topic_audit không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[module_topics])<>2 THROW 51085,N'Số dòng module_topics không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[shadowing_attempts])<>0 THROW 51085,N'Số dòng shadowing_attempts không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[shadowing_catalog_audit])<>0 THROW 51085,N'Số dòng shadowing_catalog_audit không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[shadowing_lessons])<>3 THROW 51085,N'Số dòng shadowing_lessons không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[shadowing_runtime_settings])<>1 THROW 51085,N'Số dòng shadowing_runtime_settings không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[shadowing_sentences])<>45 THROW 51085,N'Số dòng shadowing_sentences không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[shadowing_settings_audit])<>0 THROW 51085,N'Số dòng shadowing_settings_audit không khớp.',1;
UPDATE dbo.bootstrap_installation SET status=N'READY' WHERE package_id=N'tnenglish-clean-2026-11-28-v1';
COMMIT TRANSACTION;
-- Trả biên nhận để người cài biết chính xác DB đã hoàn tất.
SELECT DB_NAME() AS database_name,package_id,source_database,status,installed_at FROM dbo.bootstrap_installation;
