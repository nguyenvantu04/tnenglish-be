-- 137: Tiền kiểm local cho triển khai live AI; chỉ đọc trạng thái, không thay dữ liệu/schema.
-- Rollback không cần vì toàn bộ câu lệnh là SELECT.
USE [tnenglish_speaking];
GO
-- Chỉ đọc ID phiên và metadata triển khai để xác định phiên READY có thể chặn restart; không đọc transcript/user ID.
SELECT id,purpose,status,created_at,updated_at,started_at,deadline_at FROM dbo.speaking_sessions
WHERE deleted_at IS NULL AND status IN ('CREATED','READY','IN_PROGRESS','FINISHING','SCORING');
GO
USE [tnenglish_shadowing];
GO
-- Kiểm tra job cá nhân và bản ghi chấm chưa hoàn tất để không khởi chạy worker đè vào tác vụ còn dở.
SELECT state,COUNT_BIG(*) AS total FROM dbo.personal_media WHERE state IN ('QUEUED','PROCESSING','TRANSCRIBING') GROUP BY state;
SELECT state,COUNT_BIG(*) AS total FROM dbo.personal_media_attempts WHERE state IN ('PENDING','RUNNING') GROUP BY state;
GO
USE [tnenglish_writing];
GO
-- Xác minh migration mới, số lượng lượt chấm và job hoạt động, không lấy nội dung bài viết.
SELECT name,TYPE_NAME(user_type_id) AS data_type,is_nullable FROM sys.columns
WHERE object_id=OBJECT_ID(N'dbo.writing_evaluations') AND name=N'ai_connection_id';
SELECT state,COUNT_BIG(*) AS total FROM dbo.writing_evaluations GROUP BY state;
GO
