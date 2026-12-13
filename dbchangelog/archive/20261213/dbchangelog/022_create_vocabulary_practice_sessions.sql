-- ====================================================================================================
-- DATABASE CHANGELOG: 022_create_vocabulary_practice_sessions.sql
-- Mục đích: schema phiên học trên tnenglish_vocabulary cho engine LEGACY_SM2.
--          Không đụng database tnenglish. Không copy dữ liệu. Không bật writer.
--          Session/event/review log/outbox cùng DB vocabulary để một transaction local.
-- Ngày: 2026-11-01
-- Chưa thực thi.
-- ====================================================================================================

IF DB_ID(N'tnenglish_vocabulary') IS NULL
BEGIN
    THROW 51040, N'[BLOCKER] Chưa có tnenglish_vocabulary. Chạy 019 trước. Không tạo bảng phiên trong DB api.', 1;
END;
GO

USE tnenglish_vocabulary;
GO

BEGIN TRANSACTION;
BEGIN TRY
    IF OBJECT_ID(N'dbo.vocabulary_practice_sessions', N'U') IS NULL
    BEGIN
        PRINT N'[TAO BANG] vocabulary_practice_sessions — phiên học, user_id là tham chiếu thuần.';
        CREATE TABLE dbo.vocabulary_practice_sessions (
            id                  UNIQUEIDENTIFIER NOT NULL,
            user_id             NVARCHAR(36) NOT NULL,
            source              NVARCHAR(20) NOT NULL,
            source_id           BIGINT NULL,
            intent              NVARCHAR(10) NOT NULL,
            mode                NVARCHAR(20) NOT NULL,
            status              NVARCHAR(20) NOT NULL,
            revision            INT NOT NULL,
            seed                BIGINT NOT NULL,
            scheduler_version   NVARCHAR(32) NOT NULL CONSTRAINT DF_vps_scheduler DEFAULT (N'LEGACY_SM2'),
            expires_at          DATETIMEOFFSET(6) NOT NULL,
            summary_json        NVARCHAR(MAX) NULL,
            created_at          DATETIMEOFFSET(6) NOT NULL,
            updated_at          DATETIMEOFFSET(6) NOT NULL,
            CONSTRAINT PK_vocabulary_practice_sessions PRIMARY KEY (id)
        );
        CREATE INDEX idx_vps_user_status ON dbo.vocabulary_practice_sessions (user_id, status, updated_at);
    END
    ELSE
        PRINT N'[BO QUA] vocabulary_practice_sessions đã tồn tại.';

    IF OBJECT_ID(N'dbo.vocabulary_session_items', N'U') IS NULL
    BEGIN
        PRINT N'[TAO BANG] vocabulary_session_items — occurrence id, không chỉ queue trên browser.';
        CREATE TABLE dbo.vocabulary_session_items (
            occurrence_id               UNIQUEIDENTIFIER NOT NULL,
            session_id                  UNIQUEIDENTIFIER NOT NULL,
            vocabulary_id               BIGINT NOT NULL,
            queue_position              INT NOT NULL,
            state                       NVARCHAR(20) NOT NULL,
            exposure_count              INT NOT NULL,
            expected_progress_revision  INT NOT NULL,
            prompt_word                 NVARCHAR(100) NOT NULL,
            prompt_meaning              NVARCHAR(255) NOT NULL,
            prompt_ipa                  NVARCHAR(255) NULL,
            prompt_example              NVARCHAR(1000) NULL,
            prompt_image                NVARCHAR(500) NULL,
            prompt_audio                NVARCHAR(500) NULL,
            premium                     BIT NOT NULL CONSTRAINT DF_vsi_premium DEFAULT (0),
            published                   BIT NOT NULL CONSTRAINT DF_vsi_published DEFAULT (1),
            CONSTRAINT PK_vocabulary_session_items PRIMARY KEY (occurrence_id),
            CONSTRAINT FK_vsi_session FOREIGN KEY (session_id) REFERENCES dbo.vocabulary_practice_sessions (id),
            CONSTRAINT UK_vsi_session_position UNIQUE (session_id, queue_position)
        );
    END
    ELSE
        PRINT N'[BO QUA] vocabulary_session_items đã tồn tại.';

    IF OBJECT_ID(N'dbo.vocabulary_practice_events', N'U') IS NULL
    BEGIN
        PRINT N'[TAO BANG] vocabulary_practice_events — receipt idempotency theo user + client_event_id.';
        CREATE TABLE dbo.vocabulary_practice_events (
            id               BIGINT IDENTITY(1,1) NOT NULL,
            client_event_id  UNIQUEIDENTIFIER NOT NULL,
            user_id          NVARCHAR(36) NOT NULL,
            session_id       UNIQUEIDENTIFIER NOT NULL,
            payload_hash     NVARCHAR(64) NOT NULL,
            kind             NVARCHAR(40) NOT NULL,
            receipt          NVARCHAR(MAX) NOT NULL,
            accepted_at      DATETIMEOFFSET(6) NOT NULL,
            CONSTRAINT PK_vocabulary_practice_events PRIMARY KEY (id),
            CONSTRAINT UK_vpe_user_event UNIQUE (user_id, client_event_id)
        );
    END
    ELSE
        PRINT N'[BO QUA] vocabulary_practice_events đã tồn tại.';

    IF OBJECT_ID(N'dbo.vocabulary_review_logs', N'U') IS NULL
    BEGIN
        PRINT N'[TAO BANG] vocabulary_review_logs — chỉ review SRS đã commit. CRAM không ghi bảng này.';
        CREATE TABLE dbo.vocabulary_review_logs (
            id                 BIGINT IDENTITY(1,1) NOT NULL,
            event_id           UNIQUEIDENTIFIER NOT NULL,
            user_id            NVARCHAR(36) NOT NULL,
            vocabulary_id      BIGINT NOT NULL,
            session_id         UNIQUEIDENTIFIER NOT NULL,
            quality            INT NOT NULL,
            scheduler_version  NVARCHAR(32) NOT NULL,
            previous_status    NVARCHAR(20) NULL,
            next_status        NVARCHAR(20) NOT NULL,
            previous_ease      FLOAT(53) NOT NULL,
            next_ease          FLOAT(53) NOT NULL,
            previous_interval  INT NOT NULL,
            next_interval      INT NOT NULL,
            accepted_at        DATETIMEOFFSET(6) NOT NULL,
            CONSTRAINT PK_vocabulary_review_logs PRIMARY KEY (id),
            CONSTRAINT UK_vrl_event UNIQUE (event_id)
        );
        CREATE INDEX idx_vrl_user_vocab ON dbo.vocabulary_review_logs (user_id, vocabulary_id, accepted_at);
    END
    ELSE
        PRINT N'[BO QUA] vocabulary_review_logs đã tồn tại.';

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

PRINT N'[XAC MINH] Bảng phiên phải tồn tại:';
SELECT name
FROM sys.tables
WHERE name IN (
    N'vocabulary_practice_sessions',
    N'vocabulary_session_items',
    N'vocabulary_practice_events',
    N'vocabulary_review_logs'
)
ORDER BY name;
GO

-- Không DROP/DELETE trong file forward. Hoàn tác schema rỗng chỉ qua 023 khi mọi bảng liên quan có 0 dòng.
PRINT N'[ROLLBACK] 022 không tự xóa. Dùng 023 nếu và chỉ nếu target phiên đang rỗng.';
GO
