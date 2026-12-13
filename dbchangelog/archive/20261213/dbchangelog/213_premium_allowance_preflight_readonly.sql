/* 213 - Tiền kiểm CHỈ ĐỌC trước tăng hạn mức Premium.
Không xuất tài khoản, secret, bài làm hoặc nội dung AI; không đổi Free/usage.
Rollback: không cần, script chỉ SELECT. */
:on error exit
SET NOCOUNT ON;
USE [tnenglish];
GO
-- Xác nhận đúng instance/DB và phiên bản bootstrap, không tự chọn DB sạch thay DB đang dùng.
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) AS instance_name,DB_NAME() AS database_name;
IF OBJECT_ID(N'dbo.ai_allowance_policies',N'U') IS NULL OR OBJECT_ID(N'dbo.ai_allowance_baselines',N'U') IS NULL
 THROW 51213,N'Thiếu bảng chính sách/baseline; không triển khai.',1;
-- Giá trị thực tế của cả hai gói và baseline do module công bố, không suy từ screenshot.
SELECT p.feature,p.[plan],p.daily_limit,p.revision,b.daily_limit AS runtime_baseline,b.observed_at
 FROM dbo.ai_allowance_policies p LEFT JOIN dbo.ai_allowance_baselines b ON b.feature=p.feature ORDER BY p.feature,p.[plan];
-- Chỉ đếm dữ liệu cần bảo toàn; không xuất nội dung hoặc định danh người dùng.
SELECT COUNT_BIG(*) AS adjustment_count FROM dbo.ai_allowance_adjustments;
SELECT COUNT_BIG(*) AS payment_count FROM dbo.premium_payments;
SELECT COUNT_BIG(*) AS speaking_operations FROM tnenglish_speaking.dbo.speaking_reservations;
SELECT COUNT_BIG(*) AS writing_operations FROM tnenglish_literacy.writing.writing_evaluations;
SELECT COUNT_BIG(*) AS reading_operations FROM tnenglish_literacy.reading.reading_ai_usage;
SELECT COUNT_BIG(*) AS context_operations FROM tnenglish_vocabulary.dbo.vocabulary_context_reading;
SELECT COUNT_BIG(*) AS lookup_operations FROM tnenglish_vocabulary.dbo.word_lookup_usage;
GO
