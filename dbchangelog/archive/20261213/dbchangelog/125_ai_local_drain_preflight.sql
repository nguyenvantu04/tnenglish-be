-- 125: Tiền kiểm drain local bổ sung CREATED/READY/SCORING và số liệu dung lượng trước backup.
-- Chỉ đọc tổng hợp; không lấy khóa, nội dung học, ID người học hoặc payload công việc.
-- Không thay schema/dữ liệu. Rollback: không cần vì chỉ SELECT.
USE [master];
GO
-- Đánh giá dung lượng database core; backup phải hoàn thành trước migration 122.
SELECT DB_NAME(database_id) AS database_name,type_desc,SUM(CONVERT(bigint,size))*8/1024 AS size_mb
FROM sys.master_files WHERE database_id=DB_ID(N'tnenglish') GROUP BY database_id,type_desc;
GO
USE [tnenglish_speaking];
GO
-- Đếm cả phiên đang chuẩn bị và phiên đang chấm; không chỉ IN_PROGRESS có deadline tương lai.
SELECT status,COUNT_BIG(*) AS total FROM dbo.speaking_sessions
WHERE deleted_at IS NULL AND status IN ('CREATED','READY','IN_PROGRESS','FINISHING','SCORING') GROUP BY status;
-- Hàng đợi phải rỗng trước restart Speaking; dữ liệu dead/done không được sửa.
SELECT COUNT_BIG(*) AS speaking_active_jobs FROM dbo.speaking_outbox WHERE status IN ('PENDING','CLAIMED','PUBLISHED','PROCESSING');
GO
USE [tnenglish_writing];
GO
-- Không restart khi Writing có job đã nhận hoặc đang chạy.
SELECT COUNT_BIG(*) AS writing_active_jobs FROM dbo.writing_evaluations WHERE state IN ('QUEUED','RUNNING');
GO
USE [tnenglish_vocabulary];
GO
-- Không restart Vocabulary khi bài đọc ngữ cảnh đang tạo.
SELECT COUNT_BIG(*) AS vocabulary_active_jobs FROM dbo.vocabulary_context_reading WHERE status IN ('QUEUED','RUNNING');
GO
USE [tnenglish_dictation];
GO
-- Giữ nguyên job học liệu Chính tả, chỉ đếm để quyết định drain.
SELECT COUNT_BIG(*) AS dictation_active_imports FROM dbo.dictation_lessons WHERE status='PROCESSING';
GO
USE [tnenglish_shadowing];
GO
-- Giữ nguyên job học liệu Shadowing, chỉ đếm để quyết định drain.
SELECT COUNT_BIG(*) AS shadowing_active_imports FROM dbo.shadowing_lessons WHERE status='PROCESSING';
GO
