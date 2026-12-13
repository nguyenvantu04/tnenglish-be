/*
085 — ảnh chụp khởi tạo sạch cho tnenglish, gói tnenglish-clean-2026-11-28-v1.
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
INSERT dbo.bootstrap_installation(package_id,source_database,status) VALUES(N'tnenglish-clean-2026-11-28-v1',N'tnenglish',N'INSTALLING');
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
-- Khối schema 4: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 5: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 6: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 7: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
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
-- Khối schema 8: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_PADDING OFF
GO
-- Khối schema 9: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 10: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 11: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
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
-- Khối schema 12: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 13: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 14: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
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
-- Khối schema 15: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 16: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 17: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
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
-- Khối schema 18: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 19: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 20: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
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
-- Khối schema 21: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 22: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 23: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
CREATE TABLE [dbo].[topic_revision](
	[id] [int] NOT NULL,
	[revision] [bigint] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)
GO
-- Khối schema 24: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 25: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 26: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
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
-- Khối schema 27: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 28: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 29: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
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
-- Khối schema 30: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 31: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
CREATE UNIQUE NONCLUSTERED INDEX [UKoul14ho7bctbefv8jywp5v3i2] ON [dbo].[categories]
(
	[slug] ASC
)
WHERE ([slug] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 32: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 33: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [ix_learning_active_user_day] ON [dbo].[learning_active_sessions]
(
	[user_id] ASC,
	[activity_date] ASC
)
INCLUDE([active_seconds]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 34: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [idx_premium_payments_order_code] ON [dbo].[premium_payments]
(
	[order_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 35: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 36: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [idx_premium_payments_txn_ref] ON [dbo].[premium_payments]
(
	[txn_ref] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 37: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 38: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [idx_premium_payments_user_id] ON [dbo].[premium_payments]
(
	[user_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 39: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[learning_active_sessions] ADD  CONSTRAINT [df_learning_active_seconds]  DEFAULT ((0)) FOR [active_seconds]
GO
-- Khối schema 40: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[topics] ADD  DEFAULT ((1)) FOR [is_active]
GO
-- Khối schema 41: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[topics] ADD  DEFAULT ((0)) FOR [topic_version]
GO
-- Khối schema 42: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[topics] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
GO
-- Khối schema 43: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[learning_activity_cursors]  WITH CHECK ADD  CONSTRAINT [fk_learning_cursor_receipt] FOREIGN KEY([receipt_id])
REFERENCES [dbo].[learning_active_sessions] ([id])
GO
-- Khối schema 44: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[learning_activity_cursors] CHECK CONSTRAINT [fk_learning_cursor_receipt]
GO
-- Khối schema 45: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[learning_active_sessions]  WITH CHECK ADD  CONSTRAINT [ck_learning_active_seconds] CHECK  (([active_seconds]>=(0) AND [active_seconds]<=(14400)))
GO
-- Khối schema 46: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[learning_active_sessions] CHECK CONSTRAINT [ck_learning_active_seconds]
GO
-- Khối schema 47: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[learning_active_sessions]  WITH CHECK ADD  CONSTRAINT [ck_learning_active_skill] CHECK  (([skill]='SPEAKING' OR [skill]='VOCABULARY' OR [skill]='SHADOWING' OR [skill]='DICTATION'))
GO
-- Khối schema 48: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[learning_active_sessions] CHECK CONSTRAINT [ck_learning_active_skill]
GO
-- Khối schema 49: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[learning_activity_cursors]  WITH CHECK ADD  CONSTRAINT [ck_learning_cursor_seconds] CHECK  (([processed_seconds]>=(0) AND [processed_seconds]<=(14400)))
GO
-- Khối schema 50: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[learning_activity_cursors] CHECK CONSTRAINT [ck_learning_cursor_seconds]
GO
-- Khối schema 51: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[premium_payments]  WITH CHECK ADD CHECK  (([package_type]='ONE_YEAR' OR [package_type]='THREE_MONTHS' OR [package_type]='ONE_MONTH'))
GO
-- Khối schema 52: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[premium_payments]  WITH CHECK ADD CHECK  (([status]='FAILED' OR [status]='PAID' OR [status]='PENDING'))
GO
-- Dữ liệu khởi tạo categories: 4 dòng; giữ ID nội dung, không mang lịch sử người học.
SET IDENTITY_INSERT dbo.[categories] ON;
INSERT dbo.[categories]([id],[created_at],[description],[display_order],[name],[slug],[updated_at]) VALUES
(1,N'2026-10-25T00:08:41.447044+07:00',N'Luyện nghe chép chính tả mỗi ngày, câu ngắn dễ theo.',1,N'Nghe chép chính tả hằng ngày',N'daily-dictation',N'2026-10-25T00:08:41.447044+07:00'),
(2,N'2026-10-25T00:08:41.447044+07:00',N'Hội thoại đời thường: mua sắm, ăn uống, hỏi đường.',2,N'Hội thoại hằng ngày',N'hoi-thoai-hang-ngay',N'2026-10-25T00:08:41.447044+07:00'),
(3,N'2026-10-25T00:08:41.447044+07:00',N'Câu hỏi và câu trả lời thường gặp khi phỏng vấn.',3,N'Phỏng vấn xin việc',N'phong-van-xin-viec',N'2026-10-25T00:08:41.447044+07:00'),
(4,N'2026-10-25T00:08:41.447044+07:00',N'Chủ đề lớp học, học sinh - giáo viên.',4,N'Học tập & trường lớp',N'hoc-tap-truong-lop',N'2026-10-25T00:08:41.447044+07:00');
SET IDENTITY_INSERT dbo.[categories] OFF;
GO
-- Dữ liệu khởi tạo topics: 5 dòng; giữ ID nội dung, không mang lịch sử người học.
SET IDENTITY_INSERT dbo.[topics] ON;
INSERT dbo.[topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) VALUES
(1,N'Du lịch',N'Travel',N'du-lich-8eae3849c75540bcaa800e1fb5cd44a0',N'Sân bay, khách sạn và những chuyến đi.',1,4,N'2026-11-18T19:02:45.310073Z'),
(2,N'Đời sống',N'Daily Life',N'doi-song',N'Các tình huống giao tiếp hằng ngày: quán cà phê, mua sắm, sinh hoạt.',1,1,N'2026-11-26T13:46:10.120044+07:00'),
(3,N'Công việc',N'Work & Career',N'cong-viec',N'Phỏng vấn xin việc, họp nhóm, thuyết trình và cân bằng công việc.',1,1,N'2026-11-26T13:46:10.120601+07:00'),
(4,N'Sức khỏe',N'Health',N'suc-khoe',N'Khám bệnh, hiệu thuốc, lối sống lành mạnh và thể chất.',1,1,N'2026-11-26T13:46:10.120601+07:00'),
(5,N'Công nghệ & Xã hội',N'Technology & Society',N'cong-nghe',N'Trí tuệ nhân tạo, làm việc số và các thảo luận chuyên sâu.',1,1,N'2026-11-26T13:46:10.120601+07:00');
SET IDENTITY_INSERT dbo.[topics] OFF;
GO
-- Dữ liệu khởi tạo topic_revision: 1 dòng; giữ ID nội dung, không mang lịch sử người học.
INSERT dbo.[topic_revision]([id],[revision]) VALUES
(1,5);
GO
-- Xác minh số bảng, cột và mọi số dòng ngay trong transaction; sai thì không COMMIT.
IF (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0)<>10 THROW 51085,N'Số bảng khởi tạo không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[categories])<>4 THROW 51085,N'Số dòng categories không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[learning_active_sessions])<>0 THROW 51085,N'Số dòng learning_active_sessions không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[learning_activity_cursors])<>0 THROW 51085,N'Số dòng learning_activity_cursors không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[learning_activity_windows])<>0 THROW 51085,N'Số dòng learning_activity_windows không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[premium_payments])<>0 THROW 51085,N'Số dòng premium_payments không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[topic_audit])<>0 THROW 51085,N'Số dòng topic_audit không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[topic_revision])<>1 THROW 51085,N'Số dòng topic_revision không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[topics])<>5 THROW 51085,N'Số dòng topics không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[user_daily_activities])<>0 THROW 51085,N'Số dòng user_daily_activities không khớp.',1;
UPDATE dbo.bootstrap_installation SET status=N'READY' WHERE package_id=N'tnenglish-clean-2026-11-28-v1';
COMMIT TRANSACTION;
-- Trả biên nhận để người cài biết chính xác DB đã hoàn tất.
SELECT DB_NAME() AS database_name,package_id,source_database,status,installed_at FROM dbo.bootstrap_installation;
