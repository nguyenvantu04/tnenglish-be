/* 226 - Hậu kiểm CHỈ ĐỌC sau triển khai214, không dùng verifier seed-count222 trên DB đang dùng.
Không đọc nội dung tài khoản/AI, không sửa usage/expiry/payment.
Rollback: không cần cho script chỉ đọc; rollback chính sách dùng223 với phê duyệt riêng. */
:on error exit
SET NOCOUNT ON;
USE [tnenglish];
GO
-- Đối chiếu đúng năm mức Premium và revision; Free vẫn kế thừa revision0 như preflight213.
IF (SELECT COUNT(*) FROM dbo.ai_allowance_policies p JOIN
 (VALUES('speaking.practice',3600),('writing.grading',15),('reading.explanation',90),('vocabulary.context-reading',15),('vocabulary.word-lookup',60)) t(feature,daily_limit)
 ON t.feature=p.feature WHERE p.[plan]='PREMIUM' AND p.daily_limit=t.daily_limit AND p.revision=1)<>5
 THROW 51226,N'Hạn mức Premium/revision không đúng.',1;
IF (SELECT COUNT(*) FROM dbo.ai_allowance_policies WHERE [plan]='FREE' AND daily_limit IS NULL AND revision=0)<>5
 THROW 51226,N'Chính sách Free lệch pre-image.',1;
IF (SELECT COUNT(*) FROM dbo.ai_allowance_audit WHERE actor=N'migration:214' AND action='POLICY' AND [plan]='PREMIUM' AND before_value=N'INHERIT')<>5
 THROW 51226,N'Audit migration214 thiếu/lặp.',1;
-- Cấu hình sản phẩm và tổng ledger, không định danh hoặc nội dung cá nhân.
SELECT p.feature,p.[plan],p.daily_limit,p.revision,b.daily_limit AS runtime_baseline
 FROM dbo.ai_allowance_policies p LEFT JOIN dbo.ai_allowance_baselines b ON p.feature=b.feature ORDER BY p.feature,p.[plan];
SELECT COUNT_BIG(*) AS adjustment_count FROM dbo.ai_allowance_adjustments;
SELECT COUNT_BIG(*) AS payment_count FROM dbo.premium_payments;
SELECT COUNT_BIG(*) AS speaking_operations FROM tnenglish_speaking.dbo.speaking_reservations;
SELECT COUNT_BIG(*) AS writing_operations FROM tnenglish_literacy.writing.writing_evaluations;
SELECT COUNT_BIG(*) AS reading_operations FROM tnenglish_literacy.reading.reading_ai_usage;
SELECT COUNT_BIG(*) AS context_operations FROM tnenglish_vocabulary.dbo.vocabulary_context_reading;
SELECT COUNT_BIG(*) AS lookup_operations FROM tnenglish_vocabulary.dbo.word_lookup_usage;
GO
