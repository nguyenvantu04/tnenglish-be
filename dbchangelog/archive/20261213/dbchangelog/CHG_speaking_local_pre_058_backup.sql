-- Sao lưu pre-image local trước migration Speaking 058 (hoàn thiện đầy đủ PLAN E1–E7).
-- Chỉ dành máy phát triển MyPC_Tu, không dùng cho production.
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
USE master;
GO
-- Chặn chạy nhầm server hoặc database không online.
IF CAST(SERVERPROPERTY(N'ServerName') AS nvarchar(128)) <> N'MyPC_Tu'
    THROW 51059, N'Script chỉ dành SQL Server phát triển MyPC_Tu.', 1;
IF NOT EXISTS (SELECT 1 FROM sys.databases WHERE name = N'tnenglish_speaking' AND state_desc = N'ONLINE')
    THROW 51059, N'Database Speaking chưa online.', 1;
-- Không backup/migrate khi có phiên đang hoạt động.
IF EXISTS (SELECT 1 FROM tnenglish_speaking.dbo.speaking_sessions WHERE status IN (N'CREATED', N'READY', N'IN_PROGRESS', N'FINISHING', N'SCORING'))
    THROW 51059, N'Còn phiên Speaking chưa kết thúc; cần review trước.', 1;
-- Ghi nhận trạng thái bảng trước 058.
SELECT OBJECT_ID(N'tnenglish_speaking.dbo.speaking_usage_logs', N'U') AS usage_logs_before,
       OBJECT_ID(N'tnenglish_speaking.dbo.speaking_runtime_settings', N'U') AS runtime_settings_before;
-- Tạo bản sao lưu COPY_ONLY + CHECKSUM trong thư mục backup mặc định của SQL Server.
DECLARE @directory nvarchar(2048) = CAST(SERVERPROPERTY(N'InstanceDefaultBackupPath') AS nvarchar(2048));
IF @directory IS NULL OR @directory = N'' THROW 51059, N'Chưa xác định được thư mục backup.', 1;
DECLARE @backup nvarchar(4000) = @directory + N'\tnenglish_speaking_pre058_' + CONVERT(nvarchar(8), GETDATE(), 112)
    + N'_' + REPLACE(CONVERT(nvarchar(36), NEWID()), N'-', N'') + N'.bak';
BACKUP DATABASE tnenglish_speaking TO DISK = @backup WITH COPY_ONLY, CHECKSUM, STATS = 10;
RESTORE VERIFYONLY FROM DISK = @backup WITH CHECKSUM;
SELECT @backup AS verified_backup_path;
SELECT COUNT_BIG(*) AS scenario_count FROM tnenglish_speaking.dbo.speaking_scenarios;
SELECT COUNT_BIG(*) AS version_count FROM tnenglish_speaking.dbo.speaking_scenario_versions;
SELECT COUNT_BIG(*) AS active_session_count FROM tnenglish_speaking.dbo.speaking_sessions WHERE deleted_at IS NULL;
GO
-- ROLLBACK: script chỉ tạo file backup, không đổi schema/dữ liệu nghiệp vụ nên không cần rollback.
