-- Xác minh chỉ đọc SQL058 trên đúng CSDL phát triển, không thay đổi schema/dữ liệu.
SET NOCOUNT ON;
USE tnenglish_speaking;
IF CONVERT(nvarchar(128), SERVERPROPERTY('MachineName')) <> N'MyPC_Tu'
    THROW 51058, N'Chỉ cho phép xác minh trên MyPC_Tu.', 1;
-- Xác minh backup COPY_ONLY mới nhất của Speaking trước SQL058 và đường dẫn để operator phục hồi.
SELECT TOP (1) bs.backup_start_date,bs.is_copy_only,bs.has_backup_checksums,bmf.physical_device_name
FROM msdb.dbo.backupset bs JOIN msdb.dbo.backupmediafamily bmf ON bmf.media_set_id=bs.media_set_id
WHERE bs.database_name=N'tnenglish_speaking' AND bmf.physical_device_name LIKE N'%pre058%'
ORDER BY bs.backup_start_date DESC;
-- Xác minh cột mới và nullability của binding Free Talk.
SELECT OBJECT_NAME(object_id) AS table_name,name,is_nullable
FROM sys.columns WHERE (object_id=OBJECT_ID(N'dbo.speaking_sessions') AND name IN
(N'lesson_mode',N'scenario_id',N'scenario_version',N'current_question_id',N'voice_name',N'purged_at'))
OR (object_id IN (OBJECT_ID(N'dbo.speaking_scenarios'),OBJECT_ID(N'dbo.speaking_scenario_versions')) AND name=N'lesson_mode');
-- Xác minh constraint đang bật/trusted cho các bảng SQL058, không đọc transcript.
SELECT OBJECT_NAME(parent_object_id) AS table_name,name,is_disabled,is_not_trusted
FROM sys.check_constraints WHERE parent_object_id IN (OBJECT_ID(N'dbo.speaking_sessions'),
OBJECT_ID(N'dbo.speaking_usage_logs'),OBJECT_ID(N'dbo.speaking_runtime_settings'),
OBJECT_ID(N'dbo.speaking_scenarios'),OBJECT_ID(N'dbo.speaking_scenario_versions'));
-- Xác minh singleton và cờ mở rộng vẫn tắt mặc định; không có secrets trong bảng.
SELECT id,topic_speaking_enabled,free_talk_enabled,numeric_rubric_enabled,live_objective_eval_enabled,row_version
FROM dbo.speaking_runtime_settings;
-- Kiểm tra dữ liệu tuân thủ constraint, tuyệt đối không sửa tự động.
DBCC CHECKCONSTRAINTS(N'dbo.speaking_sessions') WITH ALL_CONSTRAINTS;
DBCC CHECKCONSTRAINTS(N'dbo.speaking_usage_logs') WITH ALL_CONSTRAINTS;
DBCC CHECKCONSTRAINTS(N'dbo.speaking_runtime_settings') WITH ALL_CONSTRAINTS;
-- Rollback: không cần, script này chỉ đọc. Nếu phát hiện sai lệch thì dừng triển khai, không sửa migration đã áp dụng.
