/* 107 — Xác minh chỉ đọc triển khai trợ giảng Reading local.
   Không in khóa provider, tên/email, nội dung câu trả lời hoặc lời giải AI.
   Rollback: không cần vì chỉ SELECT.
*/
SET NOCOUNT ON;
-- Xác nhận bảng mới tồn tại trước khi xem số lượng cache/trạng thái.
IF OBJECT_ID(N'dbo.reading_ai_explanations',N'U') IS NULL OR OBJECT_ID(N'dbo.reading_ai_usage',N'U') IS NULL
    THROW 51003, N'Chưa có bảng trợ giảng Reading; cần migration 104.', 1;
-- Đếm cache/quota để xác minh mở lại giải thích không phát sinh gọi provider mới.
SELECT state,language,COUNT(*) AS explanation_count FROM dbo.reading_ai_explanations GROUP BY state,language;
SELECT COUNT(*) AS provider_reservations FROM dbo.reading_ai_usage;
-- Đếm feedback, không in user ID hay nội dung AI.
SELECT feedback,COUNT(*) AS feedback_count FROM dbo.reading_ai_explanations WHERE feedback IS NOT NULL GROUP BY feedback;
-- Xác minh lượt kết quả đã có vẫn giữ nguyên điểm sau thao tác AI trên trình duyệt.
SELECT id,status,correct_count,total,percentage,attempt_revision FROM dbo.reading_attempts
WHERE id='b5926a86-2489-43ee-9b8b-6700f3f4aa99';
