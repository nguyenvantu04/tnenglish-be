-- Sao lưu pre-image local trước migration Speaking 057 (tách mục đích phiên LEARNER / ADMIN_TEST).
-- Chỉ dành máy phát triển MyPC_Tu, không dùng cho production.
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
USE master;
GO
-- Chặn chạy nhầm server hoặc database không online.
IF CAST(SERVERPROPERTY(N'ServerName') AS nvarchar(128)) <> N'MyPC_Tu'
    THROW 51058, N'Script chỉ dành SQL Server phát triển MyPC_Tu.', 1;
IF NOT EXISTS (SELECT 1 FROM sys.databases WHERE name=N'tnenglish_speaking' AND state_desc=N'ONLINE')
    THROW 51058, N'Database Speaking chưa online.', 1;
-- Không backup/migrate khi có phiên đang chạy để tránh pre-image lệch với request đang xử lý.
IF EXISTS (SELECT 1 FROM tnenglish_speaking.dbo.speaking_sessions WHERE status IN (N'CREATED',N'READY',N'IN_PROGRESS',N'FINISHING',N'SCORING'))
    THROW 51058, N'Còn phiên Speaking chưa kết thúc; cần review trước.', 1;
-- Ghi nhận trạng thái cột purpose trước 057.
SELECT COL_LENGTH(N'tnenglish_speaking.dbo.speaking_sessions', N'purpose') AS purpose_col_length_before;
-- Tên file duy nhất trong thư mục backup do SQL Server quản lý; không INIT/FORMAT ghi đè backup cũ.
DECLARE @directory nvarchar(2048) = CAST(SERVERPROPERTY(N'InstanceDefaultBackupPath') AS nvarchar(2048));
IF @directory IS NULL OR @directory=N'' THROW 51058, N'Chưa xác định được thư mục backup.', 1;
DECLARE @backup nvarchar(4000) = @directory + N'\tnenglish_speaking_pre057_' + CONVERT(nvarchar(8),GETDATE(),112)
    + N'_' + REPLACE(CONVERT(nvarchar(36),NEWID()),N'-',N'') + N'.bak';
-- COPY_ONLY giữ nguyên chuỗi differential; CHECKSUM phát hiện lỗi trang khi sao lưu.
BACKUP DATABASE tnenglish_speaking TO DISK=@backup WITH COPY_ONLY,CHECKSUM,STATS=10;
-- Xác minh file đọc được và checksum hợp lệ; không thay cho restore diễn tập đầy đủ.
RESTORE VERIFYONLY FROM DISK=@backup WITH CHECKSUM;
SELECT @backup AS verified_backup_path;
-- Số lượng không nhạy cảm để đối chiếu sau migration hoặc khi restore.
SELECT COUNT_BIG(*) AS scenario_count FROM tnenglish_speaking.dbo.speaking_scenarios;
SELECT COUNT_BIG(*) AS version_count FROM tnenglish_speaking.dbo.speaking_scenario_versions;
SELECT COUNT_BIG(*) AS active_session_count FROM tnenglish_speaking.dbo.speaking_sessions WHERE deleted_at IS NULL;
GO
-- ROLLBACK: script chỉ tạo file backup, không đổi schema/dữ liệu nghiệp vụ nên không cần rollback.
-- Hoàn tác 057: ưu tiên rollback app và giữ cột additive (xem 057). Restore file này làm mất dữ liệu phát sinh sau backup.
