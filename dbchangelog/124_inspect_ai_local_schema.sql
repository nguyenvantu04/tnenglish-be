-- 124: Chỉ đọc metadata local để xác minh tên bảng/cột trước tiền kiểm nâng cấp AI.
-- Không thay schema/dữ liệu; không đọc credentials, nội dung người học hoặc payload công việc.
-- Rollback: không cần vì toàn bộ câu lệnh chỉ SELECT.
USE [master];
GO
-- Xác minh các database thuộc phạm vi triển khai có tồn tại và đang online.
SELECT name,state_desc FROM sys.databases WHERE name IN
(N'tnenglish',N'tnenglish_speaking',N'tnenglish_writing',N'tnenglish_vocabulary',N'tnenglish_dictation',N'tnenglish_shadowing');
GO
USE [tnenglish];
GO
-- Kiểm tra registry và cột mới mà không đọc ciphertext.
SELECT t.name AS table_name,c.name AS column_name,TYPE_NAME(c.user_type_id) AS data_type
FROM sys.tables t JOIN sys.columns c ON c.object_id=t.object_id
WHERE t.name IN ('ai_connection_versions','ai_task_bindings','ai_runtime_heartbeats','ai_call_events')
ORDER BY t.name,c.column_id;
GO
USE [tnenglish_speaking];
GO
-- Kiểm tra bảng phiên và hàng đợi của Speaking; chỉ metadata, không transcript.
SELECT t.name AS table_name,c.name AS column_name FROM sys.tables t JOIN sys.columns c ON c.object_id=t.object_id
WHERE t.name IN ('speaking_sessions','speaking_outbox','speaking_reports') ORDER BY t.name,c.column_id;
GO
USE [tnenglish_writing];
GO
-- Xác minh các bảng job/evaluation của Writing, không lấy bài viết.
SELECT t.name AS table_name,c.name AS column_name FROM sys.tables t JOIN sys.columns c ON c.object_id=t.object_id
WHERE t.name LIKE '%evaluation%' OR t.name LIKE '%outbox%' OR t.name LIKE '%job%' ORDER BY t.name,c.column_id;
GO
USE [tnenglish_vocabulary];
GO
-- Xác minh tên bảng Context Reading và cột trạng thái/job, không lấy đoạn đọc hoặc từ đã lưu.
SELECT t.name AS table_name,c.name AS column_name FROM sys.tables t JOIN sys.columns c ON c.object_id=t.object_id
WHERE t.name LIKE '%context%' OR t.name LIKE '%job%' ORDER BY t.name,c.column_id;
GO
USE [tnenglish_dictation];
GO
-- Xác minh cột trạng thái của bảng học liệu Chính tả.
SELECT t.name AS table_name,c.name AS column_name FROM sys.tables t JOIN sys.columns c ON c.object_id=t.object_id
WHERE t.name IN ('dictation_lessons') ORDER BY t.name,c.column_id;
GO
USE [tnenglish_shadowing];
GO
-- Xác minh cột trạng thái của bảng học liệu Shadowing.
SELECT t.name AS table_name,c.name AS column_name FROM sys.tables t JOIN sys.columns c ON c.object_id=t.object_id
WHERE t.name IN ('shadowing_lessons') ORDER BY t.name,c.column_id;
GO
