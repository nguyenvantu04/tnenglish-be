-- ====================================================================================================
-- DATABASE CHANGELOG: 006_add_assisted_flag_to_dictation_results.sql
-- Dự án: TnEnglish (English Learning Platform)
-- Database: Microsoft SQL Server (tnenglish)
-- Mục đích: Thêm cột `assisted` vào bảng dictation_results để ghi nhận người học có
--          dùng gợi ý (chữ cái đầu / lộ từ / hiện cả câu) khi làm bài chép chính tả hay không.
-- Bối cảnh: Trước đây, giao diện có nút "Hiện tất cả" điền thẳng đáp án vào ô nhập.
--          Người học bấm Enter là đạt 100% và câu đó được mở khoá transcript VĨNH VIỄN
--          mà thực tế chưa nghe/chép được từ nào. Cột assisted cho phép backend
--          chỉ mở khoá transcript khi điểm tuyệt đối VÀ không dùng gợi ý.
--          Đồng thời cột này là chỉ số đo lường "tỉ lệ học có trợ giúp" cho báo cáo admin.
-- Ngày thực hiện: 2026-10-21
-- ====================================================================================================

USE tnenglish;
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 1: KIỂM TRA BẢNG TỒN TẠI
-- Script phải an toàn khi chạy nhiều lần (idempotent) và không được làm hỏng dữ liệu đang có.
-- ----------------------------------------------------------------------------------------------------
IF OBJECT_ID('dbo.dictation_results', 'U') IS NULL
BEGIN
    PRINT N'[LỖI] Bảng dbo.dictation_results không tồn tại. Vui lòng chạy ứng dụng để Hibernate sinh bảng trước.';
    RETURN;
END
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 2: THÊM CỘT `assisted`
-- BIT NOT NULL DEFAULT 0: mọi bản ghi cũ được coi là "không dùng gợi ý" (giá trị 0).
-- Đây là hành vi an toàn vì câu cũ đã được mở khoá transcript vẫn giữ nguyên trạng thái mở khoá
-- (điều kiện mở khoá chỉ được áp dụng cho các lần nộp SAU khi script này chạy).
-- ----------------------------------------------------------------------------------------------------
IF COL_LENGTH('dbo.dictation_results', 'assisted') IS NULL
BEGIN
    PRINT N'[THÊM CỘT] Thêm cột assisted (BIT NOT NULL DEFAULT 0) vào bảng dbo.dictation_results';

    BEGIN TRANSACTION;

    ALTER TABLE dbo.dictation_results
        ADD assisted BIT NOT NULL CONSTRAINT DF_dictation_results_assisted DEFAULT 0;

    COMMIT TRANSACTION;

    PRINT N'[OK] Đã thêm cột assisted vào bảng dbo.dictation_results.';
END
ELSE
BEGIN
    PRINT N'[BỎ QUA] Cột assisted đã tồn tại trên bảng dbo.dictation_results.';
END
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 3: SCRIPT XÁC MINH (VERIFICATION QUERIES)
-- Chạy các câu lệnh SELECT dưới đây sau khi thực thi để kiểm tra cấu trúc và dữ liệu.
-- ----------------------------------------------------------------------------------------------------

-- 3.1. Kiểm tra cột assisted đã tồn tại đúng kiểu dữ liệu và không cho phép NULL.
SELECT
    c.name                AS column_name,
    t.name                AS data_type,
    c.is_nullable         AS is_nullable,
    c.max_length          AS max_length,
    dc.definition         AS default_definition
FROM sys.columns c
         JOIN sys.types t ON t.user_type_id = c.user_type_id
         LEFT JOIN sys.default_constraints dc ON dc.parent_object_id = c.object_id
    AND dc.parent_column_id = c.column_id
WHERE c.object_id = OBJECT_ID('dbo.dictation_results')
  AND c.name = 'assisted';

-- 3.2. Thống kê nhanh: bao nhiêu lượt nộp có/không dùng gợi ý.
SELECT
    assisted,
    COUNT(*) AS total_attempts,
    ROUND(AVG(accuracy), 2) AS avg_accuracy
FROM dbo.dictation_results
GROUP BY assisted;

-- 3.3. Các lượt nộp đạt 100% nhưng CÓ dùng gợi ý (không được mở khoá transcript).
SELECT COUNT(*) AS assisted_perfect_attempts
FROM dbo.dictation_results
WHERE accuracy >= 100 AND assisted = 1;

-- 3.4. Tổng số bản ghi hiện có trong bảng (đối chiếu không mất dữ liệu).
SELECT COUNT(*) AS total_rows FROM dbo.dictation_results;
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 4: KỊCH BẢN ROLLBACK
-- Chạy khối dưới đây (bằng tay) nếu cần hoàn tác thay đổi.
-- Lưu ý: rollback sẽ XÓA vĩnh viễn thông tin "đã dùng gợi ý" của mọi lượt nộp.
-- ----------------------------------------------------------------------------------------------------
-- BEGIN TRANSACTION;
--
-- IF COL_LENGTH('dbo.dictation_results', 'assisted') IS NOT NULL
-- BEGIN
--     -- Xóa ràng buộc mặc định trước (nếu còn) rồi mới xóa cột.
--     IF EXISTS (SELECT 1
--                FROM sys.default_constraints
--                WHERE name = 'DF_dictation_results_assisted')
--     BEGIN
--         ALTER TABLE dbo.dictation_results DROP CONSTRAINT DF_dictation_results_assisted;
--     END
--
--     ALTER TABLE dbo.dictation_results DROP COLUMN assisted;
--     PRINT N'[ROLLBACK] Đã xóa cột assisted khỏi bảng dbo.dictation_results.';
-- END
--
-- COMMIT TRANSACTION;
