-- ====================================================================================================
-- DATABASE CHANGELOG: 019_create_tnenglish_vocabulary_schema.sql
-- Dự án: TnEnglish
-- Database đích: tnenglish_vocabulary (MỚI). Không sửa schema database tnenglish của api.
-- Mục đích: tạo schema additive cho vocabulary-service (port đề xuất 8085) trước khi copy dữ liệu.
--          Checkpoint này KHÔNG chuyển writer và KHÔNG copy progress.
-- Phạm vi: catalog (collections/word sets/words), taxonomy local, progress giữ ID, outbox, media metadata.
-- Lưu ý category: dictation-service vẫn tham chiếu categories.id trong DB api. Bảng categories ở đây
--          là taxonomy LOCAL của vocabulary, không phải owner của category dùng chung. Không route
--          /categories generic sang service này cho đến khi gate taxonomy được giải quyết.
-- Không BREAKING với api: không DROP/RENAME cột hoặc bảng nguồn.
-- Ngày: 2026-11-01
-- Chưa thực thi trong checkpoint này.
-- ====================================================================================================

USE master;
GO

-- Tạo database riêng. CREATE DATABASE không nằm trong transaction người dùng.
IF DB_ID(N'tnenglish_vocabulary') IS NULL
BEGIN
    PRINT N'[TAO DB] Tạo database tnenglish_vocabulary cho vocabulary-service. Không đụng tnenglish.';
    CREATE DATABASE tnenglish_vocabulary;
END
ELSE
    PRINT N'[BO QUA] Database tnenglish_vocabulary đã tồn tại.';
GO

USE tnenglish_vocabulary;
GO

-- Bảng cờ vận hành. Mặc định tắt copy và tắt rollback để chạy lại file này không xóa dữ liệu.
IF OBJECT_ID(N'dbo.vocabulary_migration_control', N'U') IS NULL
BEGIN
    PRINT N'[TAO BANG] vocabulary_migration_control — cờ copy/rollback, mặc định tắt.';
    BEGIN TRANSACTION;
    CREATE TABLE dbo.vocabulary_migration_control (
        control_key          NVARCHAR(64)  NOT NULL,
        enabled              BIT           NOT NULL CONSTRAINT DF_vmc_enabled DEFAULT (0),
        rollback_requested   BIT           NOT NULL CONSTRAINT DF_vmc_rollback DEFAULT (0),
        note                 NVARCHAR(400) NULL,
        updated_at           DATETIMEOFFSET(6) NOT NULL CONSTRAINT DF_vmc_updated DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT PK_vocabulary_migration_control PRIMARY KEY (control_key)
    );
    INSERT INTO dbo.vocabulary_migration_control (control_key, enabled, rollback_requested, note)
    VALUES
        (N'schema', 1, 0, N'Schema 019 đã được yêu cầu tạo. Rollback vẫn tắt.'),
        (N'catalog_copy', 0, 0, N'Copy catalog/progress tắt. Bật thủ công chỉ khi rehearsal một writer.');
    COMMIT TRANSACTION;
END
ELSE
    PRINT N'[BO QUA] vocabulary_migration_control đã tồn tại.';
GO

BEGIN TRANSACTION;
BEGIN TRY
    -- Taxonomy local. Giữ IDENTITY để copy sau này bảo toàn ID dùng bởi vocabulary_set_categories.
    IF OBJECT_ID(N'dbo.categories', N'U') IS NULL
    BEGIN
        PRINT N'[TAO BANG] dbo.categories — taxonomy local của vocabulary, không FK sang api.';
        CREATE TABLE dbo.categories (
            id             BIGINT IDENTITY(1,1) NOT NULL,
            name           NVARCHAR(100) NOT NULL,
            slug           NVARCHAR(100) NULL,
            description    NVARCHAR(500) NULL,
            display_order  INT NULL CONSTRAINT DF_categories_display_order DEFAULT (0),
            created_at     DATETIMEOFFSET(6) NULL,
            updated_at     DATETIMEOFFSET(6) NULL,
            CONSTRAINT PK_categories PRIMARY KEY (id),
            CONSTRAINT UK_categories_name UNIQUE (name),
            CONSTRAINT UK_categories_slug UNIQUE (slug)
        );
    END
    ELSE
        PRINT N'[BO QUA] dbo.categories đã tồn tại.';

    -- Ánh xạ ID category nguồn api -> ID local. Không biến dictation thành consumer của DB này.
    IF OBJECT_ID(N'dbo.vocabulary_category_source_map', N'U') IS NULL
    BEGIN
        PRINT N'[TAO BANG] vocabulary_category_source_map — giữ nguồn api.categories, không chuyển owner chung.';
        CREATE TABLE dbo.vocabulary_category_source_map (
            vocabulary_category_id BIGINT NOT NULL,
            source_database        NVARCHAR(128) NOT NULL,
            source_category_id     BIGINT NOT NULL,
            note                   NVARCHAR(400) NULL,
            CONSTRAINT PK_vocabulary_category_source_map PRIMARY KEY (vocabulary_category_id),
            CONSTRAINT FK_vcsm_category FOREIGN KEY (vocabulary_category_id) REFERENCES dbo.categories (id),
            CONSTRAINT UK_vcsm_source UNIQUE (source_database, source_category_id)
        );
    END
    ELSE
        PRINT N'[BO QUA] vocabulary_category_source_map đã tồn tại.';

    IF OBJECT_ID(N'dbo.vocabulary_sets', N'U') IS NULL
    BEGIN
        PRINT N'[TAO BANG] vocabulary_sets — collection. Cột additive nullable/default, không bắt buộc dữ liệu cũ.';
        CREATE TABLE dbo.vocabulary_sets (
            id               BIGINT IDENTITY(1,1) NOT NULL,
            name             NVARCHAR(200) NOT NULL,
            slug             NVARCHAR(200) NULL,
            description      NVARCHAR(1000) NULL,
            thumbnail_url    NVARCHAR(500) NULL,
            level            NVARCHAR(10) NULL,
            access_level     NVARCHAR(20) NOT NULL CONSTRAINT DF_vs_access_level DEFAULT (N'FREE'),
            display_order    INT NULL CONSTRAINT DF_vs_display_order DEFAULT (0),
            is_published     BIT NOT NULL CONSTRAINT DF_vs_published DEFAULT (1),
            grouping_mode    NVARCHAR(20) NULL,
            content_version  INT NOT NULL CONSTRAINT DF_vs_content_version DEFAULT (1),
            created_at       DATETIMEOFFSET(6) NULL,
            updated_at       DATETIMEOFFSET(6) NULL,
            CONSTRAINT PK_vocabulary_sets PRIMARY KEY (id),
            CONSTRAINT UK_vocabulary_sets_slug UNIQUE (slug)
        );
    END
    ELSE
        PRINT N'[BO QUA] vocabulary_sets đã tồn tại.';

    IF OBJECT_ID(N'dbo.vocabulary_set_categories', N'U') IS NULL
    BEGIN
        PRINT N'[TAO BANG] vocabulary_set_categories — liên kết local, không join sang DB api.';
        CREATE TABLE dbo.vocabulary_set_categories (
            vocabulary_set_id BIGINT NOT NULL,
            category_id       BIGINT NOT NULL,
            CONSTRAINT PK_vocabulary_set_categories PRIMARY KEY (vocabulary_set_id, category_id),
            CONSTRAINT FK_vsc_vocabulary_set FOREIGN KEY (vocabulary_set_id) REFERENCES dbo.vocabulary_sets (id),
            CONSTRAINT FK_vsc_category FOREIGN KEY (category_id) REFERENCES dbo.categories (id)
        );
    END
    ELSE
        PRINT N'[BO QUA] vocabulary_set_categories đã tồn tại.';

    IF OBJECT_ID(N'dbo.word_sets', N'U') IS NULL
    BEGIN
        PRINT N'[TAO BANG] word_sets — nhóm từ. group_* nullable, không parse tên bài.';
        CREATE TABLE dbo.word_sets (
            id                 BIGINT IDENTITY(1,1) NOT NULL,
            name               NVARCHAR(200) NOT NULL,
            description        NVARCHAR(500) NULL,
            vocabulary_set_id  BIGINT NOT NULL,
            display_order      INT NOT NULL CONSTRAINT DF_word_sets_order DEFAULT (0),
            group_key          NVARCHAR(80) NULL,
            group_label        NVARCHAR(120) NULL,
            group_sort_order   INT NULL,
            cefr_level         NVARCHAR(10) NULL,
            created_at         DATETIMEOFFSET(6) NULL,
            updated_at         DATETIMEOFFSET(6) NULL,
            CONSTRAINT PK_word_sets PRIMARY KEY (id),
            CONSTRAINT FK_word_sets_vocabulary_set FOREIGN KEY (vocabulary_set_id) REFERENCES dbo.vocabulary_sets (id),
            CONSTRAINT UK_word_set_set_and_order UNIQUE (vocabulary_set_id, display_order)
        );
        CREATE INDEX idx_word_sets_vocabulary_set_id ON dbo.word_sets (vocabulary_set_id);
    END
    ELSE
        PRINT N'[BO QUA] word_sets đã tồn tại.';

    IF OBJECT_ID(N'dbo.vocabularies', N'U') IS NULL
    BEGIN
        PRINT N'[TAO BANG] vocabularies — mục từ. Cột US/UK và cloze additive, nullable.';
        CREATE TABLE dbo.vocabularies (
            id                    BIGINT IDENTITY(1,1) NOT NULL,
            word                  NVARCHAR(100) NOT NULL,
            meaning               NVARCHAR(255) NOT NULL,
            pronunciation         NVARCHAR(255) NULL,
            example_sentence      NVARCHAR(1000) NULL,
            audio_url             NVARCHAR(500) NULL,
            image_url             NVARCHAR(500) NULL,
            part_of_speech        NVARCHAR(20) NULL,
            level                 NVARCHAR(20) NULL,
            word_set_id           BIGINT NOT NULL,
            pronunciation_us      NVARCHAR(255) NULL,
            pronunciation_uk      NVARCHAR(255) NULL,
            audio_us_url          NVARCHAR(500) NULL,
            audio_uk_url          NVARCHAR(500) NULL,
            example_translation   NVARCHAR(1000) NULL,
            example_audio_url     NVARCHAR(500) NULL,
            definition_en         NVARCHAR(1000) NULL,
            accepted_answers      NVARCHAR(MAX) NULL,
            cloze_spans           NVARCHAR(MAX) NULL,
            content_version       INT NOT NULL CONSTRAINT DF_vocab_content_version DEFAULT (1),
            created_at            DATETIMEOFFSET(6) NULL,
            updated_at            DATETIMEOFFSET(6) NULL,
            CONSTRAINT PK_vocabularies PRIMARY KEY (id),
            CONSTRAINT FK_vocabularies_word_set FOREIGN KEY (word_set_id) REFERENCES dbo.word_sets (id)
        );
        CREATE INDEX idx_vocabularies_word_set_id ON dbo.vocabularies (word_set_id);
    END
    ELSE
        PRINT N'[BO QUA] vocabularies đã tồn tại.';

    IF OBJECT_ID(N'dbo.user_vocabulary_progress', N'U') IS NULL
    BEGIN
        PRINT N'[TAO BANG] user_vocabulary_progress — giữ unique user+từ. user_id là tham chiếu thuần, không FK auth.';
        CREATE TABLE dbo.user_vocabulary_progress (
            id                  BIGINT IDENTITY(1,1) NOT NULL,
            user_id             NVARCHAR(36) NOT NULL,
            vocabulary_id       BIGINT NOT NULL,
            status              NVARCHAR(20) NOT NULL CONSTRAINT DF_uvp_status DEFAULT (N'NEW'),
            ease_factor         FLOAT(53) NOT NULL CONSTRAINT DF_uvp_ease DEFAULT (2.5),
            interval_days       INT NOT NULL CONSTRAINT DF_uvp_interval DEFAULT (0),
            repetitions         INT NOT NULL CONSTRAINT DF_uvp_repetitions DEFAULT (0),
            last_reviewed_at    DATETIMEOFFSET(6) NULL,
            next_review_at      DATETIMEOFFSET(6) NULL,
            total_correct       INT NOT NULL CONSTRAINT DF_uvp_correct DEFAULT (0),
            total_incorrect     INT NOT NULL CONSTRAINT DF_uvp_incorrect DEFAULT (0),
            scheduler_version   NVARCHAR(32) NOT NULL CONSTRAINT DF_uvp_scheduler DEFAULT (N'LEGACY_SM2'),
            revision            INT NOT NULL CONSTRAINT DF_uvp_revision DEFAULT (0),
            successful_days     INT NOT NULL CONSTRAINT DF_uvp_successful_days DEFAULT (0),
            last_scheduled_on   DATE NULL,
            created_at          DATETIMEOFFSET(6) NULL,
            updated_at          DATETIMEOFFSET(6) NULL,
            CONSTRAINT PK_user_vocabulary_progress PRIMARY KEY (id),
            CONSTRAINT FK_uvp_vocabulary FOREIGN KEY (vocabulary_id) REFERENCES dbo.vocabularies (id),
            CONSTRAINT UK_user_vocabulary UNIQUE (user_id, vocabulary_id)
        );
        CREATE INDEX idx_uvp_next_review ON dbo.user_vocabulary_progress (user_id, next_review_at, vocabulary_id);
        CREATE INDEX idx_uvp_status ON dbo.user_vocabulary_progress (user_id, status);
        CREATE INDEX idx_uvp_vocabulary_id ON dbo.user_vocabulary_progress (vocabulary_id);
    END
    ELSE
        PRINT N'[BO QUA] user_vocabulary_progress đã tồn tại.';

    -- Outbox local. Không dùng AfterCommitRabbitPublisher làm đảm bảo không mất event.
    IF OBJECT_ID(N'dbo.vocabulary_outbox', N'U') IS NULL
    BEGIN
        PRINT N'[TAO BANG] vocabulary_outbox — sự kiện bền trong DB vocabulary. Publisher chưa bật ở checkpoint này.';
        CREATE TABLE dbo.vocabulary_outbox (
            id              BIGINT IDENTITY(1,1) NOT NULL,
            event_id        UNIQUEIDENTIFIER NOT NULL,
            event_type      NVARCHAR(120) NOT NULL,
            schema_version  INT NOT NULL,
            aggregate_id    NVARCHAR(80) NOT NULL,
            payload         NVARCHAR(MAX) NOT NULL,
            occurred_at     DATETIMEOFFSET(6) NOT NULL,
            published_at    DATETIMEOFFSET(6) NULL,
            attempts        INT NOT NULL CONSTRAINT DF_outbox_attempts DEFAULT (0),
            created_at      DATETIMEOFFSET(6) NOT NULL CONSTRAINT DF_outbox_created DEFAULT (SYSUTCDATETIME()),
            CONSTRAINT PK_vocabulary_outbox PRIMARY KEY (id),
            CONSTRAINT UK_vocabulary_outbox_event UNIQUE (event_id)
        );
        CREATE INDEX idx_vocabulary_outbox_unpublished ON dbo.vocabulary_outbox (published_at, id);
    END
    ELSE
        PRINT N'[BO QUA] vocabulary_outbox đã tồn tại.';

    -- Metadata media mới. Không chứa byte file và không fetch URL tùy ý.
    IF OBJECT_ID(N'dbo.vocabulary_media_assets', N'U') IS NULL
    BEGIN
        PRINT N'[TAO BANG] vocabulary_media_assets — namespace vocabulary, chưa copy file từ api.';
        CREATE TABLE dbo.vocabulary_media_assets (
            asset_id      NVARCHAR(80) NOT NULL,
            storage_key   NVARCHAR(300) NOT NULL,
            content_type  NVARCHAR(120) NOT NULL,
            byte_size     BIGINT NOT NULL,
            checksum_sha256 NVARCHAR(64) NULL,
            created_at    DATETIMEOFFSET(6) NOT NULL CONSTRAINT DF_media_created DEFAULT (SYSUTCDATETIME()),
            CONSTRAINT PK_vocabulary_media_assets PRIMARY KEY (asset_id)
        );
    END
    ELSE
        PRINT N'[BO QUA] vocabulary_media_assets đã tồn tại.';

    COMMIT TRANSACTION;
    PRINT N'[XONG] Transaction tạo schema vocabulary đã commit.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

-- ----------------------------------------------------------------------------------------------------
-- XÁC MINH: bảng và cột bắt buộc phải có trong tnenglish_vocabulary. Kỳ vọng mỗi SELECT bên dưới có dòng.
-- ----------------------------------------------------------------------------------------------------
PRINT N'[XAC MINH] Danh sách bảng vocabulary-service:';
SELECT name AS table_name
FROM sys.tables
WHERE name IN (
    N'categories',
    N'vocabulary_category_source_map',
    N'vocabulary_sets',
    N'vocabulary_set_categories',
    N'word_sets',
    N'vocabularies',
    N'user_vocabulary_progress',
    N'vocabulary_outbox',
    N'vocabulary_media_assets',
    N'vocabulary_migration_control'
)
ORDER BY name;

PRINT N'[XAC MINH] Cột additive và ràng buộc unique user+từ:';
SELECT
    COL_LENGTH(N'dbo.vocabulary_sets', N'grouping_mode') AS grouping_mode_len,
    COL_LENGTH(N'dbo.vocabulary_sets', N'content_version') AS content_version_len,
    COL_LENGTH(N'dbo.word_sets', N'group_key') AS group_key_len,
    COL_LENGTH(N'dbo.vocabularies', N'accepted_answers') AS accepted_answers_len,
    COL_LENGTH(N'dbo.user_vocabulary_progress', N'scheduler_version') AS scheduler_version_len,
    COL_LENGTH(N'dbo.vocabulary_outbox', N'event_id') AS outbox_event_len;

SELECT name AS unique_or_pk
FROM sys.key_constraints
WHERE name IN (N'UK_user_vocabulary', N'UK_vocabulary_outbox_event', N'UK_vocabulary_sets_slug')
ORDER BY name;

SELECT control_key, enabled, rollback_requested
FROM dbo.vocabulary_migration_control
ORDER BY control_key;
GO

-- ----------------------------------------------------------------------------------------------------
-- KHÔNG có rollback tự chạy trong file forward này.
-- Bản nháp trước từng DROP bảng chỉ vì user_vocabulary_progress rỗng. Điều đó không an toàn:
-- catalog, media, outbox hoặc ghi admin có thể đã tồn tại.
-- Hoàn tác schema rỗng chỉ được làm bằng dbchangelog/023_vocabulary_empty_target_rollback_gated.sql.
-- Script đó fail-closed: thiếu câu xác nhận thì không đụng bảng; bất kỳ dòng nào ở catalog,
-- progress, media, outbox hoặc session đều chặn DROP. Outbox rỗng không chứng minh chưa có ghi.
-- File 019 không DELETE và không DROP.
-- ----------------------------------------------------------------------------------------------------
PRINT N'[ROLLBACK] 019 không tự hoàn tác. Dùng 023 chỉ khi mọi bảng đích liên quan đang rỗng và đã xác nhận.';
GO
