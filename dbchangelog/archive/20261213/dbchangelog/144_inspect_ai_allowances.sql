-- 144: Xác minh local chỉ đọc sau rollout hạn mức AI; không lấy secret hoặc nội dung người học.
-- Rollback: không cần vì script chỉ SELECT, không thay dữ liệu/schema.
USE tnenglish;
SET NOCOUNT ON;
-- Kiểm tra số policy và mức kế thừa; không tự sửa policy khi chạy lại.
SELECT COUNT_BIG(*) AS policy_count,SUM(CASE WHEN daily_limit IS NULL THEN 1 ELSE 0 END) AS inherited_count FROM dbo.ai_allowance_policies;
-- Xác minh baseline thực tế module báo về, không giả số mặc định.
SELECT feature,daily_limit,observed_at FROM dbo.ai_allowance_baselines ORDER BY feature;
-- Kiểm tra chưa phát sinh điều chỉnh hoặc audit ngoài ý muốn trong quá trình triển khai.
SELECT (SELECT COUNT_BIG(*) FROM dbo.ai_allowance_adjustments) AS adjustment_count,(SELECT COUNT_BIG(*) FROM dbo.ai_allowance_audit) AS audit_count;
-- Xác minh truy vấn nguồn hiện có biên dịch và tài khoản SQL có quyền đọc liên CSDL.
SELECT TOP(0) user_id,period_key,state,reserved_seconds,settled_seconds FROM tnenglish_speaking.dbo.speaking_reservations;
SELECT TOP(0) user_id,quota_date,is_retry FROM tnenglish_writing.dbo.writing_evaluations;
SELECT TOP(0) user_id,created_at FROM tnenglish_reading.dbo.reading_ai_usage;
SELECT TOP(0) owner_id,created_at FROM tnenglish_vocabulary.dbo.vocabulary_context_reading;
-- Kiểm tra constraint còn được tin cậy sau migration.
SELECT name,is_disabled,is_not_trusted FROM sys.check_constraints WHERE parent_object_id IN(OBJECT_ID('dbo.ai_allowance_policies'),OBJECT_ID('dbo.ai_allowance_baselines'),OBJECT_ID('dbo.ai_allowance_adjustments'));
