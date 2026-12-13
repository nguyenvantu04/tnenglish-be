/* 106 — Chẩn đoán chỉ đọc cho backup/migration AI Reading local.
   Không in bí mật hoặc nội dung học viên, không thay schema/dữ liệu.
   Rollback: không cần vì chỉ SELECT.
*/
SET NOCOUNT ON;
-- Xác nhận DB/phiên bản máy chủ và thư mục backup SQL Server có cấu hình.
SELECT DB_NAME() AS database_name, CONVERT(nvarchar(100),SERVERPROPERTY('ProductVersion')) AS sql_version,
       CASE WHEN SERVERPROPERTY('InstanceDefaultBackupPath') IS NULL THEN 0 ELSE 1 END AS has_backup_directory;
-- Kiểm tra migration có tạo bảng hay chưa để không suy diễn trạng thái từ exit code.
SELECT name FROM sys.tables WHERE name IN(N'reading_attempt_results',N'reading_ai_explanations',N'reading_ai_usage');
-- Xác minh backup COPY_ONLY gần nhất đã được ghi metadata, không in đường dẫn hoặc connection string.
SELECT TOP(1) backup_finish_date,is_copy_only,has_backup_checksums
FROM msdb.dbo.backupset WHERE database_name=N'tnenglish_reading' AND type='D'
ORDER BY backup_finish_date DESC;
