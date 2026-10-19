-- ====================================================================================================
-- DATABASE CHANGELOG: 001_fix_dictation_lessons_titles.sql
-- Dự án: TnEnglish (English Learning Platform)
-- Database: Microsoft SQL Server (tnenglish)
-- Mục đích: Sửa lỗi hiển thị tiêu đề tiếng Việt của các bài nghe Dictation (id 7 đến 13)
-- Nguyên nhân: Công cụ yt-dlp đọc stdout bằng charset mặc định hệ điều hành (Cp1252 trên Windows)
--             làm hỏng các ký tự tiếng Việt có dấu thành ký tự lạ (?) hoặc rơi về fallback 'Untitled'.
-- Ngày thực hiện: 2026-10-18
-- ====================================================================================================

USE tnenglish;
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 1: KIỂM TRA BẢNG TỒN TẠI
-- Đảm bảo bảng dbo.dictation_lessons tồn tại trước khi cập nhật dữ liệu
-- ----------------------------------------------------------------------------------------------------
IF OBJECT_ID('dbo.dictation_lessons', 'U') IS NULL
BEGIN
    PRINT N'[LỖI] Bảng dbo.dictation_lessons không tồn tại. Vui lòng kiểm tra lại CSDL.';
    RETURN;
END
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 2: CẬP NHẬT DỮ LIỆU TIÊU ĐỀ TIẾNG VIỆT CHÍNH XÁC (NVARCHAR UNICODE)
-- Sử dụng tiền tố N'' để SQL Server ghi nhận đúng định dạng chuỗi ký tự Unicode tiếng Việt.
-- ----------------------------------------------------------------------------------------------------

-- Cập nhật tiêu đề cho bài nghe Dictation 1 (id 11: bản nháp cũ, id 12: bản xuất bản)
UPDATE dbo.dictation_lessons
SET    title = N'Daily Dictation 1 - Nghe Chép Chính Tả - LEVEL A1 - Easy Learning English',
       updated_at = SYSUTCDATETIME()
WHERE  id IN (11, 12);
GO

-- Cập nhật tiêu đề cho bài nghe Dictation 2 (id 7: bản nháp cũ, id 13: bản xuất bản)
UPDATE dbo.dictation_lessons
SET    title = N'Daily Dictation 2 - Nghe Chép Chính Tả - LEVEL A1 - Easy Learning English',
       updated_at = SYSUTCDATETIME()
WHERE  id IN (7, 13);
GO

-- Cập nhật tiêu đề cho bài nghe Dictation 4 (id 8)
UPDATE dbo.dictation_lessons
SET    title = N'Daily Dictation 4 - Nghe Chép Chính Tả - LEVEL A1 - Easy Learning English',
       updated_at = SYSUTCDATETIME()
WHERE  id = 8;
GO

-- Cập nhật tiêu đề cho bài nghe Dictation 7 (id 9, 10)
UPDATE dbo.dictation_lessons
SET    title = N'Daily Dictation 7 - Nghe Chép Chính Tả - LEVEL A1 - Easy Learning English',
       updated_at = SYSUTCDATETIME()
WHERE  id IN (9, 10);
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 3: XÁC MINH DỮ LIỆU SAU KHI CẬP NHẬT
-- Kiểm tra lại danh sách tiêu đề của các bài nghe từ id 7 đến 13
-- ----------------------------------------------------------------------------------------------------
PRINT N'[THÔNG BÁO] Kiểm tra dữ liệu tiêu đề sau khi update:';
SELECT id, title, status, updated_at
FROM   dbo.dictation_lessons
WHERE  id BETWEEN 7 AND 13
ORDER  BY id ASC;
GO

-- ----------------------------------------------------------------------------------------------------
-- HƯỚNG DẪN ROLLBACK (KHI CẦN KHÔI PHỤC LẠI NGUYÊN TRẠNG):
-- Nếu cần hoàn tác về tiêu đề cũ, chạy đoạn script sau:
--
-- UPDATE dbo.dictation_lessons
-- SET    title = N'Untitled YouTube Dictation'
-- WHERE  id IN (7, 8, 9, 10, 11);
-- ----------------------------------------------------------------------------------------------------
