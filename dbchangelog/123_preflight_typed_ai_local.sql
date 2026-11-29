-- 123: Tiền kiểm local trước nâng cấp registry đa loại; chỉ đọc số lượng, không xuất dữ liệu người học/khóa.
-- Không thay schema/dữ liệu. Rollback: không cần vì chỉ SELECT.
USE [tnenglish];
GO
-- Xác minh bảng điều kiện và số phiên bản/binding hiện có trước migration122.
SELECT name FROM sys.tables WHERE name IN ('ai_connection_versions','ai_task_bindings','ai_registry_mutex','ai_registry_audit','ai_runtime_heartbeats','ai_call_events');
SELECT 'connections' AS metric,COUNT_BIG(*) AS total FROM dbo.ai_connection_versions
UNION ALL SELECT 'bindings',COUNT_BIG(*) FROM dbo.ai_task_bindings
UNION ALL SELECT 'audit',COUNT_BIG(*) FROM dbo.ai_registry_audit;
-- Xác minh các cột đã có hay chưa; dùng metadata nên chạy được trước migration122.
SELECT name FROM sys.columns WHERE object_id=OBJECT_ID(N'dbo.ai_connection_versions') AND name IN ('region','voice','encrypted_secret','agent_name');
-- Đếm job/phiên còn hoạt động để không restart mù giữa chừng.
SELECT 'speaking_live_sessions' AS metric,COUNT_BIG(*) AS total FROM tnenglish_speaking.dbo.speaking_sessions WHERE status IN ('IN_PROGRESS','FINISHING') AND deadline_at>SYSUTCDATETIME()
UNION ALL SELECT 'speaking_jobs',COUNT_BIG(*) FROM tnenglish_speaking.dbo.speaking_outbox WHERE status IN ('PENDING','CLAIMED','PUBLISHED','PROCESSING')
UNION ALL SELECT 'writing_jobs',COUNT_BIG(*) FROM tnenglish_writing.dbo.writing_evaluations WHERE state IN ('QUEUED','RUNNING')
UNION ALL SELECT 'vocabulary_jobs',COUNT_BIG(*) FROM tnenglish_vocabulary.dbo.vocabulary_context_reading WHERE status IN ('QUEUED','RUNNING')
UNION ALL SELECT 'dictation_processing',COUNT_BIG(*) FROM tnenglish_dictation.dbo.dictation_lessons WHERE status='PROCESSING'
UNION ALL SELECT 'shadowing_processing',COUNT_BIG(*) FROM tnenglish_shadowing.dbo.shadowing_lessons WHERE status='PROCESSING';
GO
