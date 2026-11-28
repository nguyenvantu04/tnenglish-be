/*
087 — ảnh chụp khởi tạo sạch cho tnenglish_dictation, gói tnenglish-clean-2026-11-28-v1.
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
INSERT dbo.bootstrap_installation(package_id,source_database,status) VALUES(N'tnenglish-clean-2026-11-28-v1',N'tnenglish_dictation',N'INSTALLING');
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
CREATE TABLE [dbo].[dictation_lesson_topics](
	[lesson_id] [bigint] NOT NULL,
	[topic_id] [bigint] NULL,
	[version] [bigint] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[lesson_id] ASC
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
CREATE TABLE [dbo].[dictation_lessons](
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
 CONSTRAINT [PK_dictation_lessons] PRIMARY KEY CLUSTERED 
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
CREATE TABLE [dbo].[dictation_results](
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
-- Khối schema 22: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 23: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 24: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
CREATE TABLE [dbo].[dictation_runtime_settings](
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
-- Khối schema 25: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 26: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 27: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
CREATE TABLE [dbo].[dictation_sentences](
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
-- Khối schema 28: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 29: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 30: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
CREATE TABLE [dbo].[dictation_settings_audit](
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
-- Khối schema 31: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 32: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 33: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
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
-- Khối schema 34: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 35: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 36: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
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
-- Khối schema 37: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 38: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 39: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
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
-- Khối schema 40: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 41: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 42: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
CREATE TABLE [dbo].[topic_sync_state](
	[id] [int] NOT NULL,
	[revision] [bigint] NOT NULL,
	[last_success] [datetimeoffset](6) NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)
GO
-- Khối schema 43: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 44: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 45: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
CREATE TABLE [dbo].[topics](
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
-- Khối schema 46: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 47: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_dictation_lessons_status] ON [dbo].[dictation_lessons]
(
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 48: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [idx_dictation_results_sentence_id] ON [dbo].[dictation_results]
(
	[sentence_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 49: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 50: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [idx_dictation_results_user_id] ON [dbo].[dictation_results]
(
	[user_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 51: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_dictation_results_sentence_id] ON [dbo].[dictation_results]
(
	[sentence_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 52: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [idx_dictation_sentences_lesson_id] ON [dbo].[dictation_sentences]
(
	[lesson_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 53: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_dictation_sentences_lesson_id] ON [dbo].[dictation_sentences]
(
	[lesson_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 54: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_dictation_settings_audit_created_at] ON [dbo].[dictation_settings_audit]
(
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 55: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[content_classification_audit] ADD  DEFAULT (sysdatetimeoffset()) FOR [created_at]
GO
-- Khối schema 56: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[content_classifications] ADD  DEFAULT ((0)) FOR [classification_version]
GO
-- Khối schema 57: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[dictation_lesson_topics] ADD  DEFAULT ((0)) FOR [version]
GO
-- Khối schema 58: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[dictation_runtime_settings] ADD  CONSTRAINT [DF_dictation_runtime_settings_updated_at]  DEFAULT (sysutcdatetime()) FOR [updated_at]
GO
-- Khối schema 59: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[dictation_runtime_settings] ADD  CONSTRAINT [DF_dictation_runtime_settings_row_version]  DEFAULT ((0)) FOR [row_version]
GO
-- Khối schema 60: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[dictation_settings_audit] ADD  CONSTRAINT [DF_dictation_settings_audit_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 61: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[module_topics] ADD  CONSTRAINT [DF_module_topics_active]  DEFAULT ((1)) FOR [is_active]
GO
-- Khối schema 62: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[module_topics] ADD  CONSTRAINT [DF_module_topics_version]  DEFAULT ((0)) FOR [topic_version]
GO
-- Khối schema 63: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[module_topics] ADD  CONSTRAINT [DF_module_topics_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 64: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[content_learning_goals]  WITH CHECK ADD FOREIGN KEY([goal_code])
REFERENCES [dbo].[learning_goals] ([code])
GO
-- Khối schema 65: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[dictation_lesson_topics]  WITH CHECK ADD  CONSTRAINT [FK_lesson_module_topic] FOREIGN KEY([topic_id])
REFERENCES [dbo].[module_topics] ([id])
GO
-- Khối schema 66: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[dictation_lesson_topics] CHECK CONSTRAINT [FK_lesson_module_topic]
GO
-- Khối schema 67: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[dictation_lesson_topics]  WITH CHECK ADD  CONSTRAINT [FK_lesson_topic_lesson] FOREIGN KEY([lesson_id])
REFERENCES [dbo].[dictation_lessons] ([id])
ON DELETE CASCADE
GO
-- Khối schema 68: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[dictation_lesson_topics] CHECK CONSTRAINT [FK_lesson_topic_lesson]
GO
-- Khối schema 69: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[dictation_results]  WITH CHECK ADD  CONSTRAINT [FK_dictation_results_sentence] FOREIGN KEY([sentence_id])
REFERENCES [dbo].[dictation_sentences] ([id])
GO
-- Khối schema 70: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[dictation_results] CHECK CONSTRAINT [FK_dictation_results_sentence]
GO
-- Khối schema 71: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[dictation_sentences]  WITH CHECK ADD  CONSTRAINT [FK_dictation_sentences_lesson] FOREIGN KEY([lesson_id])
REFERENCES [dbo].[dictation_lessons] ([id])
GO
-- Khối schema 72: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[dictation_sentences] CHECK CONSTRAINT [FK_dictation_sentences_lesson]
GO
-- Khối schema 73: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[cefr_levels]  WITH CHECK ADD CHECK  (([code]='C2' OR [code]='C1' OR [code]='B2' OR [code]='B1' OR [code]='A2' OR [code]='A1'))
GO
-- Khối schema 74: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[content_classifications]  WITH CHECK ADD CHECK  (([classification_version]>=(0)))
GO
-- Khối schema 75: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[content_classifications]  WITH CHECK ADD CHECK  (([level_basis]='CONFLICT' OR [level_basis]='NOT_APPLICABLE' OR [level_basis]='UNSPECIFIED' OR [level_basis]='UNREVIEWED' OR [level_basis]='EDITORIAL' OR [level_basis]='SOURCE'))
GO
-- Khối schema 76: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[dictation_runtime_settings]  WITH CHECK ADD  CONSTRAINT [CK_dictation_runtime_settings_singleton] CHECK  (([id]=(1)))
GO
-- Khối schema 77: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[dictation_runtime_settings] CHECK CONSTRAINT [CK_dictation_runtime_settings_singleton]
GO
-- Khối schema 78: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[dictation_runtime_settings]  WITH CHECK ADD  CONSTRAINT [CK_dictation_runtime_settings_sleep] CHECK  (([ytdlp_sleep_requests] IS NULL OR [ytdlp_sleep_requests]>=(0) AND [ytdlp_sleep_requests]<=(10)))
GO
-- Khối schema 79: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[dictation_runtime_settings] CHECK CONSTRAINT [CK_dictation_runtime_settings_sleep]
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
-- Dữ liệu khởi tạo module_topics: 3 dòng; giữ ID nội dung, không mang lịch sử người học.
SET IDENTITY_INSERT dbo.[module_topics] ON;
INSERT dbo.[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES
(1,N'Du lịch',N'Travel',N'du-lich-8eae3849c75540bcaa800e1fb5cd44a0',N'Sân bay, khách sạn và những chuyến đi.',1,0,N'2026-11-26T17:39:18.389865Z'),
(3,N'Thiên nhiên và môi trường',N'Nature and environment',N'thien-nhien-moi-truong',N'Thiên nhiên, làm vườn, dã ngoại và bảo vệ môi trường.',1,0,N'2026-11-28T03:35:09.795907+07:00'),
(4,N'Công việc',N'Work',N'cong-viec',N'Phỏng vấn, tuyển dụng và giao tiếp trong công việc.',1,0,N'2026-11-28T03:35:09.795907+07:00');
SET IDENTITY_INSERT dbo.[module_topics] OFF;
GO
-- Dữ liệu khởi tạo topics: 1 dòng; giữ ID nội dung, không mang lịch sử người học.
INSERT dbo.[topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version]) VALUES
(1,N'Du lịch',N'Travel',N'du-lich-8eae3849c75540bcaa800e1fb5cd44a0',N'Sân bay, khách sạn và những chuyến đi.',1,0);
GO
-- Dữ liệu khởi tạo dictation_lessons: 4 dòng; giữ ID nội dung, không mang lịch sử người học.
SET IDENTITY_INSERT dbo.[dictation_lessons] ON;
INSERT dbo.[dictation_lessons]([id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[category_id],[created_by],[created_at],[updated_at]) VALUES
(41,N'Daily Dictation 1 - Nghe Chép Chính Tả - LEVEL A1 - Easy Learning English',N'Hội thoại về buổi dã ngoại bên sông và thu gom rác để bảo vệ môi trường.',N'https://www.youtube.com/watch?v=1SEp8N_5i3A&list=PLptMitTY6w6HQjsjNnG0RhVvEq_cEPxM_',N'dictation/41/full.mp3',N'dictation/41/thumbnail.jpg',N'A1',N'PUBLISHED',1,NULL,N'2026-10-24T15:06:23.250679Z',N'2026-11-28T03:35:09.797410+07:00'),
(43,N'Daily Dictation 1 - Nghe Chép Chính Tả - LEVEL A1 - Easy Learning English',N'Hội thoại về buổi dã ngoại bên sông và thu gom rác để bảo vệ môi trường.',N'https://www.youtube.com/watch?v=1SEp8N_5i3A&list=PLptMitTY6w6HQjsjNnG0RhVvEq_cEPxM_',N'dictation/43/full.mp3',N'dictation/43/thumbnail.jpg',N'A1',N'PUBLISHED',NULL,NULL,N'2026-10-24T20:37:08.142760Z',N'2026-11-28T03:35:09.799413+07:00'),
(44,N'Daily Dictation 3 - Nghe Chép Chính Tả - LEVEL A1 - Easy Learning English',N'Hội thoại về chăm sóc cây hoa hồng và sử dụng phân bón.',N'https://www.youtube.com/watch?v=pae_jccWYnA&list=PLptMitTY6w6HQjsjNnG0RhVvEq_cEPxM_&index=3',N'dictation/44/full.mp3',N'dictation/44/thumbnail.jpg',N'B1',N'PUBLISHED',2,NULL,N'2026-11-03T15:21:10.711920Z',N'2026-11-28T03:35:09.799413+07:00'),
(46,N'Job Interview in English 💼 | Common Questions & Easy Answers for Beginners (A1–A2)',N'Hội thoại và câu trả lời mẫu trong phỏng vấn xin việc.',N'https://www.youtube.com/watch?v=u4AbgvIuDrk&t=1s',N'dictation/46/full.mp3',N'dictation/46/thumbnail.jpg',N'A2',N'PUBLISHED',NULL,NULL,N'2026-11-27T17:52:51.342046Z',N'2026-11-28T03:35:09.799969+07:00');
SET IDENTITY_INSERT dbo.[dictation_lessons] OFF;
GO
-- Dữ liệu khởi tạo content_classifications: 4 dòng; giữ ID nội dung, không mang lịch sử người học.
INSERT dbo.[content_classifications]([content_kind],[content_id],[level_basis],[evidence],[reviewed_level],[classification_version]) VALUES
(N'DICTATION',N'41',N'SOURCE',N'Giữ nhãn A1 hiện có; tiêu đề nguồn ghi LEVEL A1. Chưa đánh giá độc lập.',N'A1',0),
(N'DICTATION',N'43',N'SOURCE',N'Cùng URL nguồn và cùng transcript với bài 41 đã có A1; nguồn ghi LEVEL A1. Đây là nhãn nguồn, chưa phải đánh giá độc lập.',N'A1',0),
(N'DICTATION',N'44',N'CONFLICT',N'Giữ B1 hiện có. Tiêu đề video ghi A1 nhưng transcript có used to, rose bush, fertilizer; chưa đủ căn cứ để tự thay mức. Cần biên tập viên thẩm định nội dung và âm thanh.',N'B1',0),
(N'DICTATION',N'46',N'SOURCE',N'Giữ A2 hiện có trong khoảng A1–A2 do tiêu đề nguồn cung cấp. Nội dung phỏng vấn đã đối chiếu transcript; không gắn mục tiêu TOEIC khi nguồn không nêu.',N'A2',0);
GO
-- Dữ liệu khởi tạo topic_sync_state: 1 dòng; giữ ID nội dung, không mang lịch sử người học.
INSERT dbo.[topic_sync_state]([id],[revision],[last_success]) VALUES
(1,1,NULL);
GO
-- Dữ liệu khởi tạo dictation_runtime_settings: 1 dòng; giữ ID nội dung, không mang lịch sử người học.
INSERT dbo.[dictation_runtime_settings]([id],[stt_base_url],[stt_model],[stt_api_key],[forced_alignment_enabled],[ytdlp_cookies_file],[ytdlp_cookies_from_browser],[ytdlp_proxy],[ytdlp_pot_provider_url],[ytdlp_player_clients],[ytdlp_force_ipv4],[ytdlp_sleep_requests],[updated_by],[updated_at],[row_version]) VALUES
(1,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,N'2026-11-28T00:00:00+00:00',0);
GO
-- Dữ liệu khởi tạo dictation_sentences: 92 dòng; giữ ID nội dung, không mang lịch sử người học.
SET IDENTITY_INSERT dbo.[dictation_sentences] ON;
INSERT dbo.[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) VALUES
(337,41,1,0.0,9.97,NULL,N'Unit 1. A picnic by the river.',N'[{"text":"Unit","start":7.5,"end":7.56},{"text":"1.","start":7.56,"end":8.12},{"text":"A","start":8.12,"end":8.7},{"text":"picnic","start":8.7,"end":8.96},{"text":"by","start":8.96,"end":9.34},{"text":"the","start":9.34,"end":9.52},{"text":"river.","start":9.52,"end":10.02}]',N'2026-10-24T15:07:59.591950Z'),
(338,41,2,11.278,16.434,NULL,N'This is a good spot. Let''s stop and have our picnic next to the river.',N'[{"text":"This","start":11.42,"end":11.62},{"text":"is","start":11.62,"end":11.9},{"text":"a","start":11.9,"end":12.06},{"text":"good","start":12.06,"end":12.26},{"text":"spot.","start":12.26,"end":12.62},{"text":"Let''s","start":12.62,"end":13.52},{"text":"stop","start":13.52,"end":13.88},{"text":"and","start":13.88,"end":14.12},{"text":"have","start":14.12,"end":14.36},{"text":"our","start":14.36,"end":14.56},{"text":"picnic","start":14.56,"end":14.9},{"text":"next","start":14.9,"end":15.42},{"text":"to","start":15.42,"end":15.66},{"text":"the","start":15.66,"end":15.8},{"text":"river.","start":15.8,"end":16.14}]',N'2026-10-24T15:07:59.594949Z'),
(339,41,3,16.654,21.02,NULL,N'Good idea. Walking always makes me hungry. I''m ready for lunch.',N'[{"text":"Good","start":16.66,"end":16.84},{"text":"idea.","start":16.84,"end":17.46},{"text":"Walking","start":17.46,"end":18.08},{"text":"always","start":18.08,"end":18.64},{"text":"makes","start":18.64,"end":19.0},{"text":"me","start":19.0,"end":19.22},{"text":"hungry.","start":19.22,"end":19.78},{"text":"I''m","start":19.78,"end":20.08},{"text":"ready","start":20.08,"end":20.36},{"text":"for","start":20.36,"end":20.6},{"text":"lunch.","start":20.6,"end":21.02}]',N'2026-10-24T15:07:59.596950Z'),
(340,41,4,21.3,23.06,NULL,N'We can sit here on the grass.',N'[{"text":"We","start":21.3,"end":21.54},{"text":"can","start":21.54,"end":21.78},{"text":"sit","start":21.78,"end":22.04},{"text":"here","start":22.04,"end":22.36},{"text":"on","start":22.36,"end":22.6},{"text":"the","start":22.6,"end":22.7},{"text":"grass.","start":22.7,"end":23.38}]',N'2026-10-24T15:07:59.597951Z'),
(341,41,5,23.06,28.562,NULL,N'Oh, no! Someone forgot to throw these empty paper bags away.',N'[{"text":"Oh,","start":22.74,"end":24.14},{"text":"no!","start":24.14,"end":24.24},{"text":"Someone","start":24.24,"end":25.32},{"text":"forgot","start":25.32,"end":25.76},{"text":"to","start":25.76,"end":26.1},{"text":"throw","start":26.1,"end":26.32},{"text":"these","start":26.32,"end":26.6},{"text":"empty","start":26.6,"end":27.06},{"text":"paper","start":27.06,"end":27.48},{"text":"bags","start":27.48,"end":27.92},{"text":"away.","start":27.92,"end":28.24}]',N'2026-10-24T15:07:59.597951Z'),
(342,41,6,28.846,30.802,NULL,N'There is litter everywhere.',N'[{"text":"There","start":28.88,"end":29.02},{"text":"is","start":29.02,"end":29.22},{"text":"litter","start":29.22,"end":29.52},{"text":"everywhere.","start":29.52,"end":30.76}]',N'2026-10-24T15:07:59.598951Z'),
(343,41,7,30.958,33.97,NULL,N'Why do people always leave litter around?',N'[{"text":"Why","start":31.02,"end":31.26},{"text":"do","start":31.26,"end":31.48},{"text":"people","start":31.48,"end":31.84},{"text":"always","start":31.84,"end":32.36},{"text":"leave","start":32.36,"end":32.84},{"text":"litter","start":32.84,"end":33.14},{"text":"around?","start":33.14,"end":33.6}]',N'2026-10-24T15:07:59.599950Z'),
(344,41,8,34.158,35.84,NULL,N'It''s not a nice thing to do.',N'[{"text":"It''s","start":34.18,"end":34.4},{"text":"not","start":34.4,"end":34.7},{"text":"a","start":34.7,"end":34.9},{"text":"nice","start":34.9,"end":35.12},{"text":"thing","start":35.12,"end":35.38},{"text":"to","start":35.38,"end":35.56},{"text":"do.","start":35.56,"end":35.84}]',N'2026-10-24T15:07:59.599950Z'),
(345,41,9,36.14,38.14,NULL,N'It spoils other people''s picnics.',N'[{"text":"It","start":36.14,"end":36.28},{"text":"spoils","start":36.28,"end":36.78},{"text":"other","start":36.78,"end":37.12},{"text":"people''s","start":37.12,"end":37.62},{"text":"picnics.","start":37.62,"end":38.14}]',N'2026-10-24T15:07:59.601032Z'),
(346,41,10,38.46,42.45,NULL,N'I think they are lazy, or maybe they just don''t care.',N'[{"text":"I","start":38.46,"end":38.72},{"text":"think","start":38.72,"end":39.0},{"text":"they","start":39.0,"end":39.26},{"text":"are","start":39.26,"end":39.42},{"text":"lazy,","start":39.42,"end":39.88},{"text":"or","start":39.88,"end":40.4},{"text":"maybe","start":40.4,"end":40.78},{"text":"they","start":40.78,"end":41.08},{"text":"just","start":41.08,"end":41.44},{"text":"don''t","start":41.44,"end":41.8},{"text":"care.","start":41.8,"end":42.14}]',N'2026-10-24T15:07:59.601032Z'),
(347,41,11,42.766,48.05,NULL,N'Look, there are some empty cans and glass bottles under that tree, too.',N'[{"text":"Look,","start":42.86,"end":43.28},{"text":"there","start":43.28,"end":43.68},{"text":"are","start":43.68,"end":43.84},{"text":"some","start":43.84,"end":44.08},{"text":"empty","start":44.08,"end":44.52},{"text":"cans","start":44.52,"end":45.02},{"text":"and","start":45.02,"end":45.24},{"text":"glass","start":45.24,"end":45.62},{"text":"bottles","start":45.62,"end":46.12},{"text":"under","start":46.12,"end":46.62},{"text":"that","start":46.62,"end":46.94},{"text":"tree,","start":46.94,"end":47.32},{"text":"too.","start":47.32,"end":47.68}]',N'2026-10-24T15:07:59.603032Z'),
(348,41,12,48.206,52.68,NULL,N'People should clean up before they leave and not leave litter lying around.',N'[{"text":"People","start":48.22,"end":48.5},{"text":"should","start":48.5,"end":48.76},{"text":"clean","start":48.76,"end":49.08},{"text":"up","start":49.08,"end":49.34},{"text":"before","start":49.34,"end":49.74},{"text":"they","start":49.74,"end":50.0},{"text":"leave","start":50.0,"end":50.34},{"text":"and","start":50.34,"end":50.84},{"text":"not","start":50.84,"end":51.22},{"text":"leave","start":51.22,"end":51.52},{"text":"litter","start":51.52,"end":51.78},{"text":"lying","start":51.78,"end":52.18},{"text":"around.","start":52.18,"end":52.68}]',N'2026-10-24T15:07:59.603032Z'),
(349,41,13,53.02,54.034,NULL,N'That''s right.',N'[{"text":"That''s","start":53.02,"end":53.38},{"text":"right.","start":53.38,"end":53.7}]',N'2026-10-24T15:07:59.604033Z'),
(350,41,14,54.222,60.306,NULL,N'Well, after our picnic, let''s pick up all the litter we can and take it out of here.',N'[{"text":"Well,","start":54.3,"end":54.74},{"text":"after","start":54.74,"end":55.04},{"text":"our","start":55.04,"end":55.28},{"text":"picnic,","start":55.28,"end":56.24},{"text":"let''s","start":56.24,"end":56.52},{"text":"pick","start":56.52,"end":56.78},{"text":"up","start":56.78,"end":57.02},{"text":"all","start":57.02,"end":57.3},{"text":"the","start":57.3,"end":57.5},{"text":"litter","start":57.5,"end":57.74},{"text":"we","start":57.74,"end":58.02},{"text":"can","start":58.02,"end":58.4},{"text":"and","start":58.4,"end":58.9},{"text":"take","start":58.9,"end":59.2},{"text":"it","start":59.2,"end":59.4},{"text":"out","start":59.4,"end":59.64},{"text":"of","start":59.64,"end":59.84},{"text":"here.","start":59.84,"end":60.12}]',N'2026-10-24T15:07:59.604033Z'),
(351,41,15,60.558,65.202,NULL,N'OK. And next week, let''s come back with friends and pick up some more.',N'[{"text":"OK.","start":60.58,"end":60.82},{"text":"And","start":60.82,"end":61.56},{"text":"next","start":61.56,"end":61.88},{"text":"week,","start":61.88,"end":62.16},{"text":"let''s","start":62.16,"end":62.6},{"text":"come","start":62.6,"end":62.78},{"text":"back","start":62.78,"end":63.06},{"text":"with","start":63.06,"end":63.3},{"text":"friends","start":63.3,"end":63.66},{"text":"and","start":63.66,"end":64.04},{"text":"pick","start":64.04,"end":64.34},{"text":"up","start":64.34,"end":64.5},{"text":"some","start":64.5,"end":64.66},{"text":"more.","start":64.66,"end":65.0}]',N'2026-10-24T15:07:59.605033Z'),
(352,41,16,65.326,66.06,NULL,N'Good idea!',N'[{"text":"Good","start":65.4,"end":65.68},{"text":"idea!","start":65.68,"end":66.06}]',N'2026-10-24T15:07:59.606033Z'),
(353,43,1,0.0,9.97,NULL,N'Unit 1. A picnic by the river.',N'[{"text":"Unit","start":7.5,"end":7.56},{"text":"1.","start":7.56,"end":8.12},{"text":"A","start":8.12,"end":8.7},{"text":"picnic","start":8.7,"end":8.96},{"text":"by","start":8.96,"end":9.34},{"text":"the","start":9.34,"end":9.52},{"text":"river.","start":9.52,"end":10.02}]',N'2026-10-24T20:37:16.982922Z'),
(354,43,2,11.278,16.434,NULL,N'This is a good spot. Let''s stop and have our picnic next to the river.',N'[{"text":"This","start":11.42,"end":11.62},{"text":"is","start":11.62,"end":11.9},{"text":"a","start":11.9,"end":12.06},{"text":"good","start":12.06,"end":12.26},{"text":"spot.","start":12.26,"end":12.62},{"text":"Let''s","start":12.62,"end":13.52},{"text":"stop","start":13.52,"end":13.88},{"text":"and","start":13.88,"end":14.12},{"text":"have","start":14.12,"end":14.36},{"text":"our","start":14.36,"end":14.56},{"text":"picnic","start":14.56,"end":14.9},{"text":"next","start":14.9,"end":15.42},{"text":"to","start":15.42,"end":15.66},{"text":"the","start":15.66,"end":15.8},{"text":"river.","start":15.8,"end":16.14}]',N'2026-10-24T20:37:16.988171Z'),
(355,43,3,16.654,21.02,NULL,N'Good idea. Walking always makes me hungry. I''m ready for lunch.',N'[{"text":"Good","start":16.66,"end":16.84},{"text":"idea.","start":16.84,"end":17.46},{"text":"Walking","start":17.46,"end":18.08},{"text":"always","start":18.08,"end":18.64},{"text":"makes","start":18.64,"end":19.0},{"text":"me","start":19.0,"end":19.22},{"text":"hungry.","start":19.22,"end":19.78},{"text":"I''m","start":19.78,"end":20.08},{"text":"ready","start":20.08,"end":20.36},{"text":"for","start":20.36,"end":20.6},{"text":"lunch.","start":20.6,"end":21.02}]',N'2026-10-24T20:37:16.988171Z'),
(356,43,4,21.3,23.06,NULL,N'We can sit here on the grass.',N'[{"text":"We","start":21.3,"end":21.54},{"text":"can","start":21.54,"end":21.78},{"text":"sit","start":21.78,"end":22.04},{"text":"here","start":22.04,"end":22.36},{"text":"on","start":22.36,"end":22.6},{"text":"the","start":22.6,"end":22.7},{"text":"grass.","start":22.7,"end":23.38}]',N'2026-10-24T20:37:16.988171Z'),
(357,43,5,23.06,28.562,NULL,N'Oh, no! Someone forgot to throw these empty paper bags away.',N'[{"text":"Oh,","start":22.74,"end":24.14},{"text":"no!","start":24.14,"end":24.24},{"text":"Someone","start":24.24,"end":25.32},{"text":"forgot","start":25.32,"end":25.76},{"text":"to","start":25.76,"end":26.1},{"text":"throw","start":26.1,"end":26.32},{"text":"these","start":26.32,"end":26.6},{"text":"empty","start":26.6,"end":27.06},{"text":"paper","start":27.06,"end":27.48},{"text":"bags","start":27.48,"end":27.92},{"text":"away.","start":27.92,"end":28.24}]',N'2026-10-24T20:37:16.988171Z'),
(358,43,6,28.846,30.802,NULL,N'There is litter everywhere.',N'[{"text":"There","start":28.88,"end":29.02},{"text":"is","start":29.02,"end":29.22},{"text":"litter","start":29.22,"end":29.52},{"text":"everywhere.","start":29.52,"end":30.76}]',N'2026-10-24T20:37:16.988171Z'),
(359,43,7,30.958,33.97,NULL,N'Why do people always leave litter around?',N'[{"text":"Why","start":31.02,"end":31.26},{"text":"do","start":31.26,"end":31.48},{"text":"people","start":31.48,"end":31.84},{"text":"always","start":31.84,"end":32.36},{"text":"leave","start":32.36,"end":32.84},{"text":"litter","start":32.84,"end":33.14},{"text":"around?","start":33.14,"end":33.6}]',N'2026-10-24T20:37:16.988171Z'),
(360,43,8,34.158,35.84,NULL,N'It''s not a nice thing to do.',N'[{"text":"It''s","start":34.18,"end":34.4},{"text":"not","start":34.4,"end":34.7},{"text":"a","start":34.7,"end":34.9},{"text":"nice","start":34.9,"end":35.12},{"text":"thing","start":35.12,"end":35.38},{"text":"to","start":35.38,"end":35.56},{"text":"do.","start":35.56,"end":35.84}]',N'2026-10-24T20:37:16.988171Z'),
(361,43,9,36.14,38.14,NULL,N'It spoils other people''s picnics.',N'[{"text":"It","start":36.14,"end":36.28},{"text":"spoils","start":36.28,"end":36.78},{"text":"other","start":36.78,"end":37.12},{"text":"people''s","start":37.12,"end":37.62},{"text":"picnics.","start":37.62,"end":38.14}]',N'2026-10-24T20:37:16.988171Z'),
(362,43,10,38.46,42.45,NULL,N'I think they are lazy, or maybe they just don''t care.',N'[{"text":"I","start":38.46,"end":38.72},{"text":"think","start":38.72,"end":39.0},{"text":"they","start":39.0,"end":39.26},{"text":"are","start":39.26,"end":39.42},{"text":"lazy,","start":39.42,"end":39.88},{"text":"or","start":39.88,"end":40.4},{"text":"maybe","start":40.4,"end":40.78},{"text":"they","start":40.78,"end":41.08},{"text":"just","start":41.08,"end":41.44},{"text":"don''t","start":41.44,"end":41.8},{"text":"care.","start":41.8,"end":42.14}]',N'2026-10-24T20:37:16.988171Z'),
(363,43,11,42.766,48.05,NULL,N'Look, there are some empty cans and glass bottles under that tree, too.',N'[{"text":"Look,","start":42.86,"end":43.28},{"text":"there","start":43.28,"end":43.68},{"text":"are","start":43.68,"end":43.84},{"text":"some","start":43.84,"end":44.08},{"text":"empty","start":44.08,"end":44.52},{"text":"cans","start":44.52,"end":45.02},{"text":"and","start":45.02,"end":45.24},{"text":"glass","start":45.24,"end":45.62},{"text":"bottles","start":45.62,"end":46.12},{"text":"under","start":46.12,"end":46.62},{"text":"that","start":46.62,"end":46.94},{"text":"tree,","start":46.94,"end":47.32},{"text":"too.","start":47.32,"end":47.68}]',N'2026-10-24T20:37:16.988171Z'),
(364,43,12,48.206,52.68,NULL,N'People should clean up before they leave and not leave litter lying around.',N'[{"text":"People","start":48.22,"end":48.5},{"text":"should","start":48.5,"end":48.76},{"text":"clean","start":48.76,"end":49.08},{"text":"up","start":49.08,"end":49.34},{"text":"before","start":49.34,"end":49.74},{"text":"they","start":49.74,"end":50.0},{"text":"leave","start":50.0,"end":50.34},{"text":"and","start":50.34,"end":50.84},{"text":"not","start":50.84,"end":51.22},{"text":"leave","start":51.22,"end":51.52},{"text":"litter","start":51.52,"end":51.78},{"text":"lying","start":51.78,"end":52.18},{"text":"around.","start":52.18,"end":52.68}]',N'2026-10-24T20:37:17.004813Z'),
(365,43,13,53.02,54.034,NULL,N'That''s right.',N'[{"text":"That''s","start":53.02,"end":53.38},{"text":"right.","start":53.38,"end":53.7}]',N'2026-10-24T20:37:17.004813Z'),
(366,43,14,54.222,60.306,NULL,N'Well, after our picnic, let''s pick up all the litter we can and take it out of here.',N'[{"text":"Well,","start":54.3,"end":54.74},{"text":"after","start":54.74,"end":55.04},{"text":"our","start":55.04,"end":55.28},{"text":"picnic,","start":55.28,"end":56.24},{"text":"let''s","start":56.24,"end":56.52},{"text":"pick","start":56.52,"end":56.78},{"text":"up","start":56.78,"end":57.02},{"text":"all","start":57.02,"end":57.3},{"text":"the","start":57.3,"end":57.5},{"text":"litter","start":57.5,"end":57.74},{"text":"we","start":57.74,"end":58.02},{"text":"can","start":58.02,"end":58.4},{"text":"and","start":58.4,"end":58.9},{"text":"take","start":58.9,"end":59.2},{"text":"it","start":59.2,"end":59.4},{"text":"out","start":59.4,"end":59.64},{"text":"of","start":59.64,"end":59.84},{"text":"here.","start":59.84,"end":60.12}]',N'2026-10-24T20:37:17.004813Z'),
(367,43,15,60.558,65.202,NULL,N'OK. And next week, let''s come back with friends and pick up some more.',N'[{"text":"OK.","start":60.58,"end":60.82},{"text":"And","start":60.82,"end":61.56},{"text":"next","start":61.56,"end":61.88},{"text":"week,","start":61.88,"end":62.16},{"text":"let''s","start":62.16,"end":62.6},{"text":"come","start":62.6,"end":62.78},{"text":"back","start":62.78,"end":63.06},{"text":"with","start":63.06,"end":63.3},{"text":"friends","start":63.3,"end":63.66},{"text":"and","start":63.66,"end":64.04},{"text":"pick","start":64.04,"end":64.34},{"text":"up","start":64.34,"end":64.5},{"text":"some","start":64.5,"end":64.66},{"text":"more.","start":64.66,"end":65.0}]',N'2026-10-24T20:37:17.004813Z'),
(368,43,16,65.326,66.06,NULL,N'Good idea!',N'[{"text":"Good","start":65.4,"end":65.68},{"text":"idea!","start":65.68,"end":66.06}]',N'2026-10-24T20:37:17.004813Z'),
(369,44,1,0.0,14.002,NULL,N'Unit 3. Growing Roses Excuse me, ma''am.',N'[{"text":"Unit","start":8.84,"end":8.96},{"text":"3.","start":8.96,"end":9.62},{"text":"Growing","start":9.62,"end":10.2},{"text":"Roses","start":10.2,"end":10.72},{"text":"Excuse","start":12.64,"end":13.02},{"text":"me,","start":13.02,"end":13.64},{"text":"ma''am.","start":13.64,"end":13.92}]',N'2026-11-03T15:21:30.493227Z'),
(370,44,2,14.222,16.914,NULL,N'I have a problem with my rose bush.',N'[{"text":"I","start":13.92,"end":14.36},{"text":"have","start":14.36,"end":14.66},{"text":"a","start":14.66,"end":14.88},{"text":"problem","start":14.88,"end":15.34},{"text":"with","start":15.34,"end":15.78},{"text":"my","start":15.78,"end":16.0},{"text":"rose","start":16.0,"end":16.42},{"text":"bush.","start":16.42,"end":16.86}]',N'2026-11-03T15:21:30.498241Z'),
(371,44,3,17.166,23.48,NULL,N'It used to produce a lot of pink roses, but now it doesn''t produce any flowers at all.',N'[{"text":"It","start":17.14,"end":17.34},{"text":"used","start":17.34,"end":17.68},{"text":"to","start":17.68,"end":17.88},{"text":"produce","start":17.88,"end":18.3},{"text":"a","start":18.3,"end":18.66},{"text":"lot","start":18.66,"end":18.86},{"text":"of","start":18.86,"end":19.08},{"text":"pink","start":19.08,"end":19.38},{"text":"roses,","start":19.38,"end":20.02},{"text":"but","start":20.02,"end":20.52},{"text":"now","start":20.52,"end":20.86},{"text":"it","start":20.86,"end":21.1},{"text":"doesn''t","start":21.1,"end":21.48},{"text":"produce","start":21.48,"end":21.92},{"text":"any","start":21.92,"end":22.26},{"text":"flowers","start":22.26,"end":22.72},{"text":"at","start":22.72,"end":23.08},{"text":"all.","start":23.08,"end":23.48}]',N'2026-11-03T15:21:30.500239Z'),
(372,44,4,23.68,29.714,NULL,N'I see. That does seem like a problem. Do the leaves on the plant look healthy?',N'[{"text":"I","start":23.68,"end":23.86},{"text":"see.","start":23.86,"end":24.5},{"text":"That","start":24.5,"end":24.98},{"text":"does","start":24.98,"end":25.34},{"text":"seem","start":25.34,"end":25.68},{"text":"like","start":25.68,"end":26.02},{"text":"a","start":26.02,"end":26.14},{"text":"problem.","start":26.14,"end":26.54},{"text":"Do","start":26.54,"end":27.3},{"text":"the","start":27.3,"end":27.54},{"text":"leaves","start":27.54,"end":27.92},{"text":"on","start":27.92,"end":28.22},{"text":"the","start":28.22,"end":28.36},{"text":"plant","start":28.36,"end":28.68},{"text":"look","start":28.68,"end":28.98},{"text":"healthy?","start":28.98,"end":29.66}]',N'2026-11-03T15:21:30.502238Z'),
(373,44,5,29.87,37.01,NULL,N'Not really. The leaves used to be very green. Now most of them have turned brown.',N'[{"text":"Not","start":30.0,"end":30.28},{"text":"really.","start":30.28,"end":30.98},{"text":"The","start":30.98,"end":31.62},{"text":"leaves","start":31.62,"end":31.94},{"text":"used","start":31.94,"end":32.4},{"text":"to","start":32.4,"end":32.66},{"text":"be","start":32.66,"end":32.94},{"text":"very","start":32.94,"end":33.36},{"text":"green.","start":33.36,"end":34.08},{"text":"Now","start":34.08,"end":34.58},{"text":"most","start":34.58,"end":35.06},{"text":"of","start":35.06,"end":35.36},{"text":"them","start":35.36,"end":35.54},{"text":"have","start":35.54,"end":35.86},{"text":"turned","start":35.86,"end":36.26},{"text":"brown.","start":36.26,"end":36.98}]',N'2026-11-03T15:21:30.503238Z'),
(374,44,6,37.134,40.978,NULL,N'Well, I think your rose bush needs some fertilizer.',N'[{"text":"Well,","start":37.18,"end":37.7},{"text":"I","start":37.7,"end":37.9},{"text":"think","start":37.9,"end":38.2},{"text":"your","start":38.2,"end":38.48},{"text":"rose","start":38.48,"end":38.88},{"text":"bush","start":38.88,"end":39.14},{"text":"needs","start":39.14,"end":39.64},{"text":"some","start":39.64,"end":39.88},{"text":"fertilizer.","start":39.88,"end":40.36}]',N'2026-11-03T15:21:30.505241Z'),
(375,44,7,41.198,45.298,NULL,N'OK. What sort of fertilizer do you think I should use?',N'[{"text":"OK.","start":41.2,"end":41.5},{"text":"What","start":41.5,"end":42.4},{"text":"sort","start":42.4,"end":42.72},{"text":"of","start":42.72,"end":42.94},{"text":"fertilizer","start":42.94,"end":43.44},{"text":"do","start":43.44,"end":43.9},{"text":"you","start":43.9,"end":44.08},{"text":"think","start":44.08,"end":44.32},{"text":"I","start":44.32,"end":44.52},{"text":"should","start":44.52,"end":44.72},{"text":"use?","start":44.72,"end":45.14}]',N'2026-11-03T15:21:30.507252Z'),
(376,44,8,45.518,51.89,NULL,N'This liquid fertilizer is very good. It will help make your rose leaves green again.',N'[{"text":"This","start":45.58,"end":45.84},{"text":"liquid","start":45.84,"end":46.32},{"text":"fertilizer","start":46.32,"end":46.82},{"text":"is","start":46.82,"end":47.42},{"text":"very","start":47.42,"end":47.78},{"text":"good.","start":47.78,"end":48.2},{"text":"It","start":48.2,"end":48.96},{"text":"will","start":48.96,"end":49.2},{"text":"help","start":49.2,"end":49.52},{"text":"make","start":49.52,"end":49.86},{"text":"your","start":49.86,"end":50.06},{"text":"rose","start":50.06,"end":50.42},{"text":"leaves","start":50.42,"end":50.84},{"text":"green","start":50.84,"end":51.18},{"text":"again.","start":51.18,"end":51.52}]',N'2026-11-03T15:21:30.509253Z'),
(377,44,9,52.302,59.122,NULL,N'Then the plant should produce roses quite soon. The fertilizer costs about $10.',N'[{"text":"Then","start":52.38,"end":52.6},{"text":"the","start":52.6,"end":52.78},{"text":"plant","start":52.78,"end":53.12},{"text":"should","start":53.12,"end":53.44},{"text":"produce","start":53.44,"end":53.94},{"text":"roses","start":53.94,"end":54.36},{"text":"quite","start":54.36,"end":54.84},{"text":"soon.","start":54.84,"end":55.3},{"text":"The","start":55.3,"end":56.04},{"text":"fertilizer","start":56.04,"end":56.76},{"text":"costs","start":56.76,"end":57.46},{"text":"about $10.","start":57.46,"end":58.2}]',N'2026-11-03T15:21:30.511252Z'),
(378,44,10,59.342,62.706,NULL,N'How long will it take for my rosebush to recover?',N'[{"text":"How","start":59.42,"end":59.54},{"text":"long","start":59.54,"end":59.88},{"text":"will","start":59.88,"end":60.18},{"text":"it","start":60.18,"end":60.36},{"text":"take","start":60.36,"end":60.66},{"text":"for","start":60.66,"end":60.98},{"text":"my","start":60.98,"end":61.3},{"text":"rosebush","start":61.3,"end":61.8},{"text":"to","start":61.8,"end":62.02},{"text":"recover?","start":62.02,"end":62.66}]',N'2026-11-03T15:21:30.512251Z'),
(379,44,11,62.83,64.818,NULL,N'About two weeks, I think.',N'[{"text":"About","start":62.84,"end":63.18},{"text":"two","start":63.18,"end":63.56},{"text":"weeks,","start":63.56,"end":64.18},{"text":"I","start":64.18,"end":64.26},{"text":"think.","start":64.26,"end":64.82}]',N'2026-11-03T15:21:30.514255Z'),
(380,44,12,64.942,68.96,NULL,N'Great! I''ll take it. Thank you so much for your help.',N'[{"text":"Great!","start":64.98,"end":65.58},{"text":"I''ll","start":65.58,"end":66.08},{"text":"take","start":66.08,"end":66.38},{"text":"it.","start":66.38,"end":66.76},{"text":"Thank","start":66.76,"end":67.24},{"text":"you","start":67.24,"end":67.42},{"text":"so","start":67.42,"end":67.7},{"text":"much","start":67.7,"end":68.06},{"text":"for","start":68.06,"end":68.34},{"text":"your","start":68.34,"end":68.5},{"text":"help.","start":68.5,"end":68.96}]',N'2026-11-03T15:21:30.516252Z'),
(381,44,13,69.08,69.76,NULL,N'You''re welcome.',N'[{"text":"You''re","start":69.08,"end":69.34},{"text":"welcome.","start":69.34,"end":69.76}]',N'2026-11-03T15:21:30.517764Z'),
(474,46,0,0.0,3.922,NULL,N'Hi, I''m Ben. I''m here to learn English.',N'[{"text":"Hi,","start":0.9,"end":1.041},{"text":"I''m","start":1.601,"end":1.681},{"text":"Ben.","start":1.761,"end":1.981},{"text":"I''m","start":2.541,"end":2.641},{"text":"here","start":2.701,"end":2.841},{"text":"to","start":2.901,"end":2.961},{"text":"learn","start":3.021,"end":3.222},{"text":"English.","start":3.302,"end":3.642}]',N'2026-11-27T17:54:18.617793Z'),
(475,46,1,4.206,6.354,NULL,N'And I''m Emma. I''m here to help.',N'[{"text":"And","start":4.282,"end":4.362},{"text":"I''m","start":4.442,"end":4.542},{"text":"Emma.","start":4.722,"end":4.922},{"text":"I''m","start":5.383,"end":5.503},{"text":"here","start":5.603,"end":5.763},{"text":"to","start":5.823,"end":5.883},{"text":"help.","start":5.943,"end":6.083}]',N'2026-11-27T17:54:18.620795Z'),
(476,46,2,6.83,8.082,NULL,N'Let''s learn together.',N'[{"text":"Let''s","start":6.903,"end":7.103},{"text":"learn","start":7.183,"end":7.364},{"text":"together.","start":7.444,"end":7.844}]',N'2026-11-27T17:54:18.621793Z'),
(477,46,3,8.398,9.825,NULL,N'Let''s learn together.',N'[{"text":"Let''s","start":8.524,"end":8.744},{"text":"learn","start":8.824,"end":8.984},{"text":"together.","start":9.064,"end":9.405}]',N'2026-11-27T17:54:18.622794Z'),
(478,46,4,9.825,24.05,NULL,N'Hi, everyone. Welcome back to English with Emma and Ben. I''m Emma.',N'[{"text":"Hi,","start":13.777,"end":13.837},{"text":"everyone.","start":18.679,"end":18.919},{"text":"Welcome","start":19.96,"end":20.32},{"text":"back","start":20.4,"end":20.6},{"text":"to","start":20.7,"end":20.74},{"text":"English","start":21.0,"end":21.381},{"text":"with","start":21.521,"end":21.661},{"text":"Emma","start":21.921,"end":22.141},{"text":"and","start":22.341,"end":22.421},{"text":"Ben.","start":22.521,"end":22.601},{"text":"I''m","start":23.341,"end":23.422},{"text":"Emma.","start":23.582,"end":23.702}]',N'2026-11-27T17:54:18.623794Z'),
(479,46,5,24.366,27.314,NULL,N'And I''m Ben. Thanks for joining us again today.',N'[{"text":"And","start":24.462,"end":24.522},{"text":"I''m","start":24.862,"end":24.962},{"text":"Ben.","start":25.102,"end":25.262},{"text":"Thanks","start":25.883,"end":26.043},{"text":"for","start":26.083,"end":26.143},{"text":"joining","start":26.203,"end":26.443},{"text":"us","start":26.503,"end":26.563},{"text":"again","start":26.643,"end":26.823},{"text":"today.","start":26.883,"end":27.083}]',N'2026-11-27T17:54:18.623794Z'),
(480,46,6,27.662,30.706,NULL,N'If this is your first time here, welcome to the podcast.',N'[{"text":"If","start":27.764,"end":27.804},{"text":"this","start":27.864,"end":27.984},{"text":"is","start":28.044,"end":28.104},{"text":"your","start":28.124,"end":28.244},{"text":"first","start":28.304,"end":28.504},{"text":"time","start":28.564,"end":28.764},{"text":"here,","start":28.864,"end":29.044},{"text":"welcome","start":29.364,"end":29.685},{"text":"to","start":29.725,"end":29.765},{"text":"the","start":29.825,"end":29.885},{"text":"podcast.","start":29.925,"end":30.185}]',N'2026-11-27T17:54:18.624792Z'),
(481,46,7,31.182,39.026,NULL,N'We help you learn English by talking slowly, clearly, and using simple words and phrases.',N'[{"text":"We","start":31.325,"end":31.445},{"text":"help","start":31.566,"end":31.726},{"text":"you","start":31.886,"end":31.966},{"text":"learn","start":32.066,"end":32.306},{"text":"English","start":32.366,"end":32.966},{"text":"by","start":33.186,"end":33.246},{"text":"talking","start":33.366,"end":33.767},{"text":"slowly,","start":34.007,"end":34.527},{"text":"clearly,","start":35.087,"end":35.688},{"text":"and","start":36.208,"end":36.288},{"text":"using","start":36.448,"end":36.728},{"text":"simple","start":36.928,"end":37.288},{"text":"words","start":37.568,"end":37.889},{"text":"and","start":38.089,"end":38.169},{"text":"phrases.","start":38.249,"end":38.509}]',N'2026-11-27T17:54:18.624792Z'),
(482,46,8,39.438,42.002,NULL,N'And today''s topic is super useful.',N'[{"text":"And","start":39.499,"end":39.58},{"text":"today''s","start":39.64,"end":40.04},{"text":"topic","start":40.12,"end":40.52},{"text":"is","start":40.74,"end":40.82},{"text":"super","start":40.98,"end":41.301},{"text":"useful.","start":41.461,"end":41.761}]',N'2026-11-27T17:54:18.625792Z'),
(483,46,9,42.414,45.81,NULL,N'Job interviews, common questions, and answers.',N'[{"text":"Job","start":42.481,"end":42.742},{"text":"interviews,","start":42.802,"end":43.222},{"text":"common","start":43.782,"end":44.102},{"text":"questions,","start":44.183,"end":44.723},{"text":"and","start":44.943,"end":45.023},{"text":"answers.","start":45.163,"end":45.543}]',N'2026-11-27T17:54:18.626793Z'),
(484,46,10,46.35,52.146,NULL,N'Before we jump in, Ben, have you ever had a difficult job interview?',N'[{"text":"Before","start":46.404,"end":46.764},{"text":"we","start":46.844,"end":46.924},{"text":"jump","start":47.044,"end":47.245},{"text":"in,","start":47.465,"end":47.525},{"text":"Ben,","start":48.205,"end":48.405},{"text":"have","start":48.685,"end":48.866},{"text":"you","start":48.906,"end":49.046},{"text":"ever","start":49.286,"end":49.466},{"text":"had","start":49.626,"end":49.906},{"text":"a","start":50.106,"end":50.126},{"text":"difficult","start":50.367,"end":50.947},{"text":"job","start":51.127,"end":51.387},{"text":"interview?","start":51.527,"end":51.888}]',N'2026-11-27T17:54:18.626793Z'),
(485,46,11,52.686,53.81,NULL,N'Oh, yes.',N'[{"text":"Oh,","start":52.968,"end":53.068},{"text":"yes.","start":53.128,"end":53.469}]',N'2026-11-27T17:54:18.627793Z'),
(486,46,12,54.03,71.634,NULL,N'once I was so nervous I forgot the name of the company oh no that happens so today we want to help our listeners feel more confident and less nervous in interviews we''ll go over questions',N'[{"text":"once","start":54.339,"end":54.519},{"text":"I","start":54.979,"end":54.999},{"text":"was","start":55.099,"end":55.2},{"text":"so","start":55.36,"end":55.5},{"text":"nervous","start":55.68,"end":56.08},{"text":"I","start":56.42,"end":56.44},{"text":"forgot","start":56.56,"end":56.921},{"text":"the","start":57.041,"end":57.121},{"text":"name","start":57.241,"end":57.521},{"text":"of","start":57.601,"end":57.641},{"text":"the","start":57.721,"end":57.781},{"text":"company","start":57.861,"end":58.201},{"text":"oh","start":59.142,"end":59.242},{"text":"no","start":59.362,"end":59.582},{"text":"that","start":60.383,"end":60.543},{"text":"happens","start":60.623,"end":61.203},{"text":"so","start":62.124,"end":62.224},{"text":"today","start":62.404,"end":62.924},{"text":"we","start":63.224,"end":63.304},{"text":"want","start":63.384,"end":63.544},{"text":"to","start":63.604,"end":63.684},{"text":"help","start":63.865,"end":64.065},{"text":"our","start":64.285,"end":64.405},{"text":"listeners","start":64.525,"end":65.065},{"text":"feel","start":65.225,"end":65.506},{"text":"more","start":65.606,"end":65.846},{"text":"confident","start":66.126,"end":66.786},{"text":"and","start":67.367,"end":67.447},{"text":"less","start":67.567,"end":67.807},{"text":"nervous","start":67.987,"end":68.427},{"text":"in","start":68.627,"end":68.667},{"text":"interviews","start":68.787,"end":69.248},{"text":"we''ll","start":70.148,"end":70.328},{"text":"go","start":70.368,"end":70.448},{"text":"over","start":70.548,"end":70.689},{"text":"questions","start":70.809,"end":71.249}]',N'2026-11-27T17:54:18.627793Z'),
(487,46,13,71.662,84.818,NULL,N'good answers and even give you time to repeat and practice let''s start with some important words for job interviews interview a meeting to talk about a job',N'[{"text":"good","start":71.699,"end":71.859},{"text":"answers","start":72.039,"end":72.44},{"text":"and","start":72.7,"end":72.78},{"text":"even","start":73.04,"end":73.24},{"text":"give","start":73.34,"end":73.5},{"text":"you","start":73.54,"end":73.62},{"text":"time","start":73.76,"end":74.041},{"text":"to","start":74.141,"end":74.221},{"text":"repeat","start":74.321,"end":74.601},{"text":"and","start":74.881,"end":74.941},{"text":"practice","start":75.001,"end":75.421},{"text":"let''s","start":76.522,"end":76.722},{"text":"start","start":76.782,"end":77.003},{"text":"with","start":77.123,"end":77.263},{"text":"some","start":77.403,"end":77.603},{"text":"important","start":77.723,"end":78.223},{"text":"words","start":78.423,"end":78.764},{"text":"for","start":78.944,"end":79.064},{"text":"job","start":79.164,"end":79.404},{"text":"interviews","start":79.504,"end":79.944},{"text":"interview","start":81.205,"end":81.445},{"text":"a","start":82.646,"end":82.666},{"text":"meeting","start":82.766,"end":83.126},{"text":"to","start":83.227,"end":83.307},{"text":"talk","start":83.487,"end":83.707},{"text":"about","start":83.827,"end":84.067},{"text":"a","start":84.187,"end":84.227},{"text":"job","start":84.307,"end":84.507}]',N'2026-11-27T17:54:18.628793Z'),
(488,46,14,85.87,98.066,NULL,N'position the job title experience What you have done before Skills What you can do',N'[{"text":"position","start":85.938,"end":86.459},{"text":"the","start":87.679,"end":87.759},{"text":"job","start":87.879,"end":88.16},{"text":"title","start":88.32,"end":88.56},{"text":"experience","start":90.301,"end":90.701},{"text":"What","start":92.042,"end":92.162},{"text":"you","start":92.242,"end":92.322},{"text":"have","start":92.442,"end":92.642},{"text":"done","start":92.742,"end":92.962},{"text":"before","start":93.042,"end":93.422},{"text":"Skills","start":95.123,"end":95.724},{"text":"What","start":96.664,"end":96.784},{"text":"you","start":96.884,"end":96.944},{"text":"can","start":97.184,"end":97.445},{"text":"do","start":97.585,"end":97.705}]',N'2026-11-27T17:54:18.629793Z'),
(489,46,15,99.15,107.186,NULL,N'Strengths. Things you''re good at. Weaknesses. Things you want to improve.',N'[{"text":"Strengths.","start":99.286,"end":99.746},{"text":"Things","start":100.967,"end":101.267},{"text":"you''re","start":101.467,"end":101.687},{"text":"good","start":101.787,"end":101.987},{"text":"at.","start":102.067,"end":102.127},{"text":"Weaknesses.","start":103.588,"end":104.008},{"text":"Things","start":105.329,"end":105.649},{"text":"you","start":105.709,"end":105.809},{"text":"want","start":105.929,"end":106.129},{"text":"to","start":106.209,"end":106.249},{"text":"improve.","start":106.369,"end":106.77}]',N'2026-11-27T17:54:18.630793Z'),
(490,46,16,108.206,132.914,NULL,N'salary the money you earn full-time or part-time how many hours you work responsibilities your work duties let''s hear those in a sentence sure I have experience as a cashier my strength is',N'[{"text":"salary","start":108.36,"end":108.86},{"text":"the","start":109.881,"end":109.961},{"text":"money","start":110.081,"end":110.341},{"text":"you","start":110.461,"end":110.561},{"text":"earn","start":110.801,"end":110.921},{"text":"full-time","start":112.382,"end":113.082},{"text":"or","start":113.622,"end":113.702},{"text":"part-time","start":113.882,"end":114.503},{"text":"how","start":115.663,"end":115.803},{"text":"many","start":115.863,"end":116.063},{"text":"hours","start":116.263,"end":116.764},{"text":"you","start":116.944,"end":117.064},{"text":"work","start":117.144,"end":117.324},{"text":"responsibilities","start":118.885,"end":120.085},{"text":"your","start":121.145,"end":121.346},{"text":"work","start":121.606,"end":121.786},{"text":"duties","start":121.966,"end":122.346},{"text":"let''s","start":123.687,"end":123.907},{"text":"hear","start":123.967,"end":124.127},{"text":"those","start":124.207,"end":124.447},{"text":"in","start":124.627,"end":124.667},{"text":"a","start":124.747,"end":124.767},{"text":"sentence","start":124.847,"end":125.307},{"text":"sure","start":126.268,"end":126.568},{"text":"I","start":127.888,"end":127.908},{"text":"have","start":128.088,"end":128.288},{"text":"experience","start":128.388,"end":129.229},{"text":"as","start":129.509,"end":129.569},{"text":"a","start":129.669,"end":129.689},{"text":"cashier","start":129.749,"end":130.309},{"text":"my","start":131.91,"end":132.03},{"text":"strength","start":132.19,"end":132.71},{"text":"is","start":132.75,"end":132.91}]',N'2026-11-27T17:54:18.631793Z'),
(491,46,17,133.134,162.171,NULL,N'is communication i''m looking for a full-time position all right let''s go over some questions you''ll probably hear in an interview question one can you tell me about yourself this is often the first question a simple answer is i''m name and i have experience in your field i enjoy working with',N'[{"text":"is","start":133.221,"end":133.281},{"text":"communication","start":133.341,"end":134.161},{"text":"i''m","start":135.842,"end":135.962},{"text":"looking","start":136.062,"end":136.402},{"text":"for","start":136.542,"end":136.782},{"text":"a","start":137.042,"end":137.062},{"text":"full-time","start":137.242,"end":137.962},{"text":"position","start":138.102,"end":138.583},{"text":"all","start":139.523,"end":139.663},{"text":"right","start":139.723,"end":139.943},{"text":"let''s","start":140.603,"end":140.803},{"text":"go","start":140.863,"end":140.944},{"text":"over","start":141.044,"end":141.204},{"text":"some","start":141.264,"end":141.404},{"text":"questions","start":141.484,"end":141.964},{"text":"you''ll","start":142.164,"end":142.324},{"text":"probably","start":142.444,"end":142.884},{"text":"hear","start":143.084,"end":143.244},{"text":"in","start":143.364,"end":143.404},{"text":"an","start":143.484,"end":143.524},{"text":"interview","start":143.584,"end":143.885},{"text":"question","start":144.865,"end":145.225},{"text":"one","start":145.425,"end":145.545},{"text":"can","start":146.566,"end":146.686},{"text":"you","start":146.786,"end":146.886},{"text":"tell","start":147.046,"end":147.266},{"text":"me","start":147.346,"end":147.446},{"text":"about","start":147.706,"end":147.926},{"text":"yourself","start":147.986,"end":148.326},{"text":"this","start":149.407,"end":149.547},{"text":"is","start":149.687,"end":149.727},{"text":"often","start":150.027,"end":150.327},{"text":"the","start":150.447,"end":150.527},{"text":"first","start":150.747,"end":151.007},{"text":"question","start":151.187,"end":151.507},{"text":"a","start":152.548,"end":152.568},{"text":"simple","start":152.728,"end":153.048},{"text":"answer","start":153.208,"end":153.508},{"text":"is","start":153.668,"end":153.748},{"text":"i''m","start":154.649,"end":154.789},{"text":"name","start":155.209,"end":155.469},{"text":"and","start":156.429,"end":156.529},{"text":"i","start":156.789,"end":156.809},{"text":"have","start":156.949,"end":157.129},{"text":"experience","start":157.19,"end":157.93},{"text":"in","start":158.15,"end":158.21},{"text":"your","start":158.67,"end":158.83},{"text":"field","start":158.99,"end":159.27},{"text":"i","start":160.431,"end":160.451},{"text":"enjoy","start":160.591,"end":160.911},{"text":"working","start":161.031,"end":161.391},{"text":"with","start":161.451,"end":161.571}]',N'2026-11-27T17:54:18.631793Z'),
(492,46,18,162.362,165.17,NULL,N'people and I''m excited for this opportunity.',N'[{"text":"people","start":161.762,"end":162.002},{"text":"and","start":162.663,"end":162.783},{"text":"I''m","start":162.863,"end":162.963},{"text":"excited","start":163.063,"end":163.643},{"text":"for","start":163.864,"end":163.964},{"text":"this","start":164.024,"end":164.144},{"text":"opportunity.","start":164.284,"end":164.904}]',N'2026-11-27T17:54:18.632795Z'),
(493,46,19,165.646,166.706,NULL,N'Now you try.',N'[{"text":"Now","start":165.745,"end":165.885},{"text":"you","start":166.025,"end":166.125},{"text":"try.","start":166.225,"end":166.405}]',N'2026-11-27T17:54:18.633731Z'),
(494,46,20,167.374,168.434,NULL,N'Question 2.',N'[{"text":"Question","start":167.446,"end":167.846},{"text":"2.","start":167.966,"end":168.106}]',N'2026-11-27T17:54:18.635244Z'),
(495,46,21,169.102,170.706,NULL,N'Why do you want to work here?',N'[{"text":"Why","start":169.207,"end":169.347},{"text":"do","start":169.407,"end":169.467},{"text":"you","start":169.507,"end":169.587},{"text":"want","start":169.667,"end":169.848},{"text":"to","start":169.908,"end":169.988},{"text":"work","start":170.068,"end":170.228},{"text":"here?","start":170.328,"end":170.468}]',N'2026-11-27T17:54:18.637244Z'),
(496,46,22,171.374,172.69,NULL,N'Good answers.',N'[{"text":"Good","start":171.529,"end":171.729},{"text":"answers.","start":171.909,"end":172.149}]',N'2026-11-27T17:54:18.637244Z'),
(497,46,23,173.198,174.834,NULL,N'I like your company.',N'[{"text":"I","start":173.31,"end":173.33},{"text":"like","start":173.49,"end":173.71},{"text":"your","start":173.85,"end":173.99},{"text":"company.","start":174.11,"end":174.551}]',N'2026-11-27T17:54:18.638244Z'),
(498,46,24,175.278,195.442,NULL,N'I want to grow and learn more in this job Or I interested in your products and want to be part of your team question three what are your strengths you can say things like i organized i good at teamwork',N'[{"text":"I","start":175.361,"end":175.381},{"text":"want","start":175.481,"end":175.641},{"text":"to","start":175.701,"end":175.782},{"text":"grow","start":175.882,"end":176.222},{"text":"and","start":176.502,"end":176.582},{"text":"learn","start":176.642,"end":176.822},{"text":"more","start":176.982,"end":177.282},{"text":"in","start":177.462,"end":177.502},{"text":"this","start":177.583,"end":177.723},{"text":"job","start":177.823,"end":178.123},{"text":"Or","start":178.863,"end":178.963},{"text":"I","start":179.824,"end":179.844},{"text":"interested","start":180.104,"end":180.684},{"text":"in","start":180.964,"end":181.004},{"text":"your","start":181.064,"end":181.205},{"text":"products","start":181.325,"end":181.825},{"text":"and","start":182.465,"end":182.545},{"text":"want","start":182.625,"end":182.805},{"text":"to","start":182.845,"end":182.925},{"text":"be","start":182.985,"end":183.066},{"text":"part","start":183.286,"end":183.546},{"text":"of","start":183.706,"end":183.746},{"text":"your","start":183.806,"end":183.966},{"text":"team","start":184.046,"end":184.306},{"text":"question","start":185.167,"end":185.547},{"text":"three","start":185.667,"end":185.887},{"text":"what","start":186.748,"end":186.908},{"text":"are","start":187.088,"end":187.188},{"text":"your","start":187.228,"end":187.348},{"text":"strengths","start":187.428,"end":187.908},{"text":"you","start":189.149,"end":189.249},{"text":"can","start":189.329,"end":189.449},{"text":"say","start":189.569,"end":189.709},{"text":"things","start":189.849,"end":190.129},{"text":"like","start":190.229,"end":190.49},{"text":"i","start":191.39,"end":191.41},{"text":"organized","start":191.71,"end":192.111},{"text":"i","start":193.531,"end":193.551},{"text":"good","start":193.811,"end":194.132},{"text":"at","start":194.372,"end":194.412},{"text":"teamwork","start":194.572,"end":195.112}]',N'2026-11-27T17:54:18.638244Z'),
(499,46,25,196.366,198.226,NULL,N'I''m a fast learner.',N'[{"text":"I''m","start":196.462,"end":196.583},{"text":"a","start":196.643,"end":196.663},{"text":"fast","start":196.843,"end":197.183},{"text":"learner.","start":197.603,"end":197.943}]',N'2026-11-27T17:54:18.639244Z'),
(500,46,26,198.798,199.922,NULL,N'Let''s practice.',N'[{"text":"Let''s","start":198.904,"end":199.104},{"text":"practice.","start":199.164,"end":199.604}]',N'2026-11-27T17:54:18.640244Z'),
(501,46,27,200.302,202.93,NULL,N'Say, my strength is...',N'[{"text":"Say,","start":200.424,"end":200.664},{"text":"my","start":201.385,"end":201.565},{"text":"strength","start":201.745,"end":202.105},{"text":"is...","start":202.445,"end":202.585}]',N'2026-11-27T17:54:18.641243Z'),
(502,46,28,203.438,204.53,NULL,N'Question 4.',N'[{"text":"Question","start":203.506,"end":203.906},{"text":"4.","start":204.026,"end":204.206}]',N'2026-11-27T17:54:18.641243Z'),
(503,46,29,205.294,207.186,NULL,N'What is your weakness?',N'[{"text":"What","start":205.427,"end":205.607},{"text":"is","start":205.787,"end":205.847},{"text":"your","start":205.947,"end":206.147},{"text":"weakness?","start":206.267,"end":206.667}]',N'2026-11-27T17:54:18.642244Z'),
(504,46,30,207.662,210.098,NULL,N'Be honest but show improvement.',N'[{"text":"Be","start":207.708,"end":207.828},{"text":"honest","start":207.988,"end":208.348},{"text":"but","start":208.668,"end":208.788},{"text":"show","start":208.968,"end":209.149},{"text":"improvement.","start":209.329,"end":209.689}]',N'2026-11-27T17:54:18.642244Z'),
(505,46,31,210.798,214.002,NULL,N'I get nervous speaking in public but I''m practicing.',N'[{"text":"I","start":210.949,"end":210.969},{"text":"get","start":211.069,"end":211.23},{"text":"nervous","start":211.33,"end":211.69},{"text":"speaking","start":211.77,"end":212.11},{"text":"in","start":212.17,"end":212.21},{"text":"public","start":212.33,"end":212.67},{"text":"but","start":212.93,"end":213.03},{"text":"I''m","start":213.09,"end":213.15},{"text":"practicing.","start":213.23,"end":213.671}]',N'2026-11-27T17:54:18.643243Z'),
(506,46,32,214.862,217.49,NULL,N'I want to improve my computer skills.',N'[{"text":"I","start":215.011,"end":215.031},{"text":"want","start":215.131,"end":215.291},{"text":"to","start":215.351,"end":215.432},{"text":"improve","start":215.532,"end":215.872},{"text":"my","start":216.132,"end":216.232},{"text":"computer","start":216.312,"end":216.792},{"text":"skills.","start":216.872,"end":217.212}]',N'2026-11-27T17:54:18.644244Z'),
(507,46,33,218.094,219.25,NULL,N'Question 5.',N'[{"text":"Question","start":218.183,"end":218.583},{"text":"5.","start":218.723,"end":218.944}]',N'2026-11-27T17:54:18.644244Z'),
(508,46,34,219.918,222.034,NULL,N'Why should we hire you?',N'[{"text":"Why","start":220.064,"end":220.284},{"text":"should","start":220.504,"end":220.744},{"text":"we","start":220.825,"end":220.905},{"text":"hire","start":221.105,"end":221.425},{"text":"you?","start":221.545,"end":221.685}]',N'2026-11-27T17:54:18.645244Z'),
(509,46,35,222.83,231.09,NULL,N'You could say, I work hard, I learn fast, and I''m excited to help your company.',N'[{"text":"You","start":222.926,"end":223.046},{"text":"could","start":223.146,"end":223.306},{"text":"say,","start":223.406,"end":223.646},{"text":"I","start":224.666,"end":224.686},{"text":"work","start":224.886,"end":225.087},{"text":"hard,","start":225.267,"end":225.567},{"text":"I","start":226.387,"end":226.407},{"text":"learn","start":226.647,"end":226.907},{"text":"fast,","start":227.168,"end":227.568},{"text":"and","start":228.308,"end":228.388},{"text":"I''m","start":228.488,"end":228.608},{"text":"excited","start":228.688,"end":229.389},{"text":"to","start":229.749,"end":229.829},{"text":"help","start":229.929,"end":230.129},{"text":"your","start":230.229,"end":230.369},{"text":"company.","start":230.469,"end":230.829}]',N'2026-11-27T17:54:18.646245Z'),
(510,46,36,231.662,234.194,NULL,N'Let''s do a short interview role play.',N'[{"text":"Let''s","start":231.79,"end":232.03},{"text":"do","start":232.13,"end":232.27},{"text":"a","start":232.47,"end":232.49},{"text":"short","start":232.63,"end":232.89},{"text":"interview","start":233.03,"end":233.411},{"text":"role","start":233.531,"end":233.731},{"text":"play.","start":233.771,"end":233.991}]',N'2026-11-27T17:54:18.646245Z'),
(511,46,37,234.638,237.042,NULL,N'Okay, you be the interviewer.',N'[{"text":"Okay,","start":234.771,"end":235.051},{"text":"you","start":235.572,"end":235.712},{"text":"be","start":235.892,"end":236.012},{"text":"the","start":236.152,"end":236.212},{"text":"interviewer.","start":236.332,"end":236.772}]',N'2026-11-27T17:54:18.647245Z'),
(512,46,38,237.582,241.842,NULL,N'Hi, Emma. Thanks for coming. Can you tell me about yourself?',N'[{"text":"Hi,","start":237.723,"end":237.863},{"text":"Emma.","start":238.043,"end":238.243},{"text":"Thanks","start":238.784,"end":238.984},{"text":"for","start":239.044,"end":239.144},{"text":"coming.","start":239.204,"end":239.464},{"text":"Can","start":240.164,"end":240.264},{"text":"you","start":240.344,"end":240.444},{"text":"tell","start":240.525,"end":240.705},{"text":"me","start":240.745,"end":240.825},{"text":"about","start":240.905,"end":241.105},{"text":"yourself?","start":241.145,"end":241.525}]',N'2026-11-27T17:54:18.648244Z'),
(513,46,39,242.542,250.77,NULL,N'Yes, of course. I''m Emma. I have three years of experience in customer service.',N'[{"text":"Yes,","start":242.646,"end":242.906},{"text":"of","start":243.246,"end":243.286},{"text":"course.","start":243.406,"end":243.726},{"text":"I''m","start":244.707,"end":244.807},{"text":"Emma.","start":245.107,"end":245.247},{"text":"I","start":246.207,"end":246.227},{"text":"have","start":246.387,"end":246.668},{"text":"three","start":246.988,"end":247.288},{"text":"years","start":247.448,"end":247.808},{"text":"of","start":248.008,"end":248.048},{"text":"experience","start":248.148,"end":248.929},{"text":"in","start":249.149,"end":249.189},{"text":"customer","start":249.389,"end":249.869},{"text":"service.","start":250.029,"end":250.469}]',N'2026-11-27T17:54:18.648244Z'),
(514,46,40,251.246,256.274,NULL,N'I enjoy helping people and I''m excited for this opportunity.',N'[{"text":"I","start":251.41,"end":251.43},{"text":"enjoy","start":251.55,"end":251.91},{"text":"helping","start":252.15,"end":252.571},{"text":"people","start":252.711,"end":253.091},{"text":"and","start":253.671,"end":253.751},{"text":"I''m","start":253.851,"end":253.951},{"text":"excited","start":254.051,"end":254.652},{"text":"for","start":254.832,"end":254.952},{"text":"this","start":255.032,"end":255.172},{"text":"opportunity.","start":255.332,"end":255.992}]',N'2026-11-27T17:54:18.649244Z'),
(515,46,41,256.75,259.698,NULL,N'Great. Why do you want to work with us?',N'[{"text":"Great.","start":256.803,"end":257.063},{"text":"Why","start":257.984,"end":258.104},{"text":"do","start":258.164,"end":258.224},{"text":"you","start":258.264,"end":258.344},{"text":"want","start":258.424,"end":258.604},{"text":"to","start":258.644,"end":258.724},{"text":"work","start":258.804,"end":258.964},{"text":"with","start":259.024,"end":259.144},{"text":"us?","start":259.264,"end":259.345}]',N'2026-11-27T17:54:18.649244Z'),
(516,46,42,260.494,277.81,NULL,N'Because I like your products and I want to grow in my career with your team Very nice What is your biggest strength I very organized and I work well with others And your weakness?',N'[{"text":"Because","start":260.545,"end":260.925},{"text":"I","start":261.165,"end":261.185},{"text":"like","start":261.366,"end":261.586},{"text":"your","start":261.686,"end":261.826},{"text":"products","start":261.966,"end":262.446},{"text":"and","start":263.186,"end":263.287},{"text":"I","start":263.367,"end":263.387},{"text":"want","start":263.487,"end":263.667},{"text":"to","start":263.707,"end":263.827},{"text":"grow","start":263.947,"end":264.327},{"text":"in","start":264.627,"end":264.667},{"text":"my","start":264.767,"end":264.867},{"text":"career","start":265.007,"end":265.488},{"text":"with","start":265.788,"end":265.928},{"text":"your","start":265.988,"end":266.168},{"text":"team","start":266.248,"end":266.488},{"text":"Very","start":267.489,"end":267.729},{"text":"nice","start":267.809,"end":268.069},{"text":"What","start":269.19,"end":269.37},{"text":"is","start":269.47,"end":269.53},{"text":"your","start":269.57,"end":269.69},{"text":"biggest","start":269.83,"end":270.19},{"text":"strength","start":270.27,"end":270.57},{"text":"I","start":272.011,"end":272.031},{"text":"very","start":272.351,"end":272.651},{"text":"organized","start":272.871,"end":273.432},{"text":"and","start":273.772,"end":273.872},{"text":"I","start":273.972,"end":274.012},{"text":"work","start":274.152,"end":274.332},{"text":"well","start":274.552,"end":274.852},{"text":"with","start":275.113,"end":275.253},{"text":"others","start":275.393,"end":275.693},{"text":"And","start":276.673,"end":276.773},{"text":"your","start":276.813,"end":276.973},{"text":"weakness?","start":277.053,"end":277.494}]',N'2026-11-27T17:54:18.650244Z'),
(517,46,43,278.798,288.562,NULL,N'Sometimes I get nervous on the phone, but I''m practicing every day. Let''s give some simple tips for your next interview.',N'[{"text":"Sometimes","start":279.005,"end":279.706},{"text":"I","start":280.026,"end":280.046},{"text":"get","start":280.186,"end":280.346},{"text":"nervous","start":280.527,"end":280.967},{"text":"on","start":281.167,"end":281.207},{"text":"the","start":281.267,"end":281.347},{"text":"phone,","start":281.427,"end":281.687},{"text":"but","start":282.308,"end":282.428},{"text":"I''m","start":282.488,"end":282.608},{"text":"practicing","start":282.788,"end":283.549},{"text":"every","start":283.989,"end":284.25},{"text":"day.","start":284.41,"end":284.61},{"text":"Let''s","start":285.491,"end":285.711},{"text":"give","start":285.751,"end":285.931},{"text":"some","start":285.991,"end":286.171},{"text":"simple","start":286.351,"end":286.672},{"text":"tips","start":286.792,"end":287.072},{"text":"for","start":287.232,"end":287.352},{"text":"your","start":287.412,"end":287.572},{"text":"next","start":287.632,"end":287.853},{"text":"interview.","start":287.973,"end":288.213}]',N'2026-11-27T17:54:18.650244Z'),
(518,46,44,289.07,311.224,NULL,N'Tip 1. Practice answering common questions. Tip 2. Speak slowly and clearly tip 3 smile and make eye contact even on video calls tip 4 be honest tip 5 wear clean',N'[{"text":"Tip","start":289.103,"end":289.303},{"text":"1.","start":289.503,"end":289.603},{"text":"Practice","start":290.424,"end":290.864},{"text":"answering","start":291.064,"end":291.544},{"text":"common","start":291.824,"end":292.145},{"text":"questions.","start":292.245,"end":292.805},{"text":"Tip","start":293.705,"end":293.885},{"text":"2.","start":294.046,"end":294.266},{"text":"Speak","start":295.306,"end":295.546},{"text":"slowly","start":295.746,"end":296.347},{"text":"and","start":296.627,"end":296.707},{"text":"clearly","start":296.847,"end":297.147},{"text":"tip","start":298.228,"end":298.428},{"text":"3","start":298.588,"end":298.788},{"text":"smile","start":299.808,"end":300.349},{"text":"and","start":300.649,"end":300.729},{"text":"make","start":300.809,"end":300.969},{"text":"eye","start":301.229,"end":301.289},{"text":"contact","start":301.369,"end":301.769},{"text":"even","start":302.47,"end":302.67},{"text":"on","start":302.79,"end":302.83},{"text":"video","start":302.91,"end":303.23},{"text":"calls","start":303.31,"end":303.45},{"text":"tip","start":304.691,"end":304.891},{"text":"4","start":305.051,"end":305.311},{"text":"be","start":306.272,"end":306.392},{"text":"honest","start":306.752,"end":307.032},{"text":"tip","start":308.193,"end":308.393},{"text":"5","start":308.593,"end":308.893},{"text":"wear","start":309.713,"end":309.893},{"text":"clean","start":310.114,"end":310.474}]',N'2026-11-27T17:54:18.651243Z'),
(519,46,45,311.224,334.194,NULL,N'simple clothes also be polite say thank you for your time at the end we hope this podcast helped you feel more ready for your next interview remember you don''t need perfect english just speak clearly and be confident tell us in the comments have you had an english interview before',N'[{"text":"simple","start":310.964,"end":311.364},{"text":"clothes","start":311.585,"end":311.885},{"text":"also","start":312.945,"end":313.285},{"text":"be","start":313.605,"end":313.725},{"text":"polite","start":313.845,"end":314.226},{"text":"say","start":315.006,"end":315.186},{"text":"thank","start":315.366,"end":315.546},{"text":"you","start":315.626,"end":315.746},{"text":"for","start":315.846,"end":315.946},{"text":"your","start":315.986,"end":316.106},{"text":"time","start":316.187,"end":316.527},{"text":"at","start":316.707,"end":316.767},{"text":"the","start":316.807,"end":316.887},{"text":"end","start":317.047,"end":317.147},{"text":"we","start":318.227,"end":318.327},{"text":"hope","start":318.468,"end":318.668},{"text":"this","start":318.748,"end":318.888},{"text":"podcast","start":319.008,"end":319.568},{"text":"helped","start":319.768,"end":320.008},{"text":"you","start":320.048,"end":320.148},{"text":"feel","start":320.268,"end":320.448},{"text":"more","start":320.588,"end":320.829},{"text":"ready","start":320.989,"end":321.269},{"text":"for","start":321.489,"end":321.629},{"text":"your","start":321.669,"end":321.809},{"text":"next","start":321.889,"end":322.109},{"text":"interview","start":322.289,"end":322.609},{"text":"remember","start":323.53,"end":323.91},{"text":"you","start":324.55,"end":324.65},{"text":"don''t","start":324.79,"end":325.03},{"text":"need","start":325.13,"end":325.311},{"text":"perfect","start":325.411,"end":325.771},{"text":"english","start":325.871,"end":326.191},{"text":"just","start":326.811,"end":326.971},{"text":"speak","start":327.031,"end":327.251},{"text":"clearly","start":327.411,"end":327.772},{"text":"and","start":327.992,"end":328.072},{"text":"be","start":328.152,"end":328.272},{"text":"confident","start":328.392,"end":328.892},{"text":"tell","start":329.772,"end":329.953},{"text":"us","start":330.013,"end":330.073},{"text":"in","start":330.153,"end":330.193},{"text":"the","start":330.273,"end":330.333},{"text":"comments","start":330.433,"end":330.893},{"text":"have","start":331.533,"end":331.693},{"text":"you","start":331.753,"end":331.853},{"text":"had","start":331.973,"end":332.274},{"text":"an","start":332.414,"end":332.454},{"text":"english","start":332.654,"end":333.014},{"text":"interview","start":333.194,"end":333.554},{"text":"before","start":333.614,"end":333.954}]',N'2026-11-27T17:54:18.651243Z'),
(520,46,46,334.638,350.964,NULL,N'what question was difficult and don''t forget like this video subscribe to the channel and share with a friend who''s also learning english we''re proud of you keep practicing and good luck with your job search. Bye for now!',N'[{"text":"what","start":334.787,"end":334.907},{"text":"question","start":335.167,"end":335.668},{"text":"was","start":335.828,"end":335.928},{"text":"difficult","start":335.948,"end":336.609},{"text":"and","start":337.39,"end":337.47},{"text":"don''t","start":337.57,"end":337.75},{"text":"forget","start":337.81,"end":338.11},{"text":"like","start":338.691,"end":338.871},{"text":"this","start":338.951,"end":339.091},{"text":"video","start":339.152,"end":339.452},{"text":"subscribe","start":339.792,"end":340.293},{"text":"to","start":340.353,"end":340.393},{"text":"the","start":340.473,"end":340.533},{"text":"channel","start":340.593,"end":340.913},{"text":"and","start":341.154,"end":341.234},{"text":"share","start":341.354,"end":341.534},{"text":"with","start":341.554,"end":341.674},{"text":"a","start":341.754,"end":341.774},{"text":"friend","start":341.834,"end":342.075},{"text":"who''s","start":342.215,"end":342.375},{"text":"also","start":342.575,"end":342.795},{"text":"learning","start":342.896,"end":343.176},{"text":"english","start":343.276,"end":343.576},{"text":"we''re","start":344.658,"end":344.858},{"text":"proud","start":345.038,"end":345.318},{"text":"of","start":345.378,"end":345.418},{"text":"you","start":346.259,"end":346.319},{"text":"keep","start":346.399,"end":346.58},{"text":"practicing","start":346.7,"end":347.34},{"text":"and","start":347.681,"end":347.761},{"text":"good","start":347.921,"end":348.101},{"text":"luck","start":348.181,"end":348.362},{"text":"with","start":348.542,"end":348.662},{"text":"your","start":348.702,"end":348.842},{"text":"job","start":348.902,"end":349.102},{"text":"search.","start":349.162,"end":349.543},{"text":"Bye","start":350.464,"end":350.644},{"text":"for","start":350.704,"end":350.784},{"text":"now!","start":350.844,"end":350.964}]',N'2026-11-27T17:54:18.652243Z');
SET IDENTITY_INSERT dbo.[dictation_sentences] OFF;
GO
-- Dữ liệu khởi tạo dictation_lesson_topics: 4 dòng; giữ ID nội dung, không mang lịch sử người học.
INSERT dbo.[dictation_lesson_topics]([lesson_id],[topic_id],[version]) VALUES
(41,3,0),
(43,3,0),
(44,3,3),
(46,4,0);
GO
-- Dữ liệu khởi tạo content_learning_goals: 5 dòng; giữ ID nội dung, không mang lịch sử người học.
INSERT dbo.[content_learning_goals]([content_kind],[content_id],[goal_code]) VALUES
(N'DICTATION',N'41',N'COMMUNICATION'),
(N'DICTATION',N'43',N'COMMUNICATION'),
(N'DICTATION',N'44',N'COMMUNICATION'),
(N'DICTATION',N'46',N'COMMUNICATION'),
(N'DICTATION',N'46',N'WORKPLACE');
GO
-- Xác minh số bảng, cột và mọi số dòng ngay trong transaction; sai thì không COMMIT.
IF (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0)<>16 THROW 51085,N'Số bảng khởi tạo không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[cefr_levels])<>6 THROW 51085,N'Số dòng cefr_levels không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[content_classification_audit])<>0 THROW 51085,N'Số dòng content_classification_audit không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[content_classifications])<>4 THROW 51085,N'Số dòng content_classifications không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[content_learning_goals])<>5 THROW 51085,N'Số dòng content_learning_goals không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[dictation_lesson_topics])<>4 THROW 51085,N'Số dòng dictation_lesson_topics không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[dictation_lessons])<>4 THROW 51085,N'Số dòng dictation_lessons không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[dictation_results])<>0 THROW 51085,N'Số dòng dictation_results không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[dictation_runtime_settings])<>1 THROW 51085,N'Số dòng dictation_runtime_settings không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[dictation_sentences])<>92 THROW 51085,N'Số dòng dictation_sentences không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[dictation_settings_audit])<>0 THROW 51085,N'Số dòng dictation_settings_audit không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[learning_goals])<>5 THROW 51085,N'Số dòng learning_goals không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[module_topic_audit])<>0 THROW 51085,N'Số dòng module_topic_audit không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[module_topics])<>3 THROW 51085,N'Số dòng module_topics không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[topic_sync_state])<>1 THROW 51085,N'Số dòng topic_sync_state không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[topics])<>1 THROW 51085,N'Số dòng topics không khớp.',1;
UPDATE dbo.bootstrap_installation SET status=N'READY' WHERE package_id=N'tnenglish-clean-2026-11-28-v1';
COMMIT TRANSACTION;
-- Trả biên nhận để người cài biết chính xác DB đã hoàn tất.
SELECT DB_NAME() AS database_name,package_id,source_database,status,installed_at FROM dbo.bootstrap_installation;
