-- Kiểm kê CHỈ ĐỌC trước refactor chủ đề dùng chung; không thay đổi schema/dữ liệu.
-- Mục đích: đối chiếu hai nguồn category, source map và liên kết thật; không suy diễn từ ID trùng.
SET NOCOUNT ON;
-- Xem chủ đề hiện do API chính sở hữu.
IF OBJECT_ID(N'tnenglish.dbo.categories', N'U') IS NOT NULL
    SELECT N'api_category' AS source, id, name, slug FROM tnenglish.dbo.categories ORDER BY id;
-- Xem taxonomy local của vocabulary và mapping đã được migration trước ghi nhận.
IF OBJECT_ID(N'tnenglish_vocabulary.dbo.categories', N'U') IS NOT NULL
    SELECT N'vocab_category' AS source, id, name, slug FROM tnenglish_vocabulary.dbo.categories ORDER BY id;
IF OBJECT_ID(N'tnenglish_vocabulary.dbo.vocabulary_category_source_map', N'U') IS NOT NULL
    SELECT N'source_map' AS source, * FROM tnenglish_vocabulary.dbo.vocabulary_category_source_map;
-- Xem từng cạnh liên kết bộ từ–chủ đề để phát hiện mất liên kết sau chuyển đổi.
IF OBJECT_ID(N'tnenglish_vocabulary.dbo.vocabulary_set_categories', N'U') IS NOT NULL
    SELECT N'vocab_links' AS source, * FROM tnenglish_vocabulary.dbo.vocabulary_set_categories;
-- Xem chủ đề bài nghe; category_id tham chiếu API chính, không FK chéo DB.
IF OBJECT_ID(N'tnenglish_dictation.dbo.dictation_lessons', N'U') IS NOT NULL
    SELECT N'dictation_links' AS source, category_id, COUNT_BIG(*) AS lesson_count
    FROM tnenglish_dictation.dbo.dictation_lessons GROUP BY category_id;
-- Verification: tổng số nội dung trước migration; phải được đối chiếu sau migration.
SELECT N'baseline' AS source,
    (SELECT COUNT_BIG(*) FROM tnenglish_vocabulary.dbo.vocabulary_sets) AS collections,
    (SELECT COUNT_BIG(*) FROM tnenglish_vocabulary.dbo.word_sets) AS units,
    (SELECT COUNT_BIG(*) FROM tnenglish_vocabulary.dbo.vocabularies) AS words,
    (SELECT COUNT_BIG(*) FROM tnenglish_dictation.dbo.dictation_lessons) AS lessons;
-- Rollback: không cần, script chỉ SELECT và không thay đổi dữ liệu.
