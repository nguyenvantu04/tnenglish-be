-- ====================================================================================================
-- DATABASE CHANGELOG: CHG-005_add_named_fk_constraints.sql
-- Dự án: TnEnglish (English Learning Platform)
-- Database: Microsoft SQL Server (tnenglish)
-- Ngày: 2026-10-20
-- Change ID: CHG-005
-- Phạm vi: Chuẩn hoá TÊN Foreign Key constraint theo quy ước fk_<table>_<referenced_table>.
--          Không xoá cột / không tạo index (phần đó thuộc CHG-003:
--          003_hard_delete_drop_revoked_at_and_add_fk_indexes.sql).
-- Loại: schema (DDL constraint rename; không thay đổi dữ liệu)
-- Lý do: JPA entity đã khai báo @ForeignKey(name = "..."), nhưng Hibernate ddl-auto=update không đổi tên
--        các FK đã tồn tại. Cần drop/recreate constraint để tên trong DB khớp với Entity, tránh tên
--        tự sinh khó audit và khác nhau giữa các môi trường.
-- Code liên quan:
--   entity/Vocabulary.java, WordSet.java, VocabularySet.java, DictationSentence.java,
--   DictationResult.java, UserVocabularyProgress.java
-- Số dòng dữ liệu ảnh hưởng: 0 (chỉ DDL). Số FK constraint thay đổi: 9.
-- BREAKING: Không phá vỡ dữ liệu, nhưng là thay đổi schema; cần chạy trong cửa sổ bảo trì vì
--           việc drop/recreate FK sẽ khoá bảng trong thời gian ngắn.
-- ====================================================================================================

USE tnenglish;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

-- ====================================================================================================
-- BƯỚC 1: BACKUP TÊN FK HIỆN CÓ (PRE-IMAGE)
-- Lưu lại tên constraint cũ để rollback chính xác.
-- ====================================================================================================

IF OBJECT_ID('dbo._chg005_fk_name_backup', 'U') IS NULL
BEGIN
    CREATE TABLE dbo._chg005_fk_name_backup
    (
        parent_table      sysname NOT NULL,
        parent_column     sysname NOT NULL,
        referenced_table  sysname NOT NULL,
        referenced_column sysname NOT NULL,
        fk_name           sysname NOT NULL,
        captured_at       datetime2(6) NOT NULL
            CONSTRAINT df_chg005_fk_name_captured_at DEFAULT SYSUTCDATETIME()
    );
END

INSERT INTO dbo._chg005_fk_name_backup
    (parent_table, parent_column, referenced_table, referenced_column, fk_name)
SELECT t.name, pc.name, rt.name, rc.name, fk.name
FROM sys.foreign_keys fk
JOIN sys.foreign_key_columns fkc
    ON fkc.constraint_object_id = fk.object_id
JOIN sys.tables t
    ON t.object_id = fk.parent_object_id
JOIN sys.tables rt
    ON rt.object_id = fk.referenced_object_id
JOIN sys.columns pc
    ON pc.object_id = fkc.parent_object_id AND pc.column_id = fkc.parent_column_id
JOIN sys.columns rc
    ON rc.object_id = fkc.referenced_object_id AND rc.column_id = fkc.referenced_column_id
WHERE (
        (t.name = 'vocabularies'              AND pc.name = 'word_set_id')
     OR (t.name = 'word_sets'                 AND pc.name = 'vocabulary_set_id')
     OR (t.name = 'dictation_sentences'       AND pc.name = 'lesson_id')
     OR (t.name = 'dictation_results'         AND pc.name IN ('user_id', 'sentence_id'))
     OR (t.name = 'user_vocabulary_progress'  AND pc.name IN ('user_id', 'vocabulary_id'))
     OR (t.name = 'vocabulary_set_categories' AND pc.name IN ('vocabulary_set_id', 'category_id'))
      )
  AND NOT EXISTS (
        SELECT 1
        FROM dbo._chg005_fk_name_backup b
        WHERE b.fk_name = fk.name
      );

SELECT parent_table, parent_column, referenced_table, referenced_column, fk_name
FROM dbo._chg005_fk_name_backup
ORDER BY parent_table, parent_column;
GO

-- ====================================================================================================
-- BƯỚC 2: DROP FK CŨ + TẠO LẠI VỚI TÊN CHUẨN (TRONG TRANSACTION)
-- ====================================================================================================

BEGIN TRANSACTION;

DECLARE @dropFks nvarchar(max) = N'';

SELECT @dropFks = @dropFks
    + N'ALTER TABLE ' + QUOTENAME(OBJECT_SCHEMA_NAME(fk.parent_object_id))
    + N'.' + QUOTENAME(t.name)
    + N' DROP CONSTRAINT ' + QUOTENAME(fk.name) + N';' + CHAR(13)
FROM sys.foreign_keys fk
JOIN sys.tables t
    ON t.object_id = fk.parent_object_id
JOIN sys.foreign_key_columns fkc
    ON fkc.constraint_object_id = fk.object_id
JOIN sys.columns c
    ON c.object_id = fkc.parent_object_id AND c.column_id = fkc.parent_column_id
WHERE (t.name = 'vocabularies'              AND c.name = 'word_set_id')
   OR (t.name = 'word_sets'                 AND c.name = 'vocabulary_set_id')
   OR (t.name = 'dictation_sentences'       AND c.name = 'lesson_id')
   OR (t.name = 'dictation_results'         AND c.name IN ('user_id', 'sentence_id'))
   OR (t.name = 'user_vocabulary_progress'  AND c.name IN ('user_id', 'vocabulary_id'))
   OR (t.name = 'vocabulary_set_categories' AND c.name IN ('vocabulary_set_id', 'category_id'));

IF @dropFks <> N''
    EXEC sp_executesql @dropFks;

ALTER TABLE dbo.word_sets WITH CHECK
    ADD CONSTRAINT fk_word_sets_vocabulary_set
    FOREIGN KEY (vocabulary_set_id) REFERENCES dbo.vocabulary_sets (id);

ALTER TABLE dbo.vocabularies WITH CHECK
    ADD CONSTRAINT fk_vocabularies_word_set
    FOREIGN KEY (word_set_id) REFERENCES dbo.word_sets (id);

ALTER TABLE dbo.dictation_sentences WITH CHECK
    ADD CONSTRAINT fk_dictation_sentences_lesson
    FOREIGN KEY (lesson_id) REFERENCES dbo.dictation_lessons (id);

ALTER TABLE dbo.dictation_results WITH CHECK
    ADD CONSTRAINT fk_dictation_results_user
    FOREIGN KEY (user_id) REFERENCES dbo.users (id);

ALTER TABLE dbo.dictation_results WITH CHECK
    ADD CONSTRAINT fk_dictation_results_sentence
    FOREIGN KEY (sentence_id) REFERENCES dbo.dictation_sentences (id);

ALTER TABLE dbo.user_vocabulary_progress WITH CHECK
    ADD CONSTRAINT fk_uvp_user
    FOREIGN KEY (user_id) REFERENCES dbo.users (id);

ALTER TABLE dbo.user_vocabulary_progress WITH CHECK
    ADD CONSTRAINT fk_uvp_vocabulary
    FOREIGN KEY (vocabulary_id) REFERENCES dbo.vocabularies (id);

ALTER TABLE dbo.vocabulary_set_categories WITH CHECK
    ADD CONSTRAINT fk_vsc_vocabulary_set
    FOREIGN KEY (vocabulary_set_id) REFERENCES dbo.vocabulary_sets (id);

ALTER TABLE dbo.vocabulary_set_categories WITH CHECK
    ADD CONSTRAINT fk_vsc_category
    FOREIGN KEY (category_id) REFERENCES dbo.categories (id);

COMMIT TRANSACTION;
GO

-- ====================================================================================================
-- BƯỚC 3: XÁC MINH
-- ====================================================================================================

-- 3.1 Tên FK mới (kỳ vọng: 9 dòng)
SELECT name AS fk_name,
       OBJECT_NAME(parent_object_id)  AS parent_table,
       OBJECT_NAME(referenced_object_id) AS referenced_table
FROM sys.foreign_keys
WHERE name IN ('fk_word_sets_vocabulary_set', 'fk_vocabularies_word_set',
               'fk_dictation_sentences_lesson', 'fk_dictation_results_user',
               'fk_dictation_results_sentence', 'fk_uvp_user', 'fk_uvp_vocabulary',
               'fk_vsc_vocabulary_set', 'fk_vsc_category')
ORDER BY parent_table, fk_name;

-- 3.2 Không còn FK cũ trên các cột mục tiêu (kỳ vọng: 0 dòng)
SELECT fk.name AS old_fk_name,
       OBJECT_NAME(fk.parent_object_id) AS parent_table
FROM sys.foreign_keys fk
JOIN sys.foreign_key_columns fkc
    ON fkc.constraint_object_id = fk.object_id
JOIN sys.columns c
    ON c.object_id = fkc.parent_object_id AND c.column_id = fkc.parent_column_id
WHERE fk.name NOT IN ('fk_word_sets_vocabulary_set', 'fk_vocabularies_word_set',
                      'fk_dictation_sentences_lesson', 'fk_dictation_results_user',
                      'fk_dictation_results_sentence', 'fk_uvp_user', 'fk_uvp_vocabulary',
                      'fk_vsc_vocabulary_set', 'fk_vsc_category')
  AND (
        (OBJECT_NAME(fk.parent_object_id) = 'vocabularies'              AND c.name = 'word_set_id')
     OR (OBJECT_NAME(fk.parent_object_id) = 'word_sets'                 AND c.name = 'vocabulary_set_id')
     OR (OBJECT_NAME(fk.parent_object_id) = 'dictation_sentences'       AND c.name = 'lesson_id')
     OR (OBJECT_NAME(fk.parent_object_id) = 'dictation_results'         AND c.name IN ('user_id', 'sentence_id'))
     OR (OBJECT_NAME(fk.parent_object_id) = 'user_vocabulary_progress'  AND c.name IN ('user_id', 'vocabulary_id'))
     OR (OBJECT_NAME(fk.parent_object_id) = 'vocabulary_set_categories' AND c.name IN ('vocabulary_set_id', 'category_id'))
      );

-- 3.3 FK đều đang tin cậy (is_disabled = 0, is_not_trusted = 0; kỳ vọng: 9 dòng)
SELECT name AS fk_name, is_disabled, is_not_trusted
FROM sys.foreign_keys
WHERE name IN ('fk_word_sets_vocabulary_set', 'fk_vocabularies_word_set',
               'fk_dictation_sentences_lesson', 'fk_dictation_results_user',
               'fk_dictation_results_sentence', 'fk_uvp_user', 'fk_uvp_vocabulary',
               'fk_vsc_vocabulary_set', 'fk_vsc_category')
ORDER BY name;
GO

-- ====================================================================================================
-- BƯỚC 4: ROLLBACK
-- Khôi phục đúng tên FK cũ đã lưu ở bảng backup.
-- ====================================================================================================
/*
BEGIN TRANSACTION;

DECLARE @dropNamedFks nvarchar(max) = N'';
SELECT @dropNamedFks = @dropNamedFks
    + N'ALTER TABLE ' + QUOTENAME(OBJECT_SCHEMA_NAME(parent_object_id))
    + N'.' + QUOTENAME(OBJECT_NAME(parent_object_id))
    + N' DROP CONSTRAINT ' + QUOTENAME(name) + N';' + CHAR(13)
FROM sys.foreign_keys
WHERE name IN ('fk_word_sets_vocabulary_set', 'fk_vocabularies_word_set',
               'fk_dictation_sentences_lesson', 'fk_dictation_results_user',
               'fk_dictation_results_sentence', 'fk_uvp_user', 'fk_uvp_vocabulary',
               'fk_vsc_vocabulary_set', 'fk_vsc_category');
IF @dropNamedFks <> N''
    EXEC sp_executesql @dropNamedFks;

DECLARE @restoreFks nvarchar(max) = N'';
SELECT @restoreFks = @restoreFks
    + N'ALTER TABLE dbo.' + QUOTENAME(parent_table)
    + N' WITH CHECK ADD CONSTRAINT ' + QUOTENAME(fk_name)
    + N' FOREIGN KEY (' + QUOTENAME(parent_column) + N')'
    + N' REFERENCES dbo.' + QUOTENAME(referenced_table)
    + N'(' + QUOTENAME(referenced_column) + N');' + CHAR(13)
FROM dbo._chg005_fk_name_backup;
IF @restoreFks <> N''
    EXEC sp_executesql @restoreFks;

COMMIT TRANSACTION;

-- Sau khi rollback thành công có thể xoá bảng backup:
-- DROP TABLE dbo._chg005_fk_name_backup;
*/
GO
