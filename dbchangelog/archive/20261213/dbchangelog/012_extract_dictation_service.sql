-- ====================================================================================================
-- DATABASE CHANGELOG: 012_extract_dictation_service.sql
-- Dự án: TnEnglish (English Learning Platform)
-- Database: Microsoft SQL Server (tnenglish → tnenglish_dictation)
-- Mục đích: Tách 3 bảng dictation_lessons / dictation_sentences / dictation_results sang
--          DATABASE RIÊNG tnenglish_dictation cho dictation-service (port 8084) —
--          service giờ là full service (web + worker gộp chung JVM, pattern shadowing).
-- Bối cảnh: api không còn domain dictation; bảng categories vẫn thuộc api nên
--          dictation_lessons.category_id chuyển thành tham chiếu thuần (không FK).
-- ⚠ BREAKING: DROP FK + RENAME bảng dictation_* trong tnenglish.
-- Ngày thực hiện: 2026-10-25
-- ====================================================================================================

USE tnenglish;
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 1: TẠO DATABASE tnenglish_dictation (nếu chưa có)
-- ----------------------------------------------------------------------------------------------------
IF DB_ID('tnenglish_dictation') IS NULL
BEGIN
    PRINT N'[TAO DB] Tạo database tnenglish_dictation';
    CREATE DATABASE tnenglish_dictation;
END
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 2: TẠO 3 BẢNG trong tnenglish_dictation (schema mirror entity; ddl-auto hiệu chỉnh phần lệch nhỏ)
-- ----------------------------------------------------------------------------------------------------
USE tnenglish_dictation;
GO

IF OBJECT_ID('dbo.dictation_lessons', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.dictation_lessons (
        id            BIGINT IDENTITY(1,1) NOT NULL,
        title         NVARCHAR(255) NOT NULL,
        description   NVARCHAR(1000) NULL,
        youtube_url   NVARCHAR(500)  NOT NULL,
        audio_url     NVARCHAR(500)  NULL,
        thumbnail_url NVARCHAR(500)  NULL,
        level         NVARCHAR(20)   NULL,
        status        NVARCHAR(20)   NOT NULL,
        -- Tham chiếu thuần categories.id (api sở hữu categories) — KHÔNG FK chéo service.
        category_id   BIGINT         NULL,
        created_by    NVARCHAR(36)   NULL,
        created_at    DATETIME2      NULL,
        updated_at    DATETIME2      NULL,
        CONSTRAINT PK_dictation_lessons PRIMARY KEY (id)
    );
    CREATE INDEX IX_dictation_lessons_status ON dbo.dictation_lessons (status);
    PRINT N'[TAO BANG] dictation_lessons';
END
GO

IF OBJECT_ID('dbo.dictation_sentences', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.dictation_sentences (
        id           BIGINT IDENTITY(1,1) NOT NULL,
        lesson_id    BIGINT        NOT NULL,
        order_index  INT           NOT NULL,
        start_time   FLOAT         NOT NULL,
        end_time     FLOAT         NOT NULL,
        audio_url    NVARCHAR(500) NULL,
        transcript   NVARCHAR(2000) NOT NULL,
        word_timings NVARCHAR(MAX) NULL,
        created_at   DATETIME2     NULL,
        CONSTRAINT PK_dictation_sentences PRIMARY KEY (id),
        CONSTRAINT FK_dictation_sentences_lesson FOREIGN KEY (lesson_id)
            REFERENCES dbo.dictation_lessons (id)
    );
    CREATE INDEX IX_dictation_sentences_lesson_id ON dbo.dictation_sentences (lesson_id);
    PRINT N'[TAO BANG] dictation_sentences';
END
GO

IF OBJECT_ID('dbo.dictation_results', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.dictation_results (
        id           BIGINT IDENTITY(1,1) NOT NULL,
        -- Tham chiếu thuần users.id (auth-service sở hữu users) — không FK.
        user_id      NVARCHAR(255) NOT NULL,
        sentence_id  BIGINT        NOT NULL,
        user_answer  NVARCHAR(2000) NOT NULL,
        accuracy     FLOAT         NOT NULL,
        assisted     BIT           NOT NULL,
        completed_at DATETIME2     NULL,
        CONSTRAINT PK_dictation_results PRIMARY KEY (id),
        CONSTRAINT FK_dictation_results_sentence FOREIGN KEY (sentence_id)
            REFERENCES dbo.dictation_sentences (id)
    );
    CREATE INDEX IX_dictation_results_sentence_id ON dbo.dictation_results (sentence_id);
    CREATE INDEX IX_dictation_results_user_id ON dbo.dictation_results (user_id);
    PRINT N'[TAO BANG] dictation_results';
END
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 3: DI CHUYỂN DỮ LIỆU (chạy khi bên đích trống và bảng nguồn còn tồn tại)
-- ----------------------------------------------------------------------------------------------------
USE tnenglish_dictation;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.dictation_lessons) AND OBJECT_ID('tnenglish.dbo.dictation_lessons','U') IS NOT NULL
BEGIN
    BEGIN TRANSACTION;
    SET IDENTITY_INSERT dbo.dictation_lessons ON;
    INSERT INTO dbo.dictation_lessons (id, title, description, youtube_url, audio_url, thumbnail_url, level, status, category_id, created_by, created_at, updated_at)
    SELECT id, title, description, youtube_url, audio_url, thumbnail_url, level, status, category_id, created_by, created_at, updated_at
    FROM tnenglish.dbo.dictation_lessons;
    SET IDENTITY_INSERT dbo.dictation_lessons OFF;
    COMMIT TRANSACTION;
    PRINT N'[COPY] dictation_lessons';
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.dictation_sentences) AND OBJECT_ID('tnenglish.dbo.dictation_sentences','U') IS NOT NULL
BEGIN
    BEGIN TRANSACTION;
    SET IDENTITY_INSERT dbo.dictation_sentences ON;
    INSERT INTO dbo.dictation_sentences (id, lesson_id, order_index, start_time, end_time, audio_url, transcript, word_timings, created_at)
    SELECT id, lesson_id, order_index, start_time, end_time, audio_url, transcript, word_timings, created_at
    FROM tnenglish.dbo.dictation_sentences;
    SET IDENTITY_INSERT dbo.dictation_sentences OFF;
    COMMIT TRANSACTION;
    PRINT N'[COPY] dictation_sentences';
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.dictation_results) AND OBJECT_ID('tnenglish.dbo.dictation_results','U') IS NOT NULL
BEGIN
    BEGIN TRANSACTION;
    SET IDENTITY_INSERT dbo.dictation_results ON;
    INSERT INTO dbo.dictation_results (id, user_id, sentence_id, user_answer, accuracy, assisted, completed_at)
    SELECT id, user_id, sentence_id, user_answer, accuracy, assisted, completed_at
    FROM tnenglish.dbo.dictation_results;
    SET IDENTITY_INSERT dbo.dictation_results OFF;
    COMMIT TRANSACTION;
    PRINT N'[COPY] dictation_results';
END
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 4: TRONG tnenglish — DROP FK giữa các bảng dictation (chúng sẽ rename)
-- ----------------------------------------------------------------------------------------------------
USE tnenglish;
GO

DECLARE @fk_name NVARCHAR(256), @sql NVARCHAR(1000);
DECLARE fk_cursor CURSOR FOR
    SELECT fk.name
    FROM sys.foreign_keys fk
    WHERE fk.referenced_object_id IN (OBJECT_ID('dbo.dictation_lessons'), OBJECT_ID('dbo.dictation_sentences'), OBJECT_ID('dbo.dictation_results'));
OPEN fk_cursor;
FETCH NEXT FROM fk_cursor INTO @fk_name;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @sql = N'ALTER TABLE dbo.' +
        (SELECT OBJECT_NAME(parent_object_id) FROM sys.foreign_keys WHERE name = @fk_name) +
        N' DROP CONSTRAINT ' + QUOTENAME(@fk_name);
    PRINT N'[DROP FK] ' + @sql;
    EXEC sp_executesql @sql;
    FETCH NEXT FROM fk_cursor INTO @fk_name;
END
CLOSE fk_cursor;
DEALLOCATE fk_cursor;
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 5: RENAME 3 bảng cũ thành backup (điều kiện: số dòng khớp)
-- ----------------------------------------------------------------------------------------------------
USE tnenglish;
GO

DECLARE @srcL BIGINT, @dstL BIGINT, @srcS BIGINT, @dstS BIGINT, @srcR BIGINT, @dstR BIGINT;
SELECT @srcL = COUNT(*) FROM dbo.dictation_lessons;
SELECT @dstL = COUNT(*) FROM tnenglish_dictation.dbo.dictation_lessons;
IF @srcL = @dstL AND OBJECT_ID('dbo.dictation_lessons','U') IS NOT NULL
BEGIN
    EXEC sp_rename 'dbo.dictation_lessons', 'zz_migrated_dictation_lessons_backup';
    PRINT N'[RENAME] dictation_lessons → backup';
END
ELSE PRINT N'[CANH BAO] dictation_lessons khong khop (nguon/dich), chua rename.';

SELECT @srcS = COUNT(*) FROM dbo.dictation_sentences;
SELECT @dstS = COUNT(*) FROM tnenglish_dictation.dbo.dictation_sentences;
IF @srcS = @dstS AND OBJECT_ID('dbo.dictation_sentences','U') IS NOT NULL
BEGIN
    EXEC sp_rename 'dbo.dictation_sentences', 'zz_migrated_dictation_sentences_backup';
    PRINT N'[RENAME] dictation_sentences → backup';
END

SELECT @srcR = COUNT(*) FROM dbo.dictation_results;
SELECT @dstR = COUNT(*) FROM tnenglish_dictation.dbo.dictation_results;
IF @srcR = @dstR AND OBJECT_ID('dbo.dictation_results','U') IS NOT NULL
BEGIN
    EXEC sp_rename 'dbo.dictation_results', 'zz_migrated_dictation_results_backup';
    PRINT N'[RENAME] dictation_results → backup';
END
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 6: XÁC MINH
-- ----------------------------------------------------------------------------------------------------
SELECT
    (SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_lessons)  AS lessons_moi,
    (SELECT COUNT(*) FROM tnenglish.dbo.zz_migrated_dictation_lessons_backup)  AS lessons_cu,
    (SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_sentences) AS sentences_moi,
    (SELECT COUNT(*) FROM tnenglish.dbo.zz_migrated_dictation_sentences_backup) AS sentences_cu,
    (SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_results)  AS results_moi,
    (SELECT COUNT(*) FROM tnenglish.dbo.zz_migrated_dictation_results_backup)  AS results_cu;

SELECT name FROM sys.tables WHERE name LIKE 'zz_migrated%';
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 7: ROLLBACK (chạy tay — phải dừng dictation-service trước)
-- ----------------------------------------------------------------------------------------------------
-- USE tnenglish;
-- BEGIN TRANSACTION;
-- IF OBJECT_ID('dbo.zz_migrated_dictation_lessons_backup','U') IS NOT NULL
--     EXEC sp_rename 'dbo.zz_migrated_dictation_lessons_backup', 'dictation_lessons';
-- IF OBJECT_ID('dbo.zz_migrated_dictation_sentences_backup','U') IS NOT NULL
--     EXEC sp_rename 'dbo.zz_migrated_dictation_sentences_backup', 'dictation_sentences';
-- IF OBJECT_ID('dbo.zz_migrated_dictation_results_backup','U') IS NOT NULL
--     EXEC sp_rename 'dbo.zz_migrated_dictation_results_backup', 'dictation_results';
-- IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'fk_dictation_sentences_lesson')
--     ALTER TABLE dbo.dictation_sentences ADD CONSTRAINT fk_dictation_sentences_lesson
--         FOREIGN KEY (lesson_id) REFERENCES dbo.dictation_lessons(id);
-- IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'fk_dictation_results_sentence')
--     ALTER TABLE dbo.dictation_results ADD CONSTRAINT fk_dictation_results_sentence
--         FOREIGN KEY (sentence_id) REFERENCES dbo.dictation_sentences(id);
-- COMMIT TRANSACTION;
-- -- USE master; DROP DATABASE tnenglish_dictation;  -- (tùy chọn, mất dữ liệu bên mới)
