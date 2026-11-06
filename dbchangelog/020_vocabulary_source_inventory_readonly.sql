-- ====================================================================================================
-- DATABASE CHANGELOG: 020_vocabulary_source_inventory_readonly.sql
-- Mục đích: kiểm kê READ-ONLY schema/counts nguồn tnenglish và đích tnenglish_vocabulary.
--          Không INSERT/UPDATE/DELETE. Không copy dữ liệu. Không phải bằng chứng đã chạy.
-- Lý do: checkpoint không được bịa trạng thái DB live. Script này là cổng xác minh trước copy.
-- Nếu thiếu cột nguồn, script THROW để người vận hành thấy blocker, không tự sửa nguồn.
-- Ngày: 2026-11-01
-- ====================================================================================================

SET NOCOUNT ON;

IF DB_ID(N'tnenglish') IS NULL
BEGIN
    THROW 51020, N'[BLOCKER] Không thấy database nguồn tnenglish. Không suy diễn schema live.', 1;
END;

IF DB_ID(N'tnenglish_vocabulary') IS NULL
BEGIN
    THROW 51021, N'[BLOCKER] Chưa có tnenglish_vocabulary. Chạy 019 trước, không copy vào DB api.', 1;
END;

-- Các cột nguồn mà entity api hiện tại khai báo. Thiếu cột = schema live lệch source đã đọc.
DECLARE @missing TABLE (object_name NVARCHAR(128), column_name NVARCHAR(128));

INSERT INTO @missing (object_name, column_name)
SELECT v.object_name, v.column_name
FROM (VALUES
    (N'tnenglish.dbo.categories', N'id'),
    (N'tnenglish.dbo.categories', N'name'),
    (N'tnenglish.dbo.categories', N'slug'),
    (N'tnenglish.dbo.vocabulary_sets', N'id'),
    (N'tnenglish.dbo.vocabulary_sets', N'slug'),
    (N'tnenglish.dbo.vocabulary_sets', N'access_level'),
    (N'tnenglish.dbo.vocabulary_sets', N'is_published'),
    (N'tnenglish.dbo.word_sets', N'vocabulary_set_id'),
    (N'tnenglish.dbo.word_sets', N'display_order'),
    (N'tnenglish.dbo.vocabularies', N'word'),
    (N'tnenglish.dbo.vocabularies', N'meaning'),
    (N'tnenglish.dbo.vocabularies', N'word_set_id'),
    (N'tnenglish.dbo.user_vocabulary_progress', N'user_id'),
    (N'tnenglish.dbo.user_vocabulary_progress', N'vocabulary_id'),
    (N'tnenglish.dbo.user_vocabulary_progress', N'status'),
    (N'tnenglish.dbo.user_vocabulary_progress', N'next_review_at'),
    (N'tnenglish.dbo.vocabulary_set_categories', N'vocabulary_set_id'),
    (N'tnenglish.dbo.vocabulary_set_categories', N'category_id')
) AS v(object_name, column_name)
WHERE COL_LENGTH(v.object_name, v.column_name) IS NULL;

PRINT N'[XAC MINH] Cột nguồn thiếu (kỳ vọng 0 dòng). Có dòng = blocker, không copy.';
SELECT object_name, column_name FROM @missing ORDER BY object_name, column_name;

IF EXISTS (SELECT 1 FROM @missing)
BEGIN
    THROW 51022, N'[BLOCKER] Schema nguồn thiếu cột entity đang khai báo. Dừng, không bịa mapping.', 1;
END;

PRINT N'[XAC MINH] Count nguồn tnenglish (read-only):';
SELECT
    (SELECT COUNT(*) FROM tnenglish.dbo.categories) AS source_categories,
    (SELECT COUNT(*) FROM tnenglish.dbo.vocabulary_sets) AS source_collections,
    (SELECT COUNT(*) FROM tnenglish.dbo.vocabulary_sets WHERE is_published = 1) AS source_published,
    (SELECT COUNT(*) FROM tnenglish.dbo.word_sets) AS source_word_sets,
    (SELECT COUNT(*) FROM tnenglish.dbo.vocabularies) AS source_words,
    (SELECT COUNT(*) FROM tnenglish.dbo.user_vocabulary_progress) AS source_progress,
    (SELECT COUNT(*) FROM tnenglish.dbo.user_vocabulary_progress WHERE status <> N'NEW') AS source_learned,
    (SELECT COUNT(*) FROM tnenglish.dbo.user_vocabulary_progress WHERE status = N'MASTERED') AS source_mastered,
    (SELECT MIN(id) FROM tnenglish.dbo.vocabularies) AS source_min_word_id,
    (SELECT MAX(id) FROM tnenglish.dbo.vocabularies) AS source_max_word_id;

PRINT N'[XAC MINH] Count đích tnenglish_vocabulary. Lệch sau copy là blocker cutover, không phải lỗi nếu chưa copy.';
SELECT
    (SELECT COUNT(*) FROM tnenglish_vocabulary.dbo.categories) AS target_categories,
    (SELECT COUNT(*) FROM tnenglish_vocabulary.dbo.vocabulary_sets) AS target_collections,
    (SELECT COUNT(*) FROM tnenglish_vocabulary.dbo.word_sets) AS target_word_sets,
    (SELECT COUNT(*) FROM tnenglish_vocabulary.dbo.vocabularies) AS target_words,
    (SELECT COUNT(*) FROM tnenglish_vocabulary.dbo.user_vocabulary_progress) AS target_progress;

PRINT N'[XAC MINH] Progress nguồn trùng (user_id, vocabulary_id) — kỳ vọng 0.';
SELECT user_id, vocabulary_id, COUNT(*) AS duplicate_rows
FROM tnenglish.dbo.user_vocabulary_progress
GROUP BY user_id, vocabulary_id
HAVING COUNT(*) > 1;

PRINT N'[XAC MINH] Word set mồ côi và từ mồ côi — kỳ vọng 0 trước copy.';
SELECT ws.id AS orphan_word_set_id
FROM tnenglish.dbo.word_sets ws
LEFT JOIN tnenglish.dbo.vocabulary_sets vs ON vs.id = ws.vocabulary_set_id
WHERE vs.id IS NULL;

SELECT v.id AS orphan_word_id
FROM tnenglish.dbo.vocabularies v
LEFT JOIN tnenglish.dbo.word_sets ws ON ws.id = v.word_set_id
WHERE ws.id IS NULL;

PRINT N'[XAC MINH] Identity hiện tại nguồn. Copy phải SET IDENTITY_INSERT và reseed, không để Hibernate tạo ID mới.';
SELECT
    IDENT_CURRENT(N'tnenglish.dbo.categories') AS source_category_identity,
    IDENT_CURRENT(N'tnenglish.dbo.vocabulary_sets') AS source_collection_identity,
    IDENT_CURRENT(N'tnenglish.dbo.word_sets') AS source_word_set_identity,
    IDENT_CURRENT(N'tnenglish.dbo.vocabularies') AS source_word_identity,
    IDENT_CURRENT(N'tnenglish.dbo.user_vocabulary_progress') AS source_progress_identity;

PRINT N'[XONG] Inventory read-only. Không có dòng nào bị ghi.';
GO

-- Rollback: script chỉ đọc. Không có thay đổi để hoàn tác.
PRINT N'[ROLLBACK] 020 là read-only. Không cần hoàn tác.';
GO
