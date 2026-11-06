-- ====================================================================================================
-- DATABASE CHANGELOG: 023_vocabulary_empty_target_rollback_gated.sql
-- Mục đích: hoàn tác schema ĐÍCH rỗng. Fail-closed. Không DELETE dòng.
--          Không chạy nếu thiếu câu xác nhận. Không chạy nếu bất kỳ bảng nào có dòng.
--          Outbox rỗng không đủ: catalog, media, progress, session đều phải rỗng.
--          Không đụng database tnenglish. Không phải resync E8.
-- Ngày: 2026-11-01
-- Chưa thực thi.
-- ====================================================================================================

IF DB_ID(N'tnenglish_vocabulary') IS NULL
BEGIN
    PRINT N'[BO QUA] Không có tnenglish_vocabulary. Không có gì để hoàn tác.';
    RETURN;
END;

IF NOT EXISTS (
    SELECT 1
    FROM tnenglish_vocabulary.dbo.vocabulary_migration_control
    WHERE control_key = N'empty_target_rollback'
      AND enabled = 1
      AND note = N'EMPTY_TARGET_ROLLBACK_CONFIRMED'
)
BEGIN
    PRINT N'[CHAN] Thiếu xác nhận empty_target_rollback. Không DROP. Đây là cố ý.';
    RETURN;
END;

DECLARE @blocked INT = 0;
DECLARE @checks TABLE (table_name SYSNAME, row_count INT);

INSERT INTO @checks (table_name, row_count)
SELECT t.name, 0
FROM (VALUES
    (N'categories'),
    (N'vocabulary_category_source_map'),
    (N'vocabulary_sets'),
    (N'vocabulary_set_categories'),
    (N'word_sets'),
    (N'vocabularies'),
    (N'user_vocabulary_progress'),
    (N'vocabulary_outbox'),
    (N'vocabulary_media_assets'),
    (N'vocabulary_practice_sessions'),
    (N'vocabulary_session_items'),
    (N'vocabulary_practice_events'),
    (N'vocabulary_review_logs')
) AS t(name);

UPDATE c
SET row_count = CASE
    WHEN OBJECT_ID(N'tnenglish_vocabulary.dbo.' + c.table_name, N'U') IS NULL THEN 0
    ELSE 1
END
FROM @checks AS c
WHERE OBJECT_ID(N'tnenglish_vocabulary.dbo.' + c.table_name, N'U') IS NOT NULL
  AND EXISTS (
      SELECT 1
      FROM tnenglish_vocabulary.sys.partitions AS p
      WHERE p.object_id = OBJECT_ID(N'tnenglish_vocabulary.dbo.' + c.table_name, N'U')
        AND p.index_id IN (0, 1)
        AND p.rows > 0
  );

IF EXISTS (SELECT 1 FROM @checks WHERE row_count > 0)
BEGIN
    SELECT table_name, row_count FROM @checks WHERE row_count > 0;
    THROW 51041, N'[CHAN] Có bảng đích không rỗng. Không DROP. Outbox rỗng không được dùng làm bằng chứng chưa ghi.', 1;
END;

PRINT N'[XAC NHAN] Mọi bảng kiểm tra đang rỗng hoặc chưa tồn tại. DROP chỉ schema rỗng trong tnenglish_vocabulary.';
BEGIN TRANSACTION;
BEGIN TRY
    IF OBJECT_ID(N'tnenglish_vocabulary.dbo.vocabulary_review_logs', N'U') IS NOT NULL DROP TABLE tnenglish_vocabulary.dbo.vocabulary_review_logs;
    IF OBJECT_ID(N'tnenglish_vocabulary.dbo.vocabulary_practice_events', N'U') IS NOT NULL DROP TABLE tnenglish_vocabulary.dbo.vocabulary_practice_events;
    IF OBJECT_ID(N'tnenglish_vocabulary.dbo.vocabulary_session_items', N'U') IS NOT NULL DROP TABLE tnenglish_vocabulary.dbo.vocabulary_session_items;
    IF OBJECT_ID(N'tnenglish_vocabulary.dbo.vocabulary_practice_sessions', N'U') IS NOT NULL DROP TABLE tnenglish_vocabulary.dbo.vocabulary_practice_sessions;
    IF OBJECT_ID(N'tnenglish_vocabulary.dbo.vocabulary_media_assets', N'U') IS NOT NULL DROP TABLE tnenglish_vocabulary.dbo.vocabulary_media_assets;
    IF OBJECT_ID(N'tnenglish_vocabulary.dbo.vocabulary_outbox', N'U') IS NOT NULL DROP TABLE tnenglish_vocabulary.dbo.vocabulary_outbox;
    IF OBJECT_ID(N'tnenglish_vocabulary.dbo.user_vocabulary_progress', N'U') IS NOT NULL DROP TABLE tnenglish_vocabulary.dbo.user_vocabulary_progress;
    IF OBJECT_ID(N'tnenglish_vocabulary.dbo.vocabularies', N'U') IS NOT NULL DROP TABLE tnenglish_vocabulary.dbo.vocabularies;
    IF OBJECT_ID(N'tnenglish_vocabulary.dbo.word_sets', N'U') IS NOT NULL DROP TABLE tnenglish_vocabulary.dbo.word_sets;
    IF OBJECT_ID(N'tnenglish_vocabulary.dbo.vocabulary_set_categories', N'U') IS NOT NULL DROP TABLE tnenglish_vocabulary.dbo.vocabulary_set_categories;
    IF OBJECT_ID(N'tnenglish_vocabulary.dbo.vocabulary_category_source_map', N'U') IS NOT NULL DROP TABLE tnenglish_vocabulary.dbo.vocabulary_category_source_map;
    IF OBJECT_ID(N'tnenglish_vocabulary.dbo.vocabulary_sets', N'U') IS NOT NULL DROP TABLE tnenglish_vocabulary.dbo.vocabulary_sets;
    IF OBJECT_ID(N'tnenglish_vocabulary.dbo.categories', N'U') IS NOT NULL DROP TABLE tnenglish_vocabulary.dbo.categories;
    UPDATE tnenglish_vocabulary.dbo.vocabulary_migration_control
    SET enabled = 0, note = N'empty target rollback consumed', updated_at = SYSUTCDATETIME()
    WHERE control_key = N'empty_target_rollback';
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

PRINT N'[XAC MINH] Các bảng catalog/phiên không còn, hoặc script đã bị chặn trước đó.';
SELECT name
FROM tnenglish_vocabulary.sys.tables
WHERE name IN (N'vocabulary_sets', N'vocabularies', N'vocabulary_practice_sessions', N'vocabulary_outbox');
GO
