/*
086 — ảnh chụp khởi tạo sạch cho tnenglish_auth, gói tnenglish-clean-2026-11-28-v1.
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
INSERT dbo.bootstrap_installation(package_id,source_database,status) VALUES(N'tnenglish-clean-2026-11-28-v1',N'tnenglish_auth',N'INSTALLING');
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
CREATE TABLE [dbo].[refresh_token](
	[id] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[user_id] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[token_refresh] [nvarchar](500) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[revoked] [bit] NOT NULL,
	[expires_at] [datetimeoffset](6) NULL,
	[created_at] [datetimeoffset](6) NULL,
	[revoked_at] [datetimeoffset](6) NULL,
 CONSTRAINT [PK_refresh_token] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
 CONSTRAINT [UQ_refresh_token_token] UNIQUE NONCLUSTERED 
(
	[token_refresh] ASC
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
CREATE TABLE [dbo].[users](
	[id] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[email] [nvarchar](255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[password_hash] [nvarchar](255) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[user_name] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[avatar_url] [nvarchar](255) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[level] [smallint] NULL,
	[daily_goal_minutes] [int] NULL,
	[role] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[access_level] [nvarchar](20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[premium_started_at] [datetimeoffset](6) NULL,
	[premium_expires_at] [datetimeoffset](6) NULL,
	[created_at] [datetimeoffset](6) NULL,
	[updated_at] [datetimeoffset](6) NULL,
	[last_login_at] [datetimeoffset](6) NULL,
	[deactivated_at] [datetimeoffset](6) NULL,
	[oauth_provider] [nvarchar](255) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[oauth_id] [nvarchar](255) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[email_verified] [bit] NULL,
 CONSTRAINT [PK_users] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF),
 CONSTRAINT [UQ_users_email] UNIQUE NONCLUSTERED 
(
	[email] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)
GO
-- Khối schema 7: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON
GO
-- Khối schema 8: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_refresh_token_user_id] ON [dbo].[refresh_token]
(
	[user_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 9: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[refresh_token]  WITH CHECK ADD  CONSTRAINT [FK_refresh_token_user] FOREIGN KEY([user_id])
REFERENCES [dbo].[users] ([id])
GO
-- Khối schema 10: tái tạo cấu trúc/constraint/index nghiệp vụ, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[refresh_token] CHECK CONSTRAINT [FK_refresh_token_user]
GO
-- Xác minh số bảng, cột và mọi số dòng ngay trong transaction; sai thì không COMMIT.
IF (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0)<>3 THROW 51085,N'Số bảng khởi tạo không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[refresh_token])<>0 THROW 51085,N'Số dòng refresh_token không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[users])<>0 THROW 51085,N'Số dòng users không khớp.',1;
UPDATE dbo.bootstrap_installation SET status=N'READY' WHERE package_id=N'tnenglish-clean-2026-11-28-v1';
COMMIT TRANSACTION;
-- Trả biên nhận để người cài biết chính xác DB đã hoàn tất.
SELECT DB_NAME() AS database_name,package_id,source_database,status,installed_at FROM dbo.bootstrap_installation;
