-- ====================================================================================================
-- DATABASE CHANGELOG: 013_complete_dictation_service_extraction.sql
-- Dự án: TnEnglish (English Learning Platform)
-- Database: Microsoft SQL Server (tnenglish → tnenglish_dictation)
-- Mục đích: HOÀN TẤT việc tách dictation sang DB riêng mà script 012 bị dừng giữa chừng.
-- Bối cảnh: Script 012_extract_dictation_service.sql đã chạy thành công phần: tạo database
--           tnenglish_dictation, tạo 3 bảng theo schema entity mới, DROP FK trong tnenglish.
--           Nhưng bước COPY dữ liệu thất bại vì bảng nguồn (tnenglish.dbo.dictation_*) là
--           schema CŨ của app trước khi tách service: THIẾU các cột mới
--           `category_id` (dictation_lessons), `word_timings` (dictation_sentences),
--           `assisted` (dictation_results), và có cột `revoked_at` không còn được entity
--           mới dùng nữa (timestamp "thu hồi" của phiên bản cũ, status REVOKED vẫn hợp lệ).
--           Vì vậy bảng cũ chưa được rename và dữ liệu vẫn nằm ở tnenglish.
--           File này copy dữ liệu với ánh xạ cột ĐÚNG (các cột mới để NULL/giá trị mặc định),
--           rồi RENAME bảng cũ thành backup — đồng bộ với cách 011 đã làm cho auth-service.
-- ⚠ BREAKING: RENAME bảng dictation_lessons / dictation_sentences / dictation_results trong tnenglish.
-- Ngày thực hiện: 2026-10-25
-- ====================================================================================================

-- ====================================================================================================
-- BƯỚC 1: COPY DỮ LIỆU dictation_lessons (chỉ khi bên đích còn trống)
--   - category_id: bảng nguồn không có cột này → để NULL (dictation-service tham chiếu thuần
--     categories.id bên api, không FK).
--   - revoked_at (nguồn): cột "thu hồi" của schema cũ, entity mới không map → không copy.
--   - Dùng SET IDENTITY_INSERT để giữ nguyên id (dictation_sentences/result tham chiếu theo id).
-- ====================================================================================================
USE tnenglish_dictation;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.dictation_lessons) AND OBJECT_ID('tnenglish.dbo.dictation_lessons','U') IS NOT NULL
BEGIN
    BEGIN TRANSACTION;
    SET IDENTITY_INSERT dbo.dictation_lessons ON;
    INSERT INTO dbo.dictation_lessons (id, title, description, youtube_url, audio_url, thumbnail_url, level, status, category_id, created_by, created_at, updated_at)
    SELECT id, title, description, youtube_url, audio_url, thumbnail_url, level, status, NULL, created_by, created_at, updated_at
    FROM tnenglish.dbo.dictation_lessons;
    SET IDENTITY_INSERT dbo.dictation_lessons OFF;
    COMMIT TRANSACTION;
    PRINT N'[COPY] Đã copy dictation_lessons sang tnenglish_dictation';
END
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 2: COPY dữ liệu dictation_sentences
--   - word_timings: bảng nguồn không có cột này → để NULL (mốc thời gian từng từ tùy chọn).
-- ====================================================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.dictation_sentences) AND OBJECT_ID('tnenglish.dbo.dictation_sentences','U') IS NOT NULL
BEGIN
    BEGIN TRANSACTION;
    SET IDENTITY_INSERT dbo.dictation_sentences ON;
    INSERT INTO dbo.dictation_sentences (id, lesson_id, order_index, start_time, end_time, audio_url, transcript, word_timings, created_at)
    SELECT id, lesson_id, order_index, start_time, end_time, audio_url, transcript, NULL, created_at
    FROM tnenglish.dbo.dictation_sentences;
    SET IDENTITY_INSERT dbo.dictation_sentences OFF;
    COMMIT TRANSACTION;
    PRINT N'[COPY] Đã copy dictation_sentences sang tnenglish_dictation';
END
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 3: COPY dữ liệu dictation_results
--   - assisted: bảng nguồn không có cột này → mặc định 0 (false: kết quả cũ được coi là
--     làm bài KHÔNG dùng gợi ý).
-- ====================================================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.dictation_results) AND OBJECT_ID('tnenglish.dbo.dictation_results','U') IS NOT NULL
BEGIN
    BEGIN TRANSACTION;
    SET IDENTITY_INSERT dbo.dictation_results ON;
    INSERT INTO dbo.dictation_results (id, user_id, sentence_id, user_answer, accuracy, assisted, completed_at)
    SELECT id, user_id, sentence_id, user_answer, accuracy, 0, completed_at
    FROM tnenglish.dbo.dictation_results;
    SET IDENTITY_INSERT dbo.dictation_results OFF;
    COMMIT TRANSACTION;
    PRINT N'[COPY] Đã copy dictation_results sang tnenglish_dictation';
END
GO

-- ====================================================================================================
-- BƯỚC 4: TRONG tnenglish — RENAME bảng cũ thành backup (chỉ khi số dòng 2 bên khớp)
--   Không DROP vội để rollback an toàn. Các FK tham chiếu dictation_* đã được DROP ở 012,
--   nên rename không làm gãy constraint.
-- ====================================================================================================
USE tnenglish;
GO

DECLARE @srcL BIGINT, @dstL BIGINT;
SELECT @srcL = COUNT(*) FROM dbo.dictation_lessons;
SELECT @dstL = COUNT(*) FROM tnenglish_dictation.dbo.dictation_lessons;
IF @srcL = @dstL AND OBJECT_ID('dbo.dictation_lessons','U') IS NOT NULL
BEGIN
    EXEC sp_rename 'dbo.dictation_lessons', 'zz_migrated_dictation_lessons_backup';
    PRINT N'[RENAME] dictation_lessons → zz_migrated_dictation_lessons_backup';
END
ELSE
BEGIN
    PRINT N'[CANH BAO] dictation_lessons: so dong khong khop (nguon=' + CAST(@srcL AS NVARCHAR(20))
         + ', dich=' + CAST(@dstL AS NVARCHAR(20)) + N') — CHUA rename.';
END
GO

DECLARE @srcS BIGINT, @dstS BIGINT;
SELECT @srcS = COUNT(*) FROM dbo.dictation_sentences;
SELECT @dstS = COUNT(*) FROM tnenglish_dictation.dbo.dictation_sentences;
IF @srcS = @dstS AND OBJECT_ID('dbo.dictation_sentences','U') IS NOT NULL
BEGIN
    EXEC sp_rename 'dbo.dictation_sentences', 'zz_migrated_dictation_sentences_backup';
    PRINT N'[RENAME] dictation_sentences → zz_migrated_dictation_sentences_backup';
END
ELSE
BEGIN
    PRINT N'[CANH BAO] dictation_sentences: so dong khong khop (nguon=' + CAST(@srcS AS NVARCHAR(20))
         + ', dich=' + CAST(@dstS AS NVARCHAR(20)) + N') — CHUA rename.';
END
GO

DECLARE @srcR BIGINT, @dstR BIGINT;
SELECT @srcR = COUNT(*) FROM dbo.dictation_results;
SELECT @dstR = COUNT(*) FROM tnenglish_dictation.dbo.dictation_results;
IF @srcR = @dstR AND OBJECT_ID('dbo.dictation_results','U') IS NOT NULL
BEGIN
    EXEC sp_rename 'dbo.dictation_results', 'zz_migrated_dictation_results_backup';
    PRINT N'[RENAME] dictation_results → zz_migrated_dictation_results_backup';
END
ELSE
BEGIN
    PRINT N'[CANH BAO] dictation_results: so dong khong khop (nguon=' + CAST(@srcR AS NVARCHAR(20))
         + ', dich=' + CAST(@dstR AS NVARCHAR(20)) + N') — CHUA rename.';
END
GO

-- ====================================================================================================
-- BƯỚC 5: SCRIPT XÁC MINH (VERIFICATION QUERIES)
-- ====================================================================================================
-- 5.1. Số dòng 2 bên phải khớp nhau.
SELECT
    (SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_lessons)  AS lessons_moi,
    (SELECT COUNT(*) FROM tnenglish.dbo.zz_migrated_dictation_lessons_backup)  AS lessons_cu,
    (SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_sentences) AS sentences_moi,
    (SELECT COUNT(*) FROM tnenglish.dbo.zz_migrated_dictation_sentences_backup) AS sentences_cu,
    (SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_results)  AS results_moi,
    (SELECT COUNT(*) FROM tnenglish.dbo.zz_migrated_dictation_results_backup)  AS results_cu;

-- 5.2. Các bảng backup đã được rename.
SELECT name FROM sys.tables WHERE name LIKE 'zz_migrated%';

-- 5.3. Dữ liệu copy đúng (mẫu): status REVOKED/PUBLISHED được giữ nguyên, các cột mới NULL/mặc định.
SELECT TOP 5 id, title, status, category_id FROM tnenglish_dictation.dbo.dictation_lessons ORDER BY id;
SELECT COUNT(*) AS sentence_word_timings_null FROM tnenglish_dictation.dbo.dictation_sentences WHERE word_timings IS NULL;
SELECT COUNT(*) AS results_assisted_false FROM tnenglish_dictation.dbo.dictation_results WHERE assisted = 0;
GO

-- ====================================================================================================
-- BƯỚC 6: KỊCH BẢN ROLLBACK (chạy tay khi cần hoàn tác)
-- ⚠ Trước khi rollback phải chắc các service đã dừng (tránh ghi đè dữ liệu 2 chiều).
-- ====================================================================================================
-- USE tnenglish;
-- BEGIN TRANSACTION;
-- IF OBJECT_ID('dbo.zz_migrated_dictation_lessons_backup','U') IS NOT NULL
--     EXEC sp_rename 'dbo.zz_migrated_dictation_lessons_backup', 'dictation_lessons';
-- IF OBJECT_ID('dbo.zz_migrated_dictation_sentences_backup','U') IS NOT NULL
--     EXEC sp_rename 'dbo.zz_migrated_dictation_sentences_backup', 'dictation_sentences';
-- IF OBJECT_ID('dbo.zz_migrated_dictation_results_backup','U') IS NOT NULL
--     EXEC sp_rename 'dbo.zz_migrated_dictation_results_backup', 'dictation_results';
-- -- Tạo lại FK (tên constraint như cũ):
-- IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'fk_dictation_sentences_lesson')
--     ALTER TABLE dbo.dictation_sentences ADD CONSTRAINT fk_dictation_sentences_lesson
--         FOREIGN KEY (lesson_id) REFERENCES dbo.dictation_lessons(id);
-- IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'fk_dictation_results_sentence')
--     ALTER TABLE dbo.dictation_results ADD CONSTRAINT fk_dictation_results_sentence
--         FOREIGN KEY (sentence_id) REFERENCES dbo.dictation_sentences(id);
-- COMMIT TRANSACTION;
--
-- -- Xóa hẳn database dictation khi đã chắc chắn (tùy chọn, mất dữ liệu bên mới):
-- -- USE master; DROP DATABASE tnenglish_dictation;
