-- 145: Bổ sung tiền kiểm drain Reading trước restart rollout hạn mức; chỉ đọc số lượng, không lấy nội dung.
USE tnenglish_reading;
SET NOCOUNT ON;
-- Không dừng service nếu còn lease giải thích AI đang chờ; bao gồm cả lease hết hạn để yêu cầu xem xét thủ công.
SELECT COUNT_BIG(*) AS reading_active_explanations FROM dbo.reading_ai_explanations WHERE state='PENDING';
-- Xác minh không có dữ liệu bị thay đổi bởi script này; thời gian UTC giúp đối chiếu receipt rollout.
SELECT SYSUTCDATETIME() AS inspected_at_utc;
-- Rollback: không cần, vì chỉ có SELECT và không thay schema hoặc dữ liệu.
