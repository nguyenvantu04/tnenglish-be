/* Cho phép bài Dictation chỉ có audio, không bắt buộc URL YouTube.
   Triển khai SQL trước BE. Không xóa hay thay đổi bài YouTube hiện có. */
USE tnenglish_dictation;
SET XACT_ABORT ON;
BEGIN TRAN;
-- Kiểm tra bảng/cột, giữ nguyên độ dài 500 và kiểu NVARCHAR của schema hiện tại.
IF COL_LENGTH('dbo.dictation_lessons','youtube_url') IS NULL
    THROW 50001,N'Thiếu cột youtube_url của Dictation.',1;
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dbo.dictation_lessons')
           AND name='youtube_url' AND is_nullable=0)
    ALTER TABLE dbo.dictation_lessons ALTER COLUMN youtube_url NVARCHAR(500) NULL;
COMMIT;
-- Xác minh nullable và số bài theo nguồn trước/sau triển khai.
SELECT name,is_nullable,max_length FROM sys.columns WHERE object_id=OBJECT_ID('dbo.dictation_lessons') AND name='youtube_url';
SELECT CASE WHEN youtube_url IS NULL THEN N'Audio' ELSE N'YouTube' END AS source,COUNT(*) AS lessons
FROM dbo.dictation_lessons GROUP BY CASE WHEN youtube_url IS NULL THEN N'Audio' ELSE N'YouTube' END;
/* ROLLBACK: dừng tạo bài audio, quay về BE/FE cũ. Nếu có bài chỉ-audio,
   xuất/lưu trữ các bài này trước; không tự xóa hoặc gán URL YouTube giả.
   Chỉ chạy khi không còn hàng có youtube_url NULL:
IF EXISTS (SELECT 1 FROM dbo.dictation_lessons WHERE youtube_url IS NULL)
    THROW 50002,N'Còn bài audio; cần di chuyển dữ liệu trước rollback.',1;
ALTER TABLE dbo.dictation_lessons ALTER COLUMN youtube_url NVARCHAR(500) NOT NULL;
*/
