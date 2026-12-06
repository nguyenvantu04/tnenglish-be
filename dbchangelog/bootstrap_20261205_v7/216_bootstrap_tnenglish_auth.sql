/* 216 - Bootstrap sạch tnenglish_auth, gói tnenglish-clean-20261205_v7.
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
IF DB_ID(N'tnenglish_auth') IS NULL EXEC(N'CREATE DATABASE [tnenglish_auth] COLLATE SQL_Latin1_General_CP1_CI_AS');
GO
USE [tnenglish_auth];
GO
-- Fail closed khi có schema/dữ liệu hoặc marker không thuộc gói này.
IF OBJECT_ID(N'dbo.bootstrap_installation',N'U') IS NOT NULL
BEGIN
 DECLARE @ready bit=0;
 EXEC sys.sp_executesql N'SELECT @r=1 FROM dbo.bootstrap_installation WHERE package_id=N''tnenglish-clean-20261205_v7'' AND status=N''READY''',N'@r bit OUTPUT',@r=@ready OUTPUT;
 IF @ready<>1 THROW 51185,N'Marker không khớp v7; dùng migration cho DB hiện hữu.',1;
 PRINT N'BOOTSTRAP_SKIP_READY tnenglish_auth';
 SET NOEXEC ON;
END
ELSE IF EXISTS(SELECT 1 FROM sys.tables WHERE is_ms_shipped=0)
 THROW 51185,N'DB có bảng; không ghi đè bằng bootstrap.',1;
GO
BEGIN TRANSACTION;
GO
-- Marker cùng transaction với schema/seed, chỉ READY sau kiểm tra.
CREATE TABLE dbo.bootstrap_installation(package_id nvarchar(100) NOT NULL PRIMARY KEY,status nvarchar(20) NOT NULL CHECK(status IN(N'INSTALLING',N'READY')),installed_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME());
INSERT dbo.bootstrap_installation(package_id,status) VALUES(N'tnenglish-clean-20261205_v7',N'INSTALLING');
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
-- Schema v7 bổ sung; dữ liệu cá nhân/receipt/usage bắt đầu rỗng.
-- Receipt cùng DB/transaction với users, khóa đơn + khóa user ngăn grant lặp khi mất HTTP response.
IF OBJECT_ID(N'dbo.premium_grant_receipts',N'U') IS NULL
 CREATE TABLE dbo.premium_grant_receipts(
  grant_key varchar(100) NOT NULL CONSTRAINT PK_premium_grant_receipts PRIMARY KEY,
  user_id nvarchar(36) NOT NULL,
  package_type varchar(30) NOT NULL,
  granted_at datetime2(7) NOT NULL,
  expires_at datetime2(7) NOT NULL,
  CONSTRAINT CK_premium_grant_receipts_package CHECK(package_type IN('ONE_MONTH','THREE_MONTHS','ONE_YEAR'))
 );

GO
-- Kiểm tra inventory schema nghiệp vụ và trạng thái FK/CHECK/index trước commit.
IF (SELECT COUNT_BIG(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation')<>3
 THROW 51185,N'Số bảng v7 không khớp.',1;
IF (SELECT COUNT_BIG(*) FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id WHERE t.is_ms_shipped=0 AND t.name<>N'bootstrap_installation')<>33
 THROW 51185,N'Số cột v7 không khớp.',1;
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1)
 OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1)
 OR EXISTS(SELECT 1 FROM sys.indexes WHERE is_disabled=1 OR is_hypothetical=1)
 THROW 51185,N'Constraint/index v7 không hợp lệ.',1;
UPDATE dbo.bootstrap_installation SET status=N'READY' WHERE package_id=N'tnenglish-clean-20261205_v7';
COMMIT TRANSACTION;
SELECT DB_NAME() AS database_name,package_id,status FROM dbo.bootstrap_installation;
GO
SET NOEXEC OFF;
GO
