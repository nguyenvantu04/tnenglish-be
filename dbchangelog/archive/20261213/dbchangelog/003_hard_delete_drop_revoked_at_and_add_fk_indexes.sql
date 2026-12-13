-- ====================================================================================================
-- DATABASE CHANGELOG: 003_hard_delete_drop_revoked_at_and_add_fk_indexes.sql
-- Dự án: TnEnglish (English Learning Platform)
-- Database: Microsoft SQL Server (tnenglish)
-- Mục đích: 
--   1. Chuẩn hóa Schema khi chuyển đổi từ XÓA MỀM (Soft Delete) sang XÓA VĨNH VIỄN (Hard Delete):
--      - Xóa bỏ triệt để cột thừa `revoked_at` trên 5 bảng (categories, vocabulary_sets, word_sets,
--        vocabularies, dictation_lessons).
--   2. Chuẩn hóa thiết kế RDBMS (Database Best Practices) về Foreign Key Indexing:
--      - Trong SQL Server, các cột khóa ngoại (Foreign Key) KHÔNG tự động có chỉ mục (Index).
--      - Khi thực hiện hard delete trên bảng cha (hoặc join bảng cha-con), nếu khóa ngoại ở bảng con
--        không có Index sẽ dẫn tới Table Scan và Exclusive Lock toàn bảng con, gây nghẽn hiệu năng
--        và Deadlock.
--      - Script này bổ sung đầy đủ Non-Clustered Indexes cho tất cả các cột khóa ngoại trọng yếu.
-- Ngày thực hiện: 2026-10-20
-- ====================================================================================================

USE tnenglish;
GO

-- ----------------------------------------------------------------------------------------------------
-- PHẦN 1: XÓA CỘT THỪA `revoked_at` (CLEANUP CƠ CHẾ XÓA MỀM CŨ)
-- Kiểm tra sự tồn tại của cột trước khi DROP để đảm bảo tính Idempotent (chạy nhiều lần không lỗi).
-- ----------------------------------------------------------------------------------------------------

-- 1.1 Bảng dbo.categories: Xóa cột revoked_at
IF COL_LENGTH('dbo.categories', 'revoked_at') IS NOT NULL
BEGIN
    PRINT N'[SCHEMA] Đang xóa cột revoked_at khỏi bảng dbo.categories...';
    ALTER TABLE dbo.categories DROP COLUMN revoked_at;
    PRINT N'[SCHEMA] Đã xóa cột revoked_at khỏi bảng dbo.categories thành công.';
END
ELSE
BEGIN
    PRINT N'[BỎ QUA] Cột revoked_at không tồn tại trên dbo.categories.';
END
GO

-- 1.2 Bảng dbo.vocabulary_sets: Xóa cột revoked_at
IF COL_LENGTH('dbo.vocabulary_sets', 'revoked_at') IS NOT NULL
BEGIN
    PRINT N'[SCHEMA] Đang xóa cột revoked_at khỏi bảng dbo.vocabulary_sets...';
    ALTER TABLE dbo.vocabulary_sets DROP COLUMN revoked_at;
    PRINT N'[SCHEMA] Đã xóa cột revoked_at khỏi bảng dbo.vocabulary_sets thành công.';
END
ELSE
BEGIN
    PRINT N'[BỎ QUA] Cột revoked_at không tồn tại trên dbo.vocabulary_sets.';
END
GO

-- 1.3 Bảng dbo.word_sets: Xóa cột revoked_at
IF COL_LENGTH('dbo.word_sets', 'revoked_at') IS NOT NULL
BEGIN
    PRINT N'[SCHEMA] Đang xóa cột revoked_at khỏi bảng dbo.word_sets...';
    ALTER TABLE dbo.word_sets DROP COLUMN revoked_at;
    PRINT N'[SCHEMA] Đã xóa cột revoked_at khỏi bảng dbo.word_sets thành công.';
END
ELSE
BEGIN
    PRINT N'[BỎ QUA] Cột revoked_at không tồn tại trên dbo.word_sets.';
END
GO

-- 1.4 Bảng dbo.vocabularies: Xóa cột revoked_at
IF COL_LENGTH('dbo.vocabularies', 'revoked_at') IS NOT NULL
BEGIN
    PRINT N'[SCHEMA] Đang xóa cột revoked_at khỏi bảng dbo.vocabularies...';
    ALTER TABLE dbo.vocabularies DROP COLUMN revoked_at;
    PRINT N'[SCHEMA] Đã xóa cột revoked_at khỏi bảng dbo.vocabularies thành công.';
END
ELSE
BEGIN
    PRINT N'[BỎ QUA] Cột revoked_at không tồn tại trên dbo.vocabularies.';
END
GO

-- 1.5 Bảng dbo.dictation_lessons: Xóa cột revoked_at
IF COL_LENGTH('dbo.dictation_lessons', 'revoked_at') IS NOT NULL
BEGIN
    PRINT N'[SCHEMA] Đang xóa cột revoked_at khỏi bảng dbo.dictation_lessons...';
    ALTER TABLE dbo.dictation_lessons DROP COLUMN revoked_at;
    PRINT N'[SCHEMA] Đã xóa cột revoked_at khỏi bảng dbo.dictation_lessons thành công.';
END
ELSE
BEGIN
    PRINT N'[BỎ QUA] Cột revoked_at không tồn tại trên dbo.dictation_lessons.';
END
GO


-- ----------------------------------------------------------------------------------------------------
-- PHẦN 2: THÊM CHỈ MỤC (INDEXES) CHO CÁC KHÓA NGOẠI (FOREIGN KEY INDEXING)
-- Giúp tăng tốc vượt trội các câu lệnh JOIN, WHERE foreign_key, và thao tác DELETE từ bảng cha.
-- ----------------------------------------------------------------------------------------------------

-- 2.1 Index trên bảng dbo.vocabularies cho khóa ngoại word_set_id
-- Mục đích: Tối ưu khi đếm hoặc lấy danh sách từ vựng theo Unit (findByWordSetId, countByWordSetId)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes 
    WHERE name = 'idx_vocabularies_word_set_id' 
      AND object_id = OBJECT_ID('dbo.vocabularies')
)
BEGIN
    PRINT N'[INDEX] Đang tạo chỉ mục idx_vocabularies_word_set_id trên dbo.vocabularies(word_set_id)...';
    CREATE NONCLUSTERED INDEX idx_vocabularies_word_set_id
    ON dbo.vocabularies(word_set_id);
    PRINT N'[INDEX] Đã tạo chỉ mục idx_vocabularies_word_set_id thành công.';
END
ELSE
BEGIN
    PRINT N'[BỎ QUA] Chỉ mục idx_vocabularies_word_set_id đã tồn tại.';
END
GO

-- 2.2 Index trên bảng liên kết nhiều-nhiều dbo.vocabulary_set_categories cho category_id
-- Mục đích: Tối ưu câu lệnh validate quan hệ countVocabularySetLinksByCategoryId(categoryId)
-- Ghi chú: Cột vocabulary_set_id đã là tiền tố khóa chính kết hợp, nên cần index cho category_id.
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes 
    WHERE name = 'idx_vsc_category_id' 
      AND object_id = OBJECT_ID('dbo.vocabulary_set_categories')
)
BEGIN
    PRINT N'[INDEX] Đang tạo chỉ mục idx_vsc_category_id trên dbo.vocabulary_set_categories(category_id)...';
    CREATE NONCLUSTERED INDEX idx_vsc_category_id
    ON dbo.vocabulary_set_categories(category_id);
    PRINT N'[INDEX] Đã tạo chỉ mục idx_vsc_category_id thành công.';
END
ELSE
BEGIN
    PRINT N'[BỎ QUA] Chỉ mục idx_vsc_category_id đã tồn tại.';
END
GO

-- 2.3 Index trên bảng dbo.dictation_sentences cho khóa ngoại lesson_id
-- Mục đích: Tối ưu cascade delete bài nghe và lấy danh sách câu theo bài
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes 
    WHERE name = 'idx_dictation_sentences_lesson_id' 
      AND object_id = OBJECT_ID('dbo.dictation_sentences')
)
BEGIN
    PRINT N'[INDEX] Đang tạo chỉ mục idx_dictation_sentences_lesson_id trên dbo.dictation_sentences(lesson_id)...';
    CREATE NONCLUSTERED INDEX idx_dictation_sentences_lesson_id
    ON dbo.dictation_sentences(lesson_id);
    PRINT N'[INDEX] Đã tạo chỉ mục idx_dictation_sentences_lesson_id thành công.';
END
ELSE
BEGIN
    PRINT N'[BỎ QUA] Chỉ mục idx_dictation_sentences_lesson_id đã tồn tại.';
END
GO

-- 2.4 Index trên bảng dbo.dictation_results cho khóa ngoại sentence_id
-- Mục đích: Tối ưu validate quan hệ countBySentenceLessonId khi kiểm tra bài học có kết quả học viên chưa
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes 
    WHERE name = 'idx_dictation_results_sentence_id' 
      AND object_id = OBJECT_ID('dbo.dictation_results')
)
BEGIN
    PRINT N'[INDEX] Đang tạo chỉ mục idx_dictation_results_sentence_id trên dbo.dictation_results(sentence_id)...';
    CREATE NONCLUSTERED INDEX idx_dictation_results_sentence_id
    ON dbo.dictation_results(sentence_id);
    PRINT N'[INDEX] Đã tạo chỉ mục idx_dictation_results_sentence_id thành công.';
END
ELSE
BEGIN
    PRINT N'[BỎ QUA] Chỉ mục idx_dictation_results_sentence_id đã tồn tại.';
END
GO

-- 2.5 Index trên bảng dbo.dictation_results cho khóa ngoại user_id
-- Mục đích: Tối ưu truy vấn lịch sử làm bài dictation của từng học viên
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes 
    WHERE name = 'idx_dictation_results_user_id' 
      AND object_id = OBJECT_ID('dbo.dictation_results')
)
BEGIN
    PRINT N'[INDEX] Đang tạo chỉ mục idx_dictation_results_user_id trên dbo.dictation_results(user_id)...';
    CREATE NONCLUSTERED INDEX idx_dictation_results_user_id
    ON dbo.dictation_results(user_id);
    PRINT N'[INDEX] Đã tạo chỉ mục idx_dictation_results_user_id thành công.';
END
ELSE
BEGIN
    PRINT N'[BỎ QUA] Chỉ mục idx_dictation_results_user_id đã tồn tại.';
END
GO

-- 2.6 Index trên bảng dbo.user_vocabulary_progress cho khóa ngoại vocabulary_id
-- Mục đích: Tối ưu cực nhanh câu lệnh validate quan hệ existsByVocabularyId(id) khi xóa từ vựng
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes 
    WHERE name = 'idx_uvp_vocabulary_id' 
      AND object_id = OBJECT_ID('dbo.user_vocabulary_progress')
)
BEGIN
    PRINT N'[INDEX] Đang tạo chỉ mục idx_uvp_vocabulary_id trên dbo.user_vocabulary_progress(vocabulary_id)...';
    CREATE NONCLUSTERED INDEX idx_uvp_vocabulary_id
    ON dbo.user_vocabulary_progress(vocabulary_id);
    PRINT N'[INDEX] Đã tạo chỉ mục idx_uvp_vocabulary_id thành công.';
END
ELSE
BEGIN
    PRINT N'[BỎ QUA] Chỉ mục idx_uvp_vocabulary_id đã tồn tại.';
END
GO


-- ----------------------------------------------------------------------------------------------------
-- PHẦN 3: XÁC MINH CẤU TRÚC SAU KHI THỰC THI (VERIFICATION QUERIES)
-- ----------------------------------------------------------------------------------------------------

PRINT N'----------------------------------------------------------------------';
PRINT N'[XÁC MINH 1] Kiểm tra xem cột revoked_at còn tồn tại ở bảng nào không (Kỳ vọng: 0 dòng):';
SELECT TABLE_NAME, COLUMN_NAME
FROM   INFORMATION_SCHEMA.COLUMNS
WHERE  TABLE_SCHEMA = 'dbo'
  AND  TABLE_NAME IN ('categories', 'vocabulary_sets', 'word_sets', 'vocabularies', 'dictation_lessons')
  AND  COLUMN_NAME = 'revoked_at';
GO

PRINT N'----------------------------------------------------------------------';
PRINT N'[XÁC MINH 2] Danh sách các Foreign Key Indexes vừa được tạo/kiểm tra:';
SELECT t.name AS TableName, i.name AS IndexName, c.name AS ColumnName
FROM sys.indexes i
JOIN sys.tables t ON t.object_id = i.object_id
JOIN sys.index_columns ic ON ic.object_id = t.object_id AND ic.index_id = i.index_id
JOIN sys.columns c ON c.object_id = t.object_id AND c.column_id = ic.column_id
WHERE i.name IN (
    'idx_vocabularies_word_set_id',
    'idx_vsc_category_id',
    'idx_dictation_sentences_lesson_id',
    'idx_dictation_results_sentence_id',
    'idx_dictation_results_user_id',
    'idx_uvp_vocabulary_id'
)
ORDER BY t.name, i.name;
GO

PRINT N'[HOÀN TẤT] Script migration 003_hard_delete_drop_revoked_at_and_add_fk_indexes.sql đã chạy thành công!';
GO

-- ----------------------------------------------------------------------------------------------------
-- PHẦN 4: HƯỚNG DẪN ROLLBACK (KHI CẦN QUAY LẠI CƠ CHẾ CŨ):
--
-- 1. Tạo lại cột revoked_at cho các bảng:
--    ALTER TABLE dbo.categories ADD revoked_at DATETIME2 NULL;
--    ALTER TABLE dbo.vocabulary_sets ADD revoked_at DATETIME2 NULL;
--    ALTER TABLE dbo.word_sets ADD revoked_at DATETIME2 NULL;
--    ALTER TABLE dbo.vocabularies ADD revoked_at DATETIME2 NULL;
--    ALTER TABLE dbo.dictation_lessons ADD revoked_at DATETIME2 NULL;
--
-- 2. Xóa các Index bổ sung:
--    DROP INDEX IF EXISTS idx_vocabularies_word_set_id ON dbo.vocabularies;
--    DROP INDEX IF EXISTS idx_vsc_category_id ON dbo.vocabulary_set_categories;
--    DROP INDEX IF EXISTS idx_dictation_sentences_lesson_id ON dbo.dictation_sentences;
--    DROP INDEX IF EXISTS idx_dictation_results_sentence_id ON dbo.dictation_results;
--    DROP INDEX IF EXISTS idx_dictation_results_user_id ON dbo.dictation_results;
--    DROP INDEX IF EXISTS idx_uvp_vocabulary_id ON dbo.user_vocabulary_progress;
-- ----------------------------------------------------------------------------------------------------
