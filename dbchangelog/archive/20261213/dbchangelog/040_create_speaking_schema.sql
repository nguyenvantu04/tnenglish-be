-- ====================================================================================================
-- DATABASE CHANGELOG: 040_create_speaking_schema.sql
-- Dự án   : TnEnglish
-- Database: tnenglish_speaking (MỚI, sở hữu bởi speaking-service). KHÔNG sửa database/bảng của
--           tnenglish, tnenglish_auth, tnenglish_dictation, tnenglish_shadowing, tnenglish_vocabulary.
-- Mục đích: Tạo schema additive cho kỹ năng Speaking: catalog tình huống có version, phiên luyện,
--           lượt nói, kết nối realtime, biên nhận sự kiện, báo cáo, hạn mức, outbox và audit.
-- Không BREAKING: không DROP/RENAME cột hay bảng cũ. Không có FK chéo service.
-- Ngày: 2026-11-24
-- ====================================================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- Bước 1: tạo database riêng nếu chưa có. Không đụng database hiện hữu.
USE master;
GO
IF DB_ID(N'tnenglish_speaking') IS NULL
BEGIN
    PRINT N'[TAO DB] tnenglish_speaking — database riêng của speaking-service.';
    CREATE DATABASE tnenglish_speaking;
END
ELSE
    PRINT N'[BO QUA] tnenglish_speaking đã tồn tại.';
GO

USE tnenglish_speaking;
GO

BEGIN TRAN;

-- Tình huống luyện nói. Learner chỉ thấy PUBLISHED; bản nháp/lưu trữ không lộ.
IF OBJECT_ID(N'dbo.speaking_scenarios', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.speaking_scenarios (
        id uniqueidentifier NOT NULL CONSTRAINT PK_speaking_scenarios PRIMARY KEY,
        slug nvarchar(80) NOT NULL,
        status nvarchar(20) NOT NULL,
        level nvarchar(8) NOT NULL,
        title nvarchar(160) NOT NULL,
        summary nvarchar(500) NOT NULL,
        learner_role nvarchar(160) NOT NULL,
        partner_role nvarchar(160) NOT NULL,
        background nvarchar(2000) NOT NULL,
        opening nvarchar(1000) NOT NULL,
        goals_json nvarchar(max) NOT NULL,
        topic_ids_json nvarchar(500) NOT NULL CONSTRAINT DF_speaking_scenarios_topics DEFAULT N'[]',
        published_version int NULL,
        created_at datetime2 NOT NULL,
        updated_at datetime2 NOT NULL,
        CONSTRAINT UQ_speaking_scenarios_slug UNIQUE (slug),
        CONSTRAINT CK_speaking_scenarios_status CHECK (status IN (N'DRAFT', N'PUBLISHED', N'ARCHIVED')),
        CONSTRAINT CK_speaking_scenarios_level CHECK (level IN (N'A1', N'A2', N'B1', N'B2'))
    );
END;

-- Version bất biến khi publish. Session đã tạo giữ snapshot, không theo bản sửa sau.
IF OBJECT_ID(N'dbo.speaking_scenario_versions', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.speaking_scenario_versions (
        scenario_id uniqueidentifier NOT NULL,
        version_no int NOT NULL,
        level nvarchar(8) NOT NULL,
        title nvarchar(160) NOT NULL,
        summary nvarchar(500) NOT NULL,
        learner_role nvarchar(160) NOT NULL,
        partner_role nvarchar(160) NOT NULL,
        background nvarchar(2000) NOT NULL,
        opening nvarchar(1000) NOT NULL,
        goals_json nvarchar(max) NOT NULL,
        topic_ids_json nvarchar(500) NOT NULL,
        prompt_version nvarchar(40) NOT NULL,
        published_at datetime2 NOT NULL,
        CONSTRAINT PK_speaking_scenario_versions PRIMARY KEY (scenario_id, version_no),
        CONSTRAINT FK_speaking_versions_scenario FOREIGN KEY (scenario_id)
            REFERENCES dbo.speaking_scenarios(id)
    );
END;

-- Phiên luyện của đúng một user. Optimistic version chống ghi đè đồng thời.
IF OBJECT_ID(N'dbo.speaking_sessions', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.speaking_sessions (
        id uniqueidentifier NOT NULL CONSTRAINT PK_speaking_sessions PRIMARY KEY,
        user_id nvarchar(64) NOT NULL,
        scenario_id uniqueidentifier NOT NULL,
        scenario_version int NOT NULL,
        snapshot_json nvarchar(max) NOT NULL,
        level nvarchar(8) NOT NULL,
        support_mode nvarchar(20) NOT NULL,
        planned_seconds int NOT NULL,
        mode nvarchar(20) NOT NULL,
        status nvarchar(24) NOT NULL,
        conversation_version int NOT NULL,
        transcript_revision int NOT NULL,
        deadline_at datetime2 NULL,
        started_at datetime2 NULL,
        finished_at datetime2 NULL,
        end_reason nvarchar(40) NULL,
        completeness nvarchar(20) NULL,
        consent_version nvarchar(40) NOT NULL,
        age_confirmed bit NOT NULL,
        idempotency_key nvarchar(80) NULL,
        row_version int NOT NULL,
        deleted_at datetime2 NULL,
        created_at datetime2 NOT NULL,
        updated_at datetime2 NOT NULL,
        CONSTRAINT FK_speaking_sessions_scenario FOREIGN KEY (scenario_id)
            REFERENCES dbo.speaking_scenarios(id),
        CONSTRAINT CK_speaking_sessions_mode CHECK (mode IN (N'REALTIME', N'TURN_BASED')),
        CONSTRAINT CK_speaking_sessions_status CHECK (status IN
            (N'CREATED', N'READY', N'IN_PROGRESS', N'FINISHING', N'SCORING', N'COMPLETED', N'SCORING_FAILED', N'CANCELLED', N'EXPIRED')),
        CONSTRAINT CK_speaking_sessions_support CHECK (support_mode IN (N'MINIMAL', N'HINTS'))
    );
    CREATE INDEX IX_speaking_sessions_owner ON dbo.speaking_sessions (user_id, created_at DESC);
    CREATE UNIQUE INDEX UQ_speaking_sessions_idem ON dbo.speaking_sessions (user_id, idempotency_key)
        WHERE idempotency_key IS NOT NULL AND deleted_at IS NULL;
END;

-- Một user chỉ một phiên đang chiếm slot. SQL là nguồn sự thật, không chỉ Redis.
IF OBJECT_ID(N'dbo.speaking_active_slots', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.speaking_active_slots (
        user_id nvarchar(64) NOT NULL CONSTRAINT PK_speaking_active_slots PRIMARY KEY,
        session_id uniqueidentifier NOT NULL,
        reserved_until datetime2 NOT NULL,
        CONSTRAINT FK_speaking_slots_session FOREIGN KEY (session_id) REFERENCES dbo.speaking_sessions(id)
    );
END;

-- Lượt hội thoại. Không ép xen kẽ user/assistant; interrupted/truncated là cờ riêng.
IF OBJECT_ID(N'dbo.speaking_turns', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.speaking_turns (
        id uniqueidentifier NOT NULL CONSTRAINT PK_speaking_turns PRIMARY KEY,
        session_id uniqueidentifier NOT NULL,
        turn_order int NOT NULL,
        role nvarchar(20) NOT NULL,
        input_mode nvarchar(20) NOT NULL,
        raw_text nvarchar(max) NULL,
        corrected_text nvarchar(max) NULL,
        interrupted bit NOT NULL CONSTRAINT DF_speaking_turns_interrupted DEFAULT 0,
        truncated bit NOT NULL CONSTRAINT DF_speaking_turns_truncated DEFAULT 0,
        correlation_id nvarchar(80) NULL,
        request_key nvarchar(80) NULL,
        created_at datetime2 NOT NULL,
        CONSTRAINT FK_speaking_turns_session FOREIGN KEY (session_id) REFERENCES dbo.speaking_sessions(id),
        CONSTRAINT UQ_speaking_turns_order UNIQUE (session_id, turn_order),
        CONSTRAINT CK_speaking_turns_role CHECK (role IN (N'USER', N'ASSISTANT', N'SYSTEM')),
        CONSTRAINT CK_speaking_turns_input CHECK (input_mode IN (N'VOICE', N'TEXT', N'REALTIME', N'SYSTEM'))
    );
    CREATE UNIQUE INDEX UQ_speaking_turns_request ON dbo.speaking_turns (session_id, request_key)
        WHERE request_key IS NOT NULL;
END;

-- Kết nối realtime. Handle resume nếu lưu phải coi là bí mật, TTL theo phiên.
IF OBJECT_ID(N'dbo.speaking_connections', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.speaking_connections (
        id uniqueidentifier NOT NULL CONSTRAINT PK_speaking_connections PRIMARY KEY,
        session_id uniqueidentifier NOT NULL,
        status nvarchar(20) NOT NULL,
        provider nvarchar(40) NOT NULL,
        model_name nvarchar(80) NOT NULL,
        expires_at datetime2 NOT NULL,
        resume_handle nvarchar(500) NULL,
        last_activity_at datetime2 NOT NULL,
        created_at datetime2 NOT NULL,
        CONSTRAINT FK_speaking_connections_session FOREIGN KEY (session_id) REFERENCES dbo.speaking_sessions(id),
        CONSTRAINT CK_speaking_connections_status CHECK (status IN (N'ISSUED', N'LIVE', N'CLOSED'))
    );
    CREATE INDEX IX_speaking_connections_session ON dbo.speaking_connections (session_id, created_at DESC);
END;

-- Biên nhận sự kiện. Cùng id khác hash là xung đột; không dùng max(sequence) để nuốt khoảng trống.
IF OBJECT_ID(N'dbo.speaking_event_receipts', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.speaking_event_receipts (
        connection_id uniqueidentifier NOT NULL,
        client_event_id nvarchar(80) NOT NULL,
        sequence_no int NOT NULL,
        event_type nvarchar(40) NOT NULL,
        content_hash nvarchar(64) NOT NULL,
        accepted_at datetime2 NOT NULL,
        CONSTRAINT PK_speaking_event_receipts PRIMARY KEY (connection_id, client_event_id),
        CONSTRAINT UQ_speaking_event_sequence UNIQUE (connection_id, sequence_no),
        CONSTRAINT FK_speaking_receipts_connection FOREIGN KEY (connection_id)
            REFERENCES dbo.speaking_connections(id)
    );
END;

-- Báo cáo gắn revision transcript. Điểm phát âm/CEFR không có cột; metric có thể null.
IF OBJECT_ID(N'dbo.speaking_reports', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.speaking_reports (
        id uniqueidentifier NOT NULL CONSTRAINT PK_speaking_reports PRIMARY KEY,
        session_id uniqueidentifier NOT NULL,
        transcript_revision int NOT NULL,
        rubric_version nvarchar(40) NOT NULL,
        status nvarchar(20) NOT NULL,
        completeness nvarchar(20) NOT NULL,
        evidence_sufficient bit NOT NULL,
        summary_text nvarchar(2000) NULL,
        body_json nvarchar(max) NULL,
        practice_score int NULL,
        created_at datetime2 NOT NULL,
        CONSTRAINT UQ_speaking_reports_revision UNIQUE (session_id, transcript_revision, rubric_version),
        CONSTRAINT FK_speaking_reports_session FOREIGN KEY (session_id) REFERENCES dbo.speaking_sessions(id),
        CONSTRAINT CK_speaking_reports_status CHECK (status IN (N'PENDING', N'COMPLETED', N'FAILED', N'INSUFFICIENT')),
        CONSTRAINT CK_speaking_reports_score CHECK (practice_score IS NULL OR practice_score BETWEEN 0 AND 100)
    );
END;

-- Giữ chỗ hạn mức. Heartbeat client không phải hóa đơn; settled là phút đã chốt thận trọng.
IF OBJECT_ID(N'dbo.speaking_reservations', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.speaking_reservations (
        id uniqueidentifier NOT NULL CONSTRAINT PK_speaking_reservations PRIMARY KEY,
        user_id nvarchar(64) NOT NULL,
        session_id uniqueidentifier NOT NULL,
        period_key nvarchar(16) NOT NULL,
        reserved_seconds int NOT NULL,
        settled_seconds int NOT NULL CONSTRAINT DF_speaking_reservations_settled DEFAULT 0,
        state nvarchar(20) NOT NULL,
        policy_version nvarchar(40) NOT NULL,
        created_at datetime2 NOT NULL,
        CONSTRAINT UQ_speaking_reservations_session UNIQUE (session_id),
        CONSTRAINT CK_speaking_reservations_state CHECK (state IN (N'HELD', N'SETTLED', N'RELEASED'))
    );
    CREATE INDEX IX_speaking_reservations_user ON dbo.speaking_reservations (user_id, period_key, state);
END;

-- Outbox để không mất job báo cáo khi RabbitMQ chưa nhận. Consumer dedup theo id.
IF OBJECT_ID(N'dbo.speaking_outbox', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.speaking_outbox (
        id uniqueidentifier NOT NULL CONSTRAINT PK_speaking_outbox PRIMARY KEY,
        session_id uniqueidentifier NOT NULL,
        transcript_revision int NOT NULL,
        status nvarchar(20) NOT NULL,
        attempts int NOT NULL,
        next_attempt_at datetime2 NOT NULL,
        last_error nvarchar(300) NULL,
        created_at datetime2 NOT NULL,
        CONSTRAINT CK_speaking_outbox_status CHECK (status IN (N'PENDING', N'PUBLISHED', N'DEAD'))
    );
    CREATE INDEX IX_speaking_outbox_due ON dbo.speaking_outbox (status, next_attempt_at);
END;

-- Nhật ký thao tác admin. Không ghi token, prompt đầy đủ hay transcript.
IF OBJECT_ID(N'dbo.speaking_admin_audit', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.speaking_admin_audit (
        id uniqueidentifier NOT NULL CONSTRAINT PK_speaking_admin_audit PRIMARY KEY,
        actor_id nvarchar(64) NOT NULL,
        action nvarchar(60) NOT NULL,
        target_id nvarchar(64) NULL,
        detail nvarchar(300) NULL,
        created_at datetime2 NOT NULL
    );
END;

COMMIT TRAN;
GO

-- Xác minh cấu trúc sau khi chạy.
SELECT name FROM sys.tables
WHERE name IN (
    N'speaking_scenarios', N'speaking_scenario_versions', N'speaking_sessions',
    N'speaking_active_slots', N'speaking_turns', N'speaking_connections',
    N'speaking_event_receipts', N'speaking_reports', N'speaking_reservations',
    N'speaking_outbox', N'speaking_admin_audit'
)
ORDER BY name;
GO

-- ====================================================================================================
-- ROLLBACK (chỉ khi chưa có dữ liệu cần giữ; xóa đúng bảng Speaking, không đụng DB khác)
-- USE tnenglish_speaking;
-- BEGIN TRAN;
-- DROP TABLE IF EXISTS dbo.speaking_admin_audit;
-- DROP TABLE IF EXISTS dbo.speaking_outbox;
-- DROP TABLE IF EXISTS dbo.speaking_reservations;
-- DROP TABLE IF EXISTS dbo.speaking_reports;
-- DROP TABLE IF EXISTS dbo.speaking_event_receipts;
-- DROP TABLE IF EXISTS dbo.speaking_connections;
-- DROP TABLE IF EXISTS dbo.speaking_turns;
-- DROP TABLE IF EXISTS dbo.speaking_active_slots;
-- DROP TABLE IF EXISTS dbo.speaking_sessions;
-- DROP TABLE IF EXISTS dbo.speaking_scenario_versions;
-- DROP TABLE IF EXISTS dbo.speaking_scenarios;
-- COMMIT TRAN;
-- USE master;
-- -- Chỉ DROP DATABASE khi đã xác nhận không còn session: DROP DATABASE tnenglish_speaking;
-- ====================================================================================================
