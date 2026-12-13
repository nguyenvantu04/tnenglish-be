-- ====================================================================================================
-- DATABASE CHANGELOG: 027_remove_open_vocabulary_1000.sql
-- Mục đích: xóa có kiểm soát bộ 1.000 từ nguồn mở đã được tạo bởi changelog 026.
-- Phạm vi: chỉ collection slug oxford-core-open-1000, category slug tu-vung-nguon-mo-1000,
--          23 word set và 1.000 vocabulary thuộc collection đó trong tnenglish_vocabulary.
-- Lý do: chủ dự án yêu cầu loại bỏ toàn bộ dữ liệu thay thế nguồn mở vì không phải dữ liệu website mong muốn.
-- BREAKING: KHÔNG thay đổi schema. Đây là xóa dữ liệu catalog có chủ đích theo yêu cầu chủ dự án.
-- Ngày: 2026-11-04
-- ====================================================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;

-- Chặn chạy nhầm khi database vocabulary chưa tồn tại.
IF DB_ID(N'tnenglish_vocabulary') IS NULL
    THROW 51070, N'[BLOCKER] Không có database tnenglish_vocabulary.', 1;
GO

USE tnenglish_vocabulary;
GO

-- Chặn chạy khi schema bắt buộc không đầy đủ.
IF OBJECT_ID(N'dbo.categories', N'U') IS NULL
   OR OBJECT_ID(N'dbo.vocabulary_sets', N'U') IS NULL
   OR OBJECT_ID(N'dbo.vocabulary_set_categories', N'U') IS NULL
   OR OBJECT_ID(N'dbo.word_sets', N'U') IS NULL
   OR OBJECT_ID(N'dbo.vocabularies', N'U') IS NULL
    THROW 51071, N'[BLOCKER] Schema vocabulary không đầy đủ; không thực hiện xóa.', 1;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    DECLARE @collection_id BIGINT = (
        SELECT id FROM dbo.vocabulary_sets WHERE slug = N'oxford-core-open-1000'
    );
    DECLARE @category_id BIGINT = (
        SELECT id FROM dbo.categories WHERE slug = N'tu-vung-nguon-mo-1000'
    );

    -- Idempotent: nếu collection đã được xóa, không tác động dữ liệu khác.
    IF @collection_id IS NOT NULL
    BEGIN
        -- Chặn xóa nếu đã phát sinh tiến độ học; không âm thầm phá dữ liệu người dùng.
        IF OBJECT_ID(N'dbo.user_vocabulary_progress', N'U') IS NOT NULL
           AND EXISTS (
                SELECT 1
                FROM dbo.user_vocabulary_progress AS p
                JOIN dbo.vocabularies AS v ON v.id = p.vocabulary_id
                JOIN dbo.word_sets AS ws ON ws.id = v.word_set_id
                WHERE ws.vocabulary_set_id = @collection_id
           )
            THROW 51072, N'[BLOCKER] Bộ từ đã có tiến độ người dùng; cần xử lý tiến độ rõ ràng trước khi xóa.', 1;

        -- Chặn xóa nếu occurrence phiên học hoặc review log còn tham chiếu vocabulary của bộ này.
        IF OBJECT_ID(N'dbo.vocabulary_session_items', N'U') IS NOT NULL
           AND EXISTS (
                SELECT 1
                FROM dbo.vocabulary_session_items AS si
                JOIN dbo.vocabularies AS v ON v.id = si.vocabulary_id
                JOIN dbo.word_sets AS ws ON ws.id = v.word_set_id
                WHERE ws.vocabulary_set_id = @collection_id
           )
            THROW 51073, N'[BLOCKER] Bộ từ đang được tham chiếu bởi session item.', 1;

        IF OBJECT_ID(N'dbo.vocabulary_review_logs', N'U') IS NOT NULL
           AND EXISTS (
                SELECT 1
                FROM dbo.vocabulary_review_logs AS rl
                JOIN dbo.vocabularies AS v ON v.id = rl.vocabulary_id
                JOIN dbo.word_sets AS ws ON ws.id = v.word_set_id
                WHERE ws.vocabulary_set_id = @collection_id
           )
            THROW 51074, N'[BLOCKER] Bộ từ đang được tham chiếu bởi review log.', 1;

        -- Xóa theo thứ tự khóa ngoại: vocabulary -> word set -> liên kết category -> collection.
        DELETE v
        FROM dbo.vocabularies AS v
        JOIN dbo.word_sets AS ws ON ws.id = v.word_set_id
        WHERE ws.vocabulary_set_id = @collection_id;

        DELETE FROM dbo.word_sets WHERE vocabulary_set_id = @collection_id;
        DELETE FROM dbo.vocabulary_set_categories WHERE vocabulary_set_id = @collection_id;
        DELETE FROM dbo.vocabulary_sets WHERE id = @collection_id;
    END;

    -- Chỉ xóa category chuyên biệt khi không còn collection nào dùng và không có source map.
    IF @category_id IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM dbo.vocabulary_set_categories WHERE category_id = @category_id)
       AND NOT EXISTS (
            SELECT 1 FROM dbo.vocabulary_category_source_map WHERE vocabulary_category_id = @category_id
       )
        DELETE FROM dbo.categories WHERE id = @category_id;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

-- XÁC MINH: tất cả giá trị phải bằng 0.
SELECT
    (SELECT COUNT(*) FROM dbo.vocabulary_sets WHERE slug = N'oxford-core-open-1000') AS remaining_collections,
    (SELECT COUNT(*) FROM dbo.categories WHERE slug = N'tu-vung-nguon-mo-1000') AS remaining_categories,
    (SELECT COUNT(*)
     FROM dbo.word_sets AS ws
     JOIN dbo.vocabulary_sets AS vs ON vs.id = ws.vocabulary_set_id
     WHERE vs.slug = N'oxford-core-open-1000') AS remaining_word_sets,
    (SELECT COUNT(*)
     FROM dbo.vocabularies AS v
     JOIN dbo.word_sets AS ws ON ws.id = v.word_set_id
     JOIN dbo.vocabulary_sets AS vs ON vs.id = ws.vocabulary_set_id
     WHERE vs.slug = N'oxford-core-open-1000') AS remaining_words;
GO

-- ROLLBACK/PHỤC HỒI:
-- Đây là changelog xóa dữ liệu theo yêu cầu. Nếu cần phục hồi, chạy lại changelog
-- 026_seed_vocabulary_open_data_1000.sql; file 026 idempotent và tự xác minh đúng 1.000 từ.
