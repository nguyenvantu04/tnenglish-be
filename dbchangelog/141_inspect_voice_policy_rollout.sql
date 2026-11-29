-- 141: Chỉ đọc để xác minh rollout giọng local; không lấy credential hoặc nội dung audio.
USE [tnenglish];
GO
SET NOCOUNT ON;
-- Kiểm tra cấu trúc và collation Voice ID theo hợp đồng case-sensitive của provider.
SELECT name FROM sys.tables WHERE name IN ('ai_voice_policies','ai_voice_samples','ai_voice_policy_audit');
SELECT name,collation_name FROM sys.columns WHERE object_id=OBJECT_ID(N'dbo.ai_voice_samples') AND name=N'voice_id';
-- Khi chưa admin lưu/tạo mẫu, cả ba bảng phải rỗng để giữ hành vi legacy.
SELECT COUNT(*) AS policy_count FROM dbo.ai_voice_policies;
SELECT COUNT(*) AS sample_count FROM dbo.ai_voice_samples;
SELECT COUNT(*) AS voice_audit_count FROM dbo.ai_voice_policy_audit;
-- Đối chiếu kết nối và binding; không SELECT khóa mã hóa hoặc thông tin endpoint.
SELECT COUNT(*) AS connection_count FROM dbo.ai_connection_versions;
SELECT task,connection_id,revision FROM dbo.ai_task_bindings ORDER BY task;
-- Xác minh không có phiên Speaking đang sử dụng trước restart; không tự hủy phiên.
IF OBJECT_ID(N'tnenglish_speaking.dbo.speaking_sessions',N'U') IS NOT NULL
 EXEC(N'SELECT status,COUNT(*) AS active_sessions FROM tnenglish_speaking.dbo.speaking_sessions WHERE deleted_at IS NULL AND status IN (''READY'',''ACTIVE'',''PAUSED'',''RECONNECTING'') GROUP BY status');
-- Rollback: script chỉ đọc; không có thay đổi cần hoàn tác.
