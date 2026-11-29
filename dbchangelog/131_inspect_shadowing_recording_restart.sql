-- Mục đích: kiểm tra CHỈ ĐỌC trước restart Shadowing cho bản sửa nhận recording WebM.
-- Không thay đổi schema/dữ liệu; không cần transaction thay đổi hay rollback.
USE [tnenglish_shadowing];
GO
-- Các bản thu đang chờ/đang chấm phải được giữ nguyên; không tự retry hay xóa job.
SELECT 'catalog_attempts' AS scope, status AS state, COUNT_BIG(*) AS total
FROM dbo.shadowing_attempts WHERE status IN ('PENDING','RUNNING','PROCESSING') GROUP BY status;
-- Import/transcribe cá nhân đang chạy phải hoàn tất trước khi restart.
SELECT 'personal_media' AS scope, state, COUNT_BIG(*) AS total
FROM dbo.personal_media WHERE state IN ('QUEUED','PROCESSING','TRANSCRIBING') GROUP BY state;
-- Hàng đợi scoring cá nhân là DB queue, không nằm trong RabbitMQ.
SELECT 'personal_attempts' AS scope, state, COUNT_BIG(*) AS total
FROM dbo.personal_media_attempts WHERE mode='SHADOWING' AND state IN ('PENDING','RUNNING') GROUP BY state;
-- Xác minh catalog import: chỉ liệt kê trạng thái tổng hợp, không trả transcript hay credential.
IF OBJECT_ID('dbo.shadowing_lessons','U') IS NOT NULL
    SELECT 'catalog_imports' AS scope, status AS state, COUNT_BIG(*) AS total
    FROM dbo.shadowing_lessons WHERE status IN ('QUEUED','PROCESSING','DOWNLOADING','TRANSCRIBING','IMPORTING') GROUP BY status;
-- Verification: các result set trên không có row mới là không còn job hoạt động đã biết.
-- Rollback: không áp dụng; script chỉ SELECT, không ghi dữ liệu.
GO
