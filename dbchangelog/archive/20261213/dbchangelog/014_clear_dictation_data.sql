-- ====================================================================================================
-- DATABASE CHANGELOG: 014_clear_dictation_data.sql
-- Dự án: TnEnglish (English Learning Platform)
-- Database: Microsoft SQL Server (tnenglish_dictation)
-- Mục đích: XÓA SẠCH toàn bộ dữ liệu dictation trong database tnenglish_dictation.
-- Bối cảnh: Dữ liệu dictation hiện tại được migrate từ schema cũ (changelog 012 + 013) gồm
--           12 lessons (11/12 status REVOKED — dữ liệu test cũ), 717 sentences, 11 results.
--           Yêu cầu dev: bắt đầu sạch, để dictation-service tự tạo dữ liệu mới từ đầu.
--           GIỮ LẠI database + cấu trúc bảng (service cần DB tồn tại; ddl-auto:update
--           sẽ tự bổ khuyết nếu cần). Chỉ xóa DỮ LIỆU, không drop bảng.
-- Lưu ý: Dữ liệu cũ vẫn còn được giữ an toàn tại tnenglish.dbo.zz_migrated_dictation_*_backup
--        (được 013 tạo) nên hoàn toàn có thể rollback/phục hồi.
-- Ngày thực hiện: 2026-10-25
-- ====================================================================================================

USE tnenglish_dictation;
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 1: XÓA DỮ LIỆU theo đúng thứ tự FK (con trước, cha sau):
--   dictation_results (FK → dictation_sentences) → dictation_sentences (FK → dictation_lessons)
--   → dictation_lessons. Dùng DELETE trong transaction để an toàn.
-- ----------------------------------------------------------------------------------------------------
BEGIN TRANSACTION;

PRINT N'[XOA] Xóa dictation_results...';
DELETE FROM dbo.dictation_results;

PRINT N'[XOA] Xóa dictation_sentences...';
DELETE FROM dbo.dictation_sentences;

PRINT N'[XOA] Xóa dictation_lessons...';
DELETE FROM dbo.dictation_lessons;

COMMIT TRANSACTION;
PRINT N'[XOA XONG] Đã xóa toàn bộ dữ liệu dictation.';
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 2: RESET IDENTITY (cột id BIGINT IDENTITY) để dữ liệu mới bắt đầu lại từ 1.
--   DBCC CHECKIDENT(..., RESEED, 0) → cột identity sẽ gán 1 cho bản ghi kế tiếp.
-- ----------------------------------------------------------------------------------------------------
DBCC CHECKIDENT ('dbo.dictation_lessons', RESEED, 0) WITH NO_INFOMSGS;
DBCC CHECKIDENT ('dbo.dictation_sentences', RESEED, 0) WITH NO_INFOMSGS;
DBCC CHECKIDENT ('dbo.dictation_results', RESEED, 0) WITH NO_INFOMSGS;
PRINT N'[RESET] Đã reset identity cho 3 bảng dictation.';
GO

-- ====================================================================================================
-- BƯỚC 3: SCRIPT XÁC MINH (VERIFICATION QUERIES)
-- ====================================================================================================
-- 3.1. Cả 3 bảng phải rỗng.
SELECT
    (SELECT COUNT(*) FROM dbo.dictation_lessons)  AS lessons,
    (SELECT COUNT(*) FROM dbo.dictation_sentences) AS sentences,
    (SELECT COUNT(*) FROM dbo.dictation_results)  AS results;

-- 3.2. Cấu trúc bảng vẫn nguyên vẹn (3 bảng tồn tại, đủ cột).
SELECT t.name AS bang, COUNT(c.column_id) AS so_cot
FROM sys.tables t
JOIN sys.columns c ON c.object_id = t.object_id
WHERE t.name IN ('dictation_lessons', 'dictation_sentences', 'dictation_results')
GROUP BY t.name ORDER BY t.name;

-- 3.3. Identity đã reset về 0 (bản ghi mới sẽ bắt đầu từ 1).
SELECT name, CAST(seed_value AS INT) AS seed_value
FROM sys.identity_columns
WHERE OBJECT_NAME(object_id) IN ('dictation_lessons', 'dictation_sentences', 'dictation_results');
GO

-- ====================================================================================================
-- BƯỚC 4: KỊCH BẢN ROLLBACK (phục hồi từ backup do changelog 013 để lại trong tnenglish)
-- ⚠ Chỉ chạy khi dictation-service CHƯA tạo dữ liệu mới (nếu đã có dữ liệu mới sẽ xung đột id).
-- ====================================================================================================
-- USE tnenglish_dictation;
-- BEGIN TRANSACTION;
-- IF NOT EXISTS (SELECT 1 FROM dbo.dictation_lessons)
--     AND OBJECT_ID('tnenglish.dbo.zz_migrated_dictation_lessons_backup','U') IS NOT NULL
-- BEGIN
--     SET IDENTITY_INSERT dbo.dictation_lessons ON;
--     INSERT INTO dbo.dictation_lessons (id, title, description, youtube_url, audio_url, thumbnail_url, level, status, category_id, created_by, created_at, updated_at)
--     SELECT id, title, description, youtube_url, audio_url, thumbnail_url, level, status, NULL, created_by, created_at, updated_at
--     FROM tnenglish.dbo.zz_migrated_dictation_lessons_backup;
--     SET IDENTITY_INSERT dbo.dictation_lessons OFF;
-- END
-- IF NOT EXISTS (SELECT 1 FROM dbo.dictation_sentences)
--     AND OBJECT_ID('tnenglish.dbo.zz_migrated_dictation_sentences_backup','U') IS NOT NULL
-- BEGIN
--     SET IDENTITY_INSERT dbo.dictation_sentences ON;
--     INSERT INTO dbo.dictation_sentences (id, lesson_id, order_index, start_time, end_time, audio_url, transcript, word_timings, created_at)
--     SELECT id, lesson_id, order_index, start_time, end_time, audio_url, transcript, NULL, created_at
--     FROM tnenglish.dbo.zz_migrated_dictation_sentences_backup;
--     SET IDENTITY_INSERT dbo.dictation_sentences OFF;
-- END
-- IF NOT EXISTS (SELECT 1 FROM dbo.dictation_results)
--     AND OBJECT_ID('tnenglish.dbo.zz_migrated_dictation_results_backup','U') IS NOT NULL
-- BEGIN
--     SET IDENTITY_INSERT dbo.dictation_results ON;
--     INSERT INTO dbo.dictation_results (id, user_id, sentence_id, user_answer, accuracy, assisted, completed_at)
--     SELECT id, user_id, sentence_id, user_answer, accuracy, 0, completed_at
--     FROM tnenglish.dbo.zz_migrated_dictation_results_backup;
--     SET IDENTITY_INSERT dbo.dictation_results OFF;
-- END
-- COMMIT TRANSACTION;
