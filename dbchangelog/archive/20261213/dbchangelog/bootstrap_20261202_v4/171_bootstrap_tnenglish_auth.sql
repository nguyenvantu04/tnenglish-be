/* 171 - Bootstrap sạch tnenglish_auth, gói tnenglish-clean-20261202_v4.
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
IF DB_ID(N'tnenglish_auth') IS NULL EXEC(N'CREATE DATABASE [tnenglish_auth] COLLATE SQL_Latin1_General_CP1_CI_AS');
GO
USE [tnenglish_auth];
GO
-- Guard fail-closed: chỉ cho DB rỗng, hoặc bỏ qua DB READY đúng gói.
IF OBJECT_ID(N'dbo.bootstrap_installation',N'U') IS NOT NULL
BEGIN
 DECLARE @ready bit=0;
 EXEC sys.sp_executesql N'SELECT @r=1 FROM dbo.bootstrap_installation WHERE package_id=N''tnenglish-clean-20261202_v4'' AND status=N''READY''',N'@r bit OUTPUT',@r=@ready OUTPUT;
 IF @ready<>1 THROW 51148,N'Marker bootstrap không hợp lệ; không ghi đè.',1;
 PRINT N'BOOTSTRAP_SKIP_READY tnenglish_auth';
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
-- Khối schema 4: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_NULLS ON
GO
-- Khối schema 5: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET QUOTED_IDENTIFIER ON
GO
-- Khối schema 6: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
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
	[display_name] [nvarchar](60) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[welcome_completed] [bit] NOT NULL,
	[security_version] [bigint] NOT NULL,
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
-- Khối schema 7: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
SET ANSI_PADDING ON

GO
-- Khối schema 8: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
CREATE NONCLUSTERED INDEX [IX_refresh_token_user_id] ON [dbo].[refresh_token]
(
	[user_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khối schema 9: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[users] ADD  CONSTRAINT [DF_users_welcome_completed]  DEFAULT ((0)) FOR [welcome_completed]
GO
-- Khối schema 10: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[refresh_token]  WITH CHECK ADD  CONSTRAINT [FK_refresh_token_user] FOREIGN KEY([user_id])
REFERENCES [dbo].[users] ([id])
GO
-- Khối schema 11: cấu trúc/constraint/index hiện tại, không chứa dữ liệu cá nhân.
ALTER TABLE [dbo].[refresh_token] CHECK CONSTRAINT [FK_refresh_token_user]
GO
-- Phiên bản bảo mật mặc định 0; CHECK trusted bảo đảm không có phiên bản âm.
ALTER TABLE dbo.users ADD CONSTRAINT DF_users_security_version DEFAULT (0) FOR security_version;
GO
ALTER TABLE dbo.users WITH CHECK ADD CONSTRAINT CK_users_security_version CHECK (security_version >= 0);
GO
-- Tạm tắt constraint của dbo.refresh_token trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[refresh_token] NOCHECK CONSTRAINT ALL;
GO
-- Tạm tắt constraint của dbo.users trong transaction nạp snapshot; bật WITH CHECK trước COMMIT.
ALTER TABLE dbo.[users] NOCHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.refresh_token trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[refresh_token] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh FK/CHECK dbo.users trên toàn bộ seed; lỗi làm dừng và rollback.
ALTER TABLE dbo.[users] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xác minh đầy đủ số bảng và số dòng trước khi xác nhận READY.
IF (SELECT COUNT_BIG(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation')<>2 THROW 51148,N'Số bảng bootstrap không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[refresh_token])<>0 THROW 51148,N'Số dòng refresh_token không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM dbo.[users])<>0 THROW 51148,N'Số dòng users không khớp.',1;
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) THROW 51148,N'Constraint chưa trusted.',1;
UPDATE dbo.bootstrap_installation SET status=N'READY' WHERE package_id=N'tnenglish-clean-20261202_v4';
COMMIT TRANSACTION;
SELECT DB_NAME() AS database_name,package_id,status FROM dbo.bootstrap_installation;
GO
SET NOEXEC OFF;
GO
