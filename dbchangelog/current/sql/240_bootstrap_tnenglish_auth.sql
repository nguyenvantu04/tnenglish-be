/* 240 - Bo cai day du catalog hien hanh: tnenglish_auth, tnenglish-clean-20261213_v9.
Muc dich: cai DB moi/rong; khong nang cap, ghi de hoac reset DB dang dung.
Khong BREAKING voi DB cu vi guard tu choi truoc khi ghi.
Rollback: loi tu rollback transaction cua DB nay; DB rong co the con.
Neu can huy cai dat: operator kiem tra marker va ten DB, backup du lieu moi, xu ly thu cong.
Khong tu DROP DB va khong dung snapshot de rollback DB da su dung. */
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
-- Tao DB moi neu chua co, giu collation nguon; khong sua DB da co.
IF DB_ID(N'tnenglish_auth') IS NULL EXEC(N'CREATE DATABASE [tnenglish_auth] COLLATE SQL_Latin1_General_CP1_CI_AS');
GO
USE [tnenglish_auth];
GO
-- Chi chap nhan DB rong hoac bo qua READY dung goi; khong ghi de du lieu.
IF OBJECT_ID(N'dbo.bootstrap_installation',N'U') IS NOT NULL
BEGIN
 DECLARE @ready bit=0;
 EXEC sys.sp_executesql N'SELECT @r=1 FROM dbo.bootstrap_installation WHERE package_id=N''tnenglish-clean-20261213_v9'' AND status=N''READY''',N'@r bit OUTPUT',@r=@ready OUTPUT;
 IF @ready<>1 THROW 51239,N'Marker khac goi; can migration, khong ghi de.',1;
 PRINT N'BOOTSTRAP_SKIP_READY tnenglish_auth';
 SET NOEXEC ON;
END
ELSE IF EXISTS(SELECT 1 FROM sys.objects WHERE is_ms_shipped=0 AND type NOT IN ('S','IT')) THROW 51239,N'DB da co doi tuong; khong ghi de.',1;
GO
BEGIN TRANSACTION;
GO
-- Marker nam trong cung transaction voi schema va seed.
CREATE TABLE dbo.bootstrap_installation(package_id nvarchar(100) NOT NULL PRIMARY KEY,status nvarchar(20) NOT NULL CHECK(status IN(N'INSTALLING',N'READY')),installed_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME());
INSERT dbo.bootstrap_installation(package_id,status) VALUES(N'tnenglish-clean-20261213_v9',N'INSTALLING');
GO
-- Khoi schema 1: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 2: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 3: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 4: bang, cot, constraint va index hien hanh.
CREATE TABLE [dbo].[premium_grant_receipts](
	[grant_key] [varchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[user_id] [nvarchar](36) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[package_type] [varchar](30) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[granted_at] [datetime2](7) NOT NULL,
	[expires_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_premium_grant_receipts] PRIMARY KEY CLUSTERED 
(
	[grant_key] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
)

GO
-- Khoi schema 5: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON
GO
-- Khoi schema 6: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 7: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 8: bang, cot, constraint va index hien hanh.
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
-- Khoi schema 9: bang, cot, constraint va index hien hanh.
SET ANSI_NULLS ON
GO
-- Khoi schema 10: bang, cot, constraint va index hien hanh.
SET QUOTED_IDENTIFIER ON
GO
-- Khoi schema 11: bang, cot, constraint va index hien hanh.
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
-- Khoi schema 12: bang, cot, constraint va index hien hanh.
SET ANSI_PADDING ON

GO
-- Khoi schema 13: bang, cot, constraint va index hien hanh.
CREATE NONCLUSTERED INDEX [IX_refresh_token_user_id] ON [dbo].[refresh_token]
(
	[user_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF)
GO
-- Khoi schema 14: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[users] ADD  CONSTRAINT [DF_users_welcome_completed]  DEFAULT ((0)) FOR [welcome_completed]
GO
-- Khoi schema 15: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[users] ADD  CONSTRAINT [DF_users_security_version]  DEFAULT ((0)) FOR [security_version]
GO
-- Khoi schema 16: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[refresh_token]  WITH CHECK ADD  CONSTRAINT [FK_refresh_token_user] FOREIGN KEY([user_id])
REFERENCES [dbo].[users] ([id])
GO
-- Khoi schema 17: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[refresh_token] CHECK CONSTRAINT [FK_refresh_token_user]
GO
-- Khoi schema 18: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[premium_grant_receipts]  WITH CHECK ADD  CONSTRAINT [CK_premium_grant_receipts_package] CHECK  (([package_type]='ONE_YEAR' OR [package_type]='THREE_MONTHS' OR [package_type]='ONE_MONTH'))
GO
-- Khoi schema 19: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[premium_grant_receipts] CHECK CONSTRAINT [CK_premium_grant_receipts_package]
GO
-- Khoi schema 20: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[users]  WITH CHECK ADD  CONSTRAINT [CK_users_security_version] CHECK  (([security_version]>=(0)))
GO
-- Khoi schema 21: bang, cot, constraint va index hien hanh.
ALTER TABLE [dbo].[users] CHECK CONSTRAINT [CK_users_security_version]
GO
-- Tam tat FK/CHECK cua dbo.premium_grant_receipts de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[premium_grant_receipts] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.refresh_token de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[refresh_token] NOCHECK CONSTRAINT ALL;
GO
-- Tam tat FK/CHECK cua dbo.users de nap lien ket vong; bat lai truoc COMMIT.
ALTER TABLE [dbo].[users] NOCHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.premium_grant_receipts sau nap du lieu.
ALTER TABLE [dbo].[premium_grant_receipts] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.refresh_token sau nap du lieu.
ALTER TABLE [dbo].[refresh_token] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Xac minh FK/CHECK cua dbo.users sau nap du lieu.
ALTER TABLE [dbo].[users] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Doi chieu so bang va so dong tung bang truoc READY.
IF (SELECT COUNT_BIG(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation')<>3 THROW 51239,N'So bang khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[premium_grant_receipts])<>0 THROW 51239,N'So dong dbo.premium_grant_receipts khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[refresh_token])<>0 THROW 51239,N'So dong dbo.refresh_token khong khop.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[users])<>0 THROW 51239,N'So dong dbo.users khong khop.',1;
-- Tu choi constraint chua trusted; READY chi sau khi tat ca kiem tra thanh cong.
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) THROW 51239,N'Constraint chua trusted.',1;
UPDATE dbo.bootstrap_installation SET status=N'READY' WHERE package_id=N'tnenglish-clean-20261213_v9';
COMMIT TRANSACTION;
-- SELECT xac minh goi da cai.
SELECT DB_NAME() AS database_name,package_id,status FROM dbo.bootstrap_installation;
GO
SET NOEXEC OFF;
GO
