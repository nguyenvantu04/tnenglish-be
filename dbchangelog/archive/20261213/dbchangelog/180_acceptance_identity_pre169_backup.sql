-- 180 - Sao lưu pre-image CHỈ DB Identity trên instance nghiệm thu tác vụ.
-- Không dùng với production, không dừng/restore/reset DB, không chứa credential.
-- Tệp backup chứa dữ liệu nghiệm thu nhạy cảm, chỉ giữ riêng tư ngoài git.
-- Rollback: backup không đổi dữ liệu nghiệp vụ. Không tự restore khi migration lỗi.
-- Nếu cần restore, operator phải duyệt riêng mục tiêu, backup mới và ứng dụng đang ghi.
:on error exit
USE [master];
SET NOCOUNT ON;

-- Guard định danh instance và DB canonical trước thao tác backup có ghi tệp.
IF CONVERT(nvarchar(128),SERVERPROPERTY('ServerName'))<>N'tnenglish-consolidation-smoke-v3'
 THROW 51180,N'Chỉ cho phép SQL instance nghiệm thu task-owned.',1;
IF DB_ID(N'tnenglish_auth') IS NULL OR COL_LENGTH(N'tnenglish_auth.dbo.users',N'security_version') IS NOT NULL
 THROW 51180,N'Pre-image chỉ hợp lệ trước migration 169.',1;

-- COPY_ONLY không đổi chuỗi backup, CHECKSUM phát hiện lỗi đọc/ghi, không WITH INIT ghi đè.
IF EXISTS(SELECT 1 FROM msdb.dbo.backupmediafamily WHERE physical_device_name=N'/var/opt/mssql/backup/acceptance-auth-pre169.bak')
 THROW 51180,N'Đã có lịch sử backup tại đường dẫn này, từ chối chạy mù.',1;
BACKUP DATABASE [tnenglish_auth]
 TO DISK=N'/var/opt/mssql/backup/acceptance-auth-pre169.bak'
 WITH COPY_ONLY,CHECKSUM,NAME=N'Owned acceptance Identity pre169',STOP_ON_ERROR;

-- Xác minh backup đọc được/đúng checksum, không phải thực thi restore rehearsal.
RESTORE VERIFYONLY FROM DISK=N'/var/opt/mssql/backup/acceptance-auth-pre169.bak' WITH CHECKSUM;
SELECT N'VERIFIED_PRE169_BACKUP_CHECKSUM_ONLY' AS verification;
