-- Sao lưu pre-image local trước migration Speaking 056 (bảng operation STT).
-- Chỉ dành máy phát triển MyPC_Tu, không dùng cho production.
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
USE master;
GO
-- Chặn chạy nhầm server hoặc database không online.
IF CAST(SERVERPROPERTY(N'ServerName') AS nvarchar(128)) <> N'MyPC_Tu'
    THROW 51057, N'Script chỉ dành SQL Server phát triển MyPC_Tu.', 1;
IF NOT EXISTS (SELECT 1 FROM sys.databases WHERE name=N'tnenglish_speaking' AND state_desc=N'ONLINE')
    THROW 51057, N'Database Speaking chưa online.', 1;
-- Không backup/migrate khi có phiên đang chạy để tránh pre-image lệch với request đang xử lý.
IF EXISTS (SELECT 1 FROM tnenglish_speaking.dbo.speaking_sessions WHERE status IN (N'CREATED',N'READY',N'IN_PROGRESS',N'FINISHING',N'SCORING'))
    THROW 51057, N'Còn phiên Speaking chưa kết thúc; cần review trước.', 1;
-- Ghi nhận trạng thái trước 056; bảng có thể đã tồn tại nếu chạy lại, khi đó backup vẫn hợp lệ.
SELECT OBJECT_ID(N'tnenglish_speaking.dbo.speaking_transcriptions', N'U') AS transcription_table_before;
-- Tên file duy nhất trong thư mục backup do SQL Server quản lý; không INIT/FORMAT ghi đè backup cũ.
DECLARE @directory nvarchar(2048) = CAST(SERVERPROPERTY(N'InstanceDefaultBackupPath') AS nvarchar(2048));
IF @directory IS NULL OR @directory=N'' THROW 51057, N'Chưa xác định được thư mục backup.', 1;
DECLARE @backup nvarchar(4000) = @directory + N'\tnenglish_speaking_pre056_' + CONVERT(nvarchar(8),GETDATE(),112)
    + N'_' + REPLACE(CONVERT(nvarchar(36),NEWID()),N'-',N'') + N'.bak';
-- COPY_ONLY giữ nguyên chuỗi differential; CHECKSUM phát hiện lỗi trang khi sao lưu.
BACKUP DATABASE tnenglish_speaking TO DISK=@backup WITH COPY_ONLY,CHECKSUM,STATS=10;
-- Xác minh file đọc được và checksum hợp lệ; không thay cho restore diễn tập đầy đủ.
RESTORE VERIFYONLY FROM DISK=@backup WITH CHECKSUM;
SELECT @backup AS verified_backup_path;
-- Số lượng không nhạy cảm để đối chiếu sau migration hoặc khi restore.
SELECT COUNT_BIG(*) AS scenario_count FROM tnenglish_speaking.dbo.speaking_scenarios;
SELECT COUNT_BIG(*) AS version_count FROM tnenglish_speaking.dbo.speaking_scenario_versions;
SELECT COUNT_BIG(*) AS session_count FROM tnenglish_speaking.dbo.speaking_sessions;
GO
-- ROLLBACK: script chỉ tạo file backup, không đổi schema/dữ liệu nghiệp vụ nên không cần rollback.
-- Hoàn tác 056: ưu tiên rollback app và giữ bảng additive (xem 056). Restore file này làm mất dữ liệu phát sinh sau backup:
-- phải sao lưu DB hiện tại, duyệt phạm vi mất dữ liệu, kiểm tra RESTORE FILELISTONLY rồi restore có chủ đích; không tự WITH REPLACE.
-- Sau restore: đối chiếu số lượng ở trên, OBJECT_ID bảng speaking_transcriptions và DBCC CHECKDB.
