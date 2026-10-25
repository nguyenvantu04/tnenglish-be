-- ====================================================================================================
-- DATABASE CHANGELOG: 015_clear_vocabulary_data.sql
-- Dự án: TnEnglish (English Learning Platform)
-- Database: Microsoft SQL Server (tnenglish)
-- Mục đích: XÓA SẠCH toàn bộ dữ liệu từ vựng (vocabulary) trong database tnenglish.
-- Bối cảnh: Dữ liệu từ vựng hiện tại là seed/mock cũ (TOEIC/IELTS/Oxford/test): 4 categories,
--           5 vocabulary_sets, 3 word_sets, 205 vocabularies, 4 vocabulary_set_categories,
--           cùng 22 user_vocabulary_progress (tiến độ học). Yêu cầu dev: bắt đầu sạch,
--           để api-service tạo/seed từ vựng mới từ đầu.
--           GIỮ LẠI database + cấu trúc bảng (ddl-auto:update sẽ tự bổ khuyết nếu cần).
--           Chỉ xóa DỮ LIỆU, không drop bảng.
-- Lưu ý: Dữ liệu cũ có thể khôi phục bằng cách chạy lại các seed script:
--         010_seed_vocabulary_core_topic_sets.sql / 011_seed_vocabulary_core_topic_sets_part2.sql
--         / 012_seed_vocabulary_open_data.sql (xem mục Rollback bên dưới).
-- Ngày thực hiện: 2026-10-25
-- ====================================================================================================

USE tnenglish;
GO

-- ----------------------------------------------------------------------------------------------------
-- BẬT CÁC SET OPTION BẮT BUỘC: bảng user_vocabulary_progress có index/cột yêu cầu
-- QUOTED_IDENTIFIER ON, nếu không DELETE/UPDATE sẽ lỗi Msg 1934.
-- ----------------------------------------------------------------------------------------------------
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 1: XÓA DỮ LIỆU theo đúng thứ tự FK (con trước, cha sau):
--   user_vocabulary_progress (FK → vocabularies)
--   → vocabularies (FK → word_sets)
--   → vocabulary_set_categories (FK → vocabulary_sets, categories)
--   → word_sets (FK → vocabulary_sets)
--   → vocabulary_sets
--   → categories (được vocabulary_set_categories tham chiếu; seed là các chủ đề từ vựng)
--   Dùng DELETE trong transaction để an toàn.
-- ----------------------------------------------------------------------------------------------------
BEGIN TRANSACTION;

PRINT N'[XOA] Xóa user_vocabulary_progress (tiến độ học, FK → vocabularies)...';
DELETE FROM dbo.user_vocabulary_progress;

PRINT N'[XOA] Xóa vocabularies (FK → word_sets)...';
DELETE FROM dbo.vocabularies;

PRINT N'[XOA] Xóa vocabulary_set_categories (FK → vocabulary_sets, categories)...';
DELETE FROM dbo.vocabulary_set_categories;

PRINT N'[XOA] Xóa word_sets (FK → vocabulary_sets)...';
DELETE FROM dbo.word_sets;

PRINT N'[XOA] Xóa vocabulary_sets...';
DELETE FROM dbo.vocabulary_sets;

PRINT N'[XOA] Xóa categories (chủ đề từ vựng)...';
DELETE FROM dbo.categories;

COMMIT TRANSACTION;
PRINT N'[XOA XONG] Đã xóa toàn bộ dữ liệu từ vựng.';
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 2: RESET IDENTITY (chỉ với bảng có cột identity; vocabulary_set_categories là bảng
--   join composite key nên KHÔNG có identity column — bỏ qua).
-- ----------------------------------------------------------------------------------------------------
DBCC CHECKIDENT ('dbo.categories', RESEED, 0) WITH NO_INFOMSGS;
DBCC CHECKIDENT ('dbo.vocabulary_sets', RESEED, 0) WITH NO_INFOMSGS;
DBCC CHECKIDENT ('dbo.word_sets', RESEED, 0) WITH NO_INFOMSGS;
DBCC CHECKIDENT ('dbo.vocabularies', RESEED, 0) WITH NO_INFOMSGS;
DBCC CHECKIDENT ('dbo.user_vocabulary_progress', RESEED, 0) WITH NO_INFOMSGS;
PRINT N'[RESET] Đã reset identity cho các bảng từ vựng (trừ bảng join không có identity).';
GO

-- ====================================================================================================
-- BƯỚC 3: SCRIPT XÁC MINH (VERIFICATION QUERIES)
-- ====================================================================================================
-- 3.1. Các bảng từ vựng phải rỗng.
SELECT
    (SELECT COUNT(*) FROM dbo.categories)                  AS categories,
    (SELECT COUNT(*) FROM dbo.vocabulary_sets)             AS vocabulary_sets,
    (SELECT COUNT(*) FROM dbo.word_sets)                   AS word_sets,
    (SELECT COUNT(*) FROM dbo.vocabularies)                AS vocabularies,
    (SELECT COUNT(*) FROM dbo.vocabulary_set_categories)   AS vocabulary_set_categories,
    (SELECT COUNT(*) FROM dbo.user_vocabulary_progress)    AS user_vocabulary_progress;

-- 3.2. Cấu trúc bảng vẫn nguyên vẹn (đủ số cột).
SELECT t.name AS bang, COUNT(c.column_id) AS so_cot
FROM sys.tables t
JOIN sys.columns c ON c.object_id = t.object_id
WHERE t.name IN ('categories', 'vocabulary_sets', 'word_sets', 'vocabularies', 'vocabulary_set_categories', 'user_vocabulary_progress')
GROUP BY t.name ORDER BY t.name;

-- 3.3. Các bảng khác của api KHÔNG bị ảnh hưởng (premium, hoạt động hằng ngày vẫn còn dữ liệu).
SELECT
    (SELECT COUNT(*) FROM dbo.premium_payments)      AS premium_payments,
    (SELECT COUNT(*) FROM dbo.user_daily_activities) AS user_daily_activities;
GO

-- ====================================================================================================
-- BƯỚC 4: KỊCH BẢN ROLLBACK
--   Dữ liệu từ vựng cũ có thể được khôi phục bằng cách chạy lại các seed script (chạy theo thứ tự):
--     1) 010_seed_vocabulary_core_topic_sets.sql
--     2) 011_seed_vocabulary_core_topic_sets_part2.sql
--     3) 012_seed_vocabulary_open_data.sql
--   Các script này idempotent (kiểm tra tồn tại trước khi insert) nên chạy lại an toàn.
-- ====================================================================================================
