-- ====================================================================================================
-- DATABASE CHANGELOG: 021_vocabulary_catalog_copy_gated.sql
-- Mục đích: rehearsal copy LẦN ĐẦU vào target đang rỗng, giữ ID. Không phải resync cuối.
--          Chỉ INSERT. Không UPDATE, không DELETE nguồn, không DELETE đích.
--          Nếu nguồn đổi hoặc xóa sau lần copy này, script KHÔNG hòa giải được. Việc đó thuộc E8.
-- Cổng: catalog_copy.enabled = 1 VÀ mọi bảng đích catalog/progress/media/outbox đang 0 dòng.
--          Có dòng sẵn thì THROW, không copy chồng. Checkpoint không bật cờ và không thực thi.
-- Category: copy ID vào taxonomy local và ghi source map. Không đổi categories của api,
--          không đổi category_id của dictation.
-- Ngày: 2026-11-01
-- ====================================================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;

IF DB_ID(N'tnenglish') IS NULL OR DB_ID(N'tnenglish_vocabulary') IS NULL
BEGIN
    THROW 51030, N'[BLOCKER] Thiếu database nguồn hoặc đích. Không copy.', 1;
END;

IF NOT EXISTS (
    SELECT 1
    FROM tnenglish_vocabulary.dbo.vocabulary_migration_control
    WHERE control_key = N'catalog_copy' AND enabled = 1
)
BEGIN
    PRINT N'[CHAN] catalog_copy.enabled = 0. Không copy dữ liệu live. Đây là cố ý cho đến rehearsal một writer.';
    RETURN;
END;

IF EXISTS (SELECT 1 FROM tnenglish_vocabulary.dbo.categories)
   OR EXISTS (SELECT 1 FROM tnenglish_vocabulary.dbo.vocabulary_sets)
   OR EXISTS (SELECT 1 FROM tnenglish_vocabulary.dbo.vocabulary_set_categories)
   OR EXISTS (SELECT 1 FROM tnenglish_vocabulary.dbo.word_sets)
   OR EXISTS (SELECT 1 FROM tnenglish_vocabulary.dbo.vocabularies)
   OR EXISTS (SELECT 1 FROM tnenglish_vocabulary.dbo.user_vocabulary_progress)
   OR EXISTS (SELECT 1 FROM tnenglish_vocabulary.dbo.vocabulary_media_assets)
   OR EXISTS (SELECT 1 FROM tnenglish_vocabulary.dbo.vocabulary_outbox)
   OR EXISTS (SELECT 1 FROM tnenglish_vocabulary.dbo.vocabulary_category_source_map)
BEGIN
    THROW 51032, N'[CHAN] Target không rỗng. 021 chỉ rehearsal copy lần đầu, không resync sau thay đổi nguồn. Dừng cho E8.', 1;
END;

IF COL_LENGTH(N'tnenglish.dbo.vocabulary_sets', N'is_published') IS NULL
   OR COL_LENGTH(N'tnenglish.dbo.user_vocabulary_progress', N'status') IS NULL
   OR COL_LENGTH(N'tnenglish.dbo.vocabularies', N'word_set_id') IS NULL
BEGIN
    THROW 51031, N'[BLOCKER] Schema nguồn không khớp entity đã đọc. Chạy 020 và dừng.', 1;
END;

BEGIN TRANSACTION;
BEGIN TRY
    PRINT N'[COPY] categories — chỉ ID chưa có, IDENTITY_INSERT, không sửa nguồn.';
    SET IDENTITY_INSERT tnenglish_vocabulary.dbo.categories ON;
    INSERT INTO tnenglish_vocabulary.dbo.categories
        (id, name, slug, description, display_order, created_at, updated_at)
    SELECT s.id, s.name, s.slug, s.description, s.display_order, s.created_at, s.updated_at
    FROM tnenglish.dbo.categories AS s
    WHERE NOT EXISTS (
        SELECT 1 FROM tnenglish_vocabulary.dbo.categories AS t WHERE t.id = s.id
    );
    SET IDENTITY_INSERT tnenglish_vocabulary.dbo.categories OFF;

    INSERT INTO tnenglish_vocabulary.dbo.vocabulary_category_source_map
        (vocabulary_category_id, source_database, source_category_id, note)
    SELECT c.id, N'tnenglish', c.id, N'ID giữ nguyên từ api.categories. Dictation vẫn đọc DB api.'
    FROM tnenglish_vocabulary.dbo.categories AS c
    WHERE NOT EXISTS (
        SELECT 1
        FROM tnenglish_vocabulary.dbo.vocabulary_category_source_map AS m
        WHERE m.vocabulary_category_id = c.id
    );

    PRINT N'[COPY] vocabulary_sets — cột additive dùng default, không bịa grouping.';
    SET IDENTITY_INSERT tnenglish_vocabulary.dbo.vocabulary_sets ON;
    INSERT INTO tnenglish_vocabulary.dbo.vocabulary_sets
        (id, name, slug, description, thumbnail_url, level, access_level, display_order,
         is_published, created_at, updated_at)
    SELECT s.id, s.name, s.slug, s.description, s.thumbnail_url, s.level, s.access_level,
           s.display_order, s.is_published, s.created_at, s.updated_at
    FROM tnenglish.dbo.vocabulary_sets AS s
    WHERE NOT EXISTS (
        SELECT 1 FROM tnenglish_vocabulary.dbo.vocabulary_sets AS t WHERE t.id = s.id
    );
    SET IDENTITY_INSERT tnenglish_vocabulary.dbo.vocabulary_sets OFF;

    INSERT INTO tnenglish_vocabulary.dbo.vocabulary_set_categories (vocabulary_set_id, category_id)
    SELECT s.vocabulary_set_id, s.category_id
    FROM tnenglish.dbo.vocabulary_set_categories AS s
    WHERE NOT EXISTS (
        SELECT 1
        FROM tnenglish_vocabulary.dbo.vocabulary_set_categories AS t
        WHERE t.vocabulary_set_id = s.vocabulary_set_id AND t.category_id = s.category_id
    );

    PRINT N'[COPY] word_sets.';
    SET IDENTITY_INSERT tnenglish_vocabulary.dbo.word_sets ON;
    INSERT INTO tnenglish_vocabulary.dbo.word_sets
        (id, name, description, vocabulary_set_id, display_order, created_at, updated_at)
    SELECT s.id, s.name, s.description, s.vocabulary_set_id, s.display_order, s.created_at, s.updated_at
    FROM tnenglish.dbo.word_sets AS s
    WHERE NOT EXISTS (
        SELECT 1 FROM tnenglish_vocabulary.dbo.word_sets AS t WHERE t.id = s.id
    );
    SET IDENTITY_INSERT tnenglish_vocabulary.dbo.word_sets OFF;

    PRINT N'[COPY] vocabularies. Không copy accepted_answers vì nguồn chưa có cột này.';
    SET IDENTITY_INSERT tnenglish_vocabulary.dbo.vocabularies ON;
    INSERT INTO tnenglish_vocabulary.dbo.vocabularies
        (id, word, meaning, pronunciation, example_sentence, audio_url, image_url,
         part_of_speech, level, word_set_id, created_at, updated_at)
    SELECT s.id, s.word, s.meaning, s.pronunciation, s.example_sentence, s.audio_url, s.image_url,
           s.part_of_speech, s.level, s.word_set_id, s.created_at, s.updated_at
    FROM tnenglish.dbo.vocabularies AS s
    WHERE NOT EXISTS (
        SELECT 1 FROM tnenglish_vocabulary.dbo.vocabularies AS t WHERE t.id = s.id
    );
    SET IDENTITY_INSERT tnenglish_vocabulary.dbo.vocabularies OFF;

    PRINT N'[COPY] user_vocabulary_progress. scheduler_version mặc định LEGACY_SM2, không recompute lịch.';
    SET IDENTITY_INSERT tnenglish_vocabulary.dbo.user_vocabulary_progress ON;
    INSERT INTO tnenglish_vocabulary.dbo.user_vocabulary_progress
        (id, user_id, vocabulary_id, status, ease_factor, interval_days, repetitions,
         last_reviewed_at, next_review_at, total_correct, total_incorrect, created_at, updated_at)
    SELECT s.id, s.user_id, s.vocabulary_id, s.status, s.ease_factor, s.interval_days, s.repetitions,
           s.last_reviewed_at, s.next_review_at, s.total_correct, s.total_incorrect, s.created_at, s.updated_at
    FROM tnenglish.dbo.user_vocabulary_progress AS s
    WHERE NOT EXISTS (
        SELECT 1 FROM tnenglish_vocabulary.dbo.user_vocabulary_progress AS t WHERE t.id = s.id
    );
    SET IDENTITY_INSERT tnenglish_vocabulary.dbo.user_vocabulary_progress OFF;

    -- Reseed về max ID hiện có để insert mới không đè ID đã copy.
    DBCC CHECKIDENT (N'tnenglish_vocabulary.dbo.categories', RESEED);
    DBCC CHECKIDENT (N'tnenglish_vocabulary.dbo.vocabulary_sets', RESEED);
    DBCC CHECKIDENT (N'tnenglish_vocabulary.dbo.word_sets', RESEED);
    DBCC CHECKIDENT (N'tnenglish_vocabulary.dbo.vocabularies', RESEED);
    DBCC CHECKIDENT (N'tnenglish_vocabulary.dbo.user_vocabulary_progress', RESEED);

    COMMIT TRANSACTION;
    PRINT N'[XONG] Copy idempotent đã commit. Nguồn tnenglish không bị ghi.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

PRINT N'[XAC MINH] So count sau copy. Lệch là blocker, không được bật writer.';
SELECT
    (SELECT COUNT(*) FROM tnenglish.dbo.categories) AS source_categories,
    (SELECT COUNT(*) FROM tnenglish_vocabulary.dbo.categories) AS target_categories,
    (SELECT COUNT(*) FROM tnenglish.dbo.vocabulary_sets) AS source_collections,
    (SELECT COUNT(*) FROM tnenglish_vocabulary.dbo.vocabulary_sets) AS target_collections,
    (SELECT COUNT(*) FROM tnenglish.dbo.word_sets) AS source_word_sets,
    (SELECT COUNT(*) FROM tnenglish_vocabulary.dbo.word_sets) AS target_word_sets,
    (SELECT COUNT(*) FROM tnenglish.dbo.vocabularies) AS source_words,
    (SELECT COUNT(*) FROM tnenglish_vocabulary.dbo.vocabularies) AS target_words,
    (SELECT COUNT(*) FROM tnenglish.dbo.user_vocabulary_progress) AS source_progress,
    (SELECT COUNT(*) FROM tnenglish_vocabulary.dbo.user_vocabulary_progress) AS target_progress,
    (SELECT COUNT(*) FROM tnenglish_vocabulary.dbo.user_vocabulary_progress WHERE scheduler_version <> N'LEGACY_SM2') AS non_legacy_scheduler;
GO

-- ----------------------------------------------------------------------------------------------------
-- KHÔNG có DELETE/DROP trong file này.
-- Bản nháp trước từng xóa toàn bộ catalog/progress đích chỉ vì outbox rỗng. Điều đó sai:
-- outbox rỗng không chứng minh chưa có ghi admin, media, session hay progress.
-- Không xóa dòng không liên quan. Hoàn tác dữ liệu đã copy không nằm trong rehearsal INSERT.
-- Nếu cần gỡ schema rỗng, dùng 023 và chỉ khi mọi bảng liên quan có 0 dòng.
-- Đối soát cuối sau khi nguồn thay đổi thuộc E8, không dùng 021.
-- ----------------------------------------------------------------------------------------------------
PRINT N'[ROLLBACK] 021 không xóa dữ liệu. Không dùng file này làm resync.';
GO
