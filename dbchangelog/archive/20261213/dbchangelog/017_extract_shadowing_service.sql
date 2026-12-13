-- ====================================================================================================
-- DATABASE CHANGELOG: 017_extract_shadowing_service.sql
-- Dự án: TnEnglish (English Learning Platform)
-- Database: Microsoft SQL Server (tnenglish → tnenglish_shadowing)
-- Mục đích: Tách bảng shadowing_attempts sang DATABASE RIÊNG tnenglish_shadowing cho
--          shadowing-service (port 8082) — hoàn tất bước cuối của thiết kế đã tuyên bố trong
--          dbchangelog/010 ("shadowing-service sở hữu riêng bảng này").
-- Bối cảnh: 011 đã tách auth (tnenglish_auth), 012/013 đã tách dictation (tnenglish_dictation).
--          shadowing_attempts là bảng cuối cùng còn nằm nhầm trong DB của api, dù:
--            - Không có FK nào trỏ tới (chỉ tham chiếu thuần user_id / lesson_id / sentence_id).
--            - Không service nào khác (api, dictation, auth) đọc/ghi bảng này.
--          Sau khi tách: 4 service / 4 database, mỗi service sở hữu schema của mình.
-- ⚠ BREAKING: RENAME bảng shadowing_attempts trong tnenglish thành zz_migrated_shadowing_attempts_backup.
--          Phải cập nhật spring.datasource.url của shadowing-service sang tnenglish_shadowing
--          NGAY sau khi chạy script (xem docs/shadowing/RUN_LOCAL.md mục 2).
-- Ngày thực hiện: 2026-10-29
-- ====================================================================================================

USE master;
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 1: TẠO DATABASE tnenglish_shadowing (nếu chưa có)
-- ----------------------------------------------------------------------------------------------------
IF DB_ID('tnenglish_shadowing') IS NULL
BEGIN
    PRINT N'[TAO DB] Tạo database tnenglish_shadowing';
    CREATE DATABASE tnenglish_shadowing;
END
ELSE
    PRINT N'[BO QUA] Database tnenglish_shadowing đã tồn tại.';
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 2: TẠO BẢNG shadowing_attempts trong tnenglish_shadowing
--   - Ưu tiên CLONE cấu trúc thật từ tnenglish (SELECT TOP 0 ... INTO) để không lệch với schema
--     hiện hữu do Hibernate ddl-auto đã mở rộng vài cột (audio_url, user_id, datetimeoffset...).
--   - Nếu bảng nguồn không còn (máy cài mới), dùng DDL tường minh bên dưới làm fallback.
--   - Bảng KHÔNG có FK chéo service: user_id → users.id (auth-service), lesson_id/sentence_id →
--     dictation_lessons/dictation_sentences (dictation-service) chỉ là tham chiếu thuần.
-- ----------------------------------------------------------------------------------------------------
USE tnenglish_shadowing;
GO

IF OBJECT_ID('dbo.shadowing_attempts', 'U') IS NULL
   AND OBJECT_ID('tnenglish.dbo.shadowing_attempts', 'U') IS NOT NULL
BEGIN
    PRINT N'[CLONE] Sao chép cấu trúc bảng từ tnenglish.dbo.shadowing_attempts';
    BEGIN TRANSACTION;

    -- SELECT INTO giữ nguyên kiểu cột, NOT NULL và thuộc tính IDENTITY của id.
    SELECT TOP (0) *
    INTO dbo.shadowing_attempts
    FROM tnenglish.dbo.shadowing_attempts;

    -- SELECT INTO không mang theo PK/index → bổ sung lại cho đúng thiết kế 010.
    ALTER TABLE dbo.shadowing_attempts
        ADD CONSTRAINT PK_shadowing_attempts PRIMARY KEY (id);

    COMMIT TRANSACTION;
END
ELSE IF OBJECT_ID('dbo.shadowing_attempts', 'U') IS NULL
BEGIN
    PRINT N'[TAO BANG] Không thấy bảng nguồn — tạo bảng theo DDL tường minh';
    BEGIN TRANSACTION;

    CREATE TABLE dbo.shadowing_attempts (
        -- Khoá chính tự tăng.
        id                    BIGINT IDENTITY(1,1)  NOT NULL,
        -- ID người dùng (khớp users.id bên auth-service) — tham chiếu thuần, KHÔNG FK.
        user_id               NVARCHAR(255)         NOT NULL,
        -- ID bài học / câu dictation — tham chiếu thuần sang dictation-service.
        lesson_id             BIGINT                NOT NULL,
        sentence_id           BIGINT                NOT NULL,
        -- Đường dẫn file ghi âm do shadowing-service tự serve: /shadowing/audio/{file}.
        audio_url             NVARCHAR(1000)        NOT NULL,
        mime_type             NVARCHAR(200)         NULL,
        duration_ms           INT                   NULL,
        -- PENDING | COMPLETED | FAILED.
        status                NVARCHAR(40)          NOT NULL,
        -- azure | whisper.
        scorer                NVARCHAR(40)          NULL,
        accuracy_score        FLOAT                 NULL,
        fluency_score         FLOAT                 NULL,
        completeness_score    FLOAT                 NULL,
        prosody_score         FLOAT                 NULL,
        transcribed_text      NVARCHAR(4000)        NULL,
        word_details          NVARCHAR(MAX)         NULL,
        error_message         NVARCHAR(1000)        NULL,
        created_at            DATETIMEOFFSET        NULL,
        scored_at             DATETIMEOFFSET        NULL,
        updated_at            DATETIMEOFFSET        NULL,

        CONSTRAINT PK_shadowing_attempts PRIMARY KEY (id)
    );

    COMMIT TRANSACTION;
END
ELSE
    PRINT N'[BO QUA] Bảng tnenglish_shadowing.dbo.shadowing_attempts đã tồn tại.';
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 3: BỔ SUNG INDEX (nếu thiếu) — phục vụ lịch sử theo (user, câu) và job dọn dẹp.
-- ----------------------------------------------------------------------------------------------------
USE tnenglish_shadowing;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE name = 'IX_shadowing_attempts_user_sentence'
                 AND object_id = OBJECT_ID('dbo.shadowing_attempts'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_shadowing_attempts_user_sentence
        ON dbo.shadowing_attempts (user_id, sentence_id)
        INCLUDE (created_at, status, accuracy_score);
    PRINT N'[INDEX] IX_shadowing_attempts_user_sentence';
END

IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE name = 'IX_shadowing_attempts_status_created'
                 AND object_id = OBJECT_ID('dbo.shadowing_attempts'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_shadowing_attempts_status_created
        ON dbo.shadowing_attempts (status, created_at);
    PRINT N'[INDEX] IX_shadowing_attempts_status_created';
END
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 4: DI CHUYỂN DỮ LIỆU (chỉ chạy khi bên đích đang trống)
--   Danh sách cột sinh động từ bảng đích để an toàn nếu schema có thêm cột về sau.
--   IDENTITY_INSERT để giữ nguyên id (FE/lịch sử đang tham chiếu tới id cũ).
-- ----------------------------------------------------------------------------------------------------
USE tnenglish_shadowing;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.shadowing_attempts)
   AND OBJECT_ID('tnenglish.dbo.shadowing_attempts', 'U') IS NOT NULL
BEGIN
    DECLARE @cols NVARCHAR(MAX);

    -- STRING_AGG (SQL Server 2017+) — tránh phụ thuộc XML/QUOTED_IDENTIFIER khi chạy bằng sqlcmd.
    SELECT @cols = STRING_AGG(QUOTENAME(c.name), ',') WITHIN GROUP (ORDER BY c.column_id)
    FROM sys.columns c
    WHERE c.object_id = OBJECT_ID('dbo.shadowing_attempts');

    BEGIN TRANSACTION;

    SET IDENTITY_INSERT dbo.shadowing_attempts ON;

    DECLARE @sql NVARCHAR(MAX) = N'INSERT INTO dbo.shadowing_attempts (' + @cols + N') '
                               + N'SELECT ' + @cols + N' FROM tnenglish.dbo.shadowing_attempts;';
    EXEC sp_executesql @sql;

    SET IDENTITY_INSERT dbo.shadowing_attempts OFF;

    COMMIT TRANSACTION;
    PRINT N'[COPY] shadowing_attempts → tnenglish_shadowing';
END
ELSE
    PRINT N'[BO QUA] Bên đích đã có dữ liệu hoặc không còn bảng nguồn — không copy.';
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 5: RENAME bảng cũ trong tnenglish thành backup (chỉ khi số dòng khớp)
--   Giữ lại 1 bản backup để đối chiếu/rollback, đúng pattern 011 và 012.
-- ----------------------------------------------------------------------------------------------------
USE tnenglish;
GO

DECLARE @src BIGINT = 0, @dst BIGINT = 0;

IF OBJECT_ID('dbo.shadowing_attempts', 'U') IS NOT NULL
    SELECT @src = COUNT(*) FROM dbo.shadowing_attempts;
IF OBJECT_ID('tnenglish_shadowing.dbo.shadowing_attempts', 'U') IS NOT NULL
    SELECT @dst = COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_attempts;

IF @src = @dst
   AND OBJECT_ID('dbo.shadowing_attempts', 'U') IS NOT NULL
   AND OBJECT_ID('dbo.zz_migrated_shadowing_attempts_backup', 'U') IS NULL
BEGIN
    BEGIN TRANSACTION;
    EXEC sp_rename 'dbo.shadowing_attempts', 'zz_migrated_shadowing_attempts_backup';
    COMMIT TRANSACTION;
    PRINT N'[RENAME] shadowing_attempts → zz_migrated_shadowing_attempts_backup';
END
ELSE
    PRINT N'[CANH BAO] Không rename: số dòng lệch, bảng nguồn không còn, hoặc backup đã tồn tại.';
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 6: XÁC MINH (VERIFICATION QUERIES)
-- ----------------------------------------------------------------------------------------------------

-- 6.1. Số dòng bên mới vs bên backup phải bằng nhau.
SELECT
    (SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_attempts)          AS dong_db_moi,
    (SELECT COUNT(*) FROM tnenglish.dbo.zz_migrated_shadowing_attempts_backup) AS dong_backup_cu;

-- 6.2. Cấu trúc cột bên DB mới.
SELECT c.name AS column_name, t.name AS data_type, c.max_length, c.is_nullable, c.is_identity
FROM tnenglish_shadowing.sys.columns c
         JOIN tnenglish_shadowing.sys.types t ON t.user_type_id = c.user_type_id
WHERE c.object_id = OBJECT_ID('tnenglish_shadowing.dbo.shadowing_attempts')
ORDER BY c.column_id;

-- 6.3. Index + PK bên DB mới.
SELECT i.name AS index_name, i.type_desc, i.is_primary_key
FROM tnenglish_shadowing.sys.indexes i
WHERE i.object_id = OBJECT_ID('tnenglish_shadowing.dbo.shadowing_attempts')
  AND i.name IS NOT NULL;

-- 6.4. Không còn bảng shadowing_attempts "sống" trong tnenglish (chỉ còn bản backup).
SELECT name AS bang_con_lai_trong_tnenglish
FROM tnenglish.sys.tables
WHERE name LIKE '%shadowing%';
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 7: ROLLBACK (chạy tay — DỪNG shadowing-service trước, sau đó trả config về tnenglish)
-- ----------------------------------------------------------------------------------------------------
-- USE tnenglish;
-- BEGIN TRANSACTION;
-- IF OBJECT_ID('dbo.shadowing_attempts', 'U') IS NOT NULL
--     EXEC sp_rename 'dbo.shadowing_attempts', 'zz_new_shadowing_attempts';
-- IF OBJECT_ID('dbo.zz_migrated_shadowing_attempts_backup', 'U') IS NOT NULL
--     EXEC sp_rename 'dbo.zz_migrated_shadowing_attempts_backup', 'shadowing_attempts';
-- COMMIT TRANSACTION;
-- GO
-- -- (tuỳ chọn) Xoá DB mới — MẤT dữ liệu phát sinh từ lúc tách:
-- -- USE master; ALTER DATABASE tnenglish_shadowing SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
-- -- DROP DATABASE tnenglish_shadowing;
