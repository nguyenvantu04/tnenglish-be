-- Sao lưu pre-image local trước chuỗi migration Speaking 052–055.
-- Chỉ dành máy phát triển MyPC_Tu, không dùng cho production.
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
USE master;
GO
-- Chặn chạy nhầm server hoặc database không online.
IF CAST(SERVERPROPERTY(N'ServerName') AS nvarchar(128)) <> N'MyPC_Tu'
    THROW 51056, N'Script chỉ dành SQL Server phát triển MyPC_Tu.', 1;
IF NOT EXISTS (SELECT 1 FROM sys.databases WHERE name=N'tnenglish_speaking' AND state_desc=N'ONLINE')
    THROW 51056, N'Database Speaking chưa online.', 1;
-- Không áp dụng quy trình này khi có phiên đang hoạt động; dừng service trước khi backup/migrate.
IF EXISTS (SELECT 1 FROM tnenglish_speaking.dbo.speaking_sessions WHERE status IN (N'CREATED',N'READY',N'IN_PROGRESS',N'FINISHING',N'SCORING'))
    THROW 51056, N'Còn phiên Speaking chưa kết thúc; cần review trước.', 1;
-- Chọn thư mục backup do SQL Server quản lý; tên duy nhất, không INIT/FORMAT ghi đè backup cũ.
DECLARE @directory nvarchar(2048) = CAST(SERVERPROPERTY(N'InstanceDefaultBackupPath') AS nvarchar(2048));
IF @directory IS NULL OR @directory=N'' THROW 51056, N'Chưa xác định được thư mục backup.', 1;
DECLARE @backup nvarchar(4000) = @directory + N'\tnenglish_speaking_pre052_' + CONVERT(nvarchar(8),GETDATE(),112)
    + N'_' + REPLACE(CONVERT(nvarchar(36),NEWID()),N'-',N'') + N'.bak';
-- COPY_ONLY không thay đổi chuỗi differential backup; CHECKSUM phát hiện lỗi trang khi sao lưu.
BACKUP DATABASE tnenglish_speaking TO DISK=@backup WITH COPY_ONLY,CHECKSUM,STATS=10;
-- Xác minh backup có thể đọc và checksum hợp lệ; không thay cho một lần restore diễn tập đầy đủ.
RESTORE VERIFYONLY FROM DISK=@backup WITH CHECKSUM;
SELECT @backup AS verified_backup_path;
-- Ghi số lượng không nhạy cảm để đối chiếu sau migration hoặc khi restore.
SELECT COUNT_BIG(*) AS scenario_count FROM tnenglish_speaking.dbo.speaking_scenarios;
SELECT COUNT_BIG(*) AS version_count FROM tnenglish_speaking.dbo.speaking_scenario_versions;
SELECT COUNT_BIG(*) AS session_count FROM tnenglish_speaking.dbo.speaking_sessions;
GO
-- ROLLBACK: script backup không thay schema/dữ liệu nghiệp vụ, không cần rollback.
-- Khi cần hoàn tác migration: dừng Java/worker, giữ bản backup này, ưu tiên rollback app và giữ cột additive.
-- Restore pre-image sẽ làm mất dữ liệu mới sau backup: phải sao lưu DB hiện tại, duyệt riêng phạm vi mất dữ liệu,
-- kiểm tra đúng file qua RESTORE FILELISTONLY rồi thực hiện restore có chủ đích; không tự WITH REPLACE.
-- Sau restore: đối chiếu số lượng bảng ở trên, sys.columns/sys.check_constraints theo từng migration và DBCC CHECKDB.
