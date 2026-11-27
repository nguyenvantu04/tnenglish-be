-- ====================================================================================================
-- DATABASE CHANGELOG: 058_speaking_full_plan_completion.sql
-- Mục đích: Hoàn thiện toàn bộ schema Speaking theo PLAN.md (E1–E7):
--   1. Chế độ bài luyện (lesson_mode: ROLEPLAY | TOPIC) cho speaking_scenarios & speaking_scenario_versions.
--   2. Hỗ trợ Topic Speaking (current_question_id), Free Talk (lesson_mode = FREE_TALK với scenario_id
--      & scenario_version nullable đúng quy tắc PLAN §6), chọn giọng đọc (voice_name) và dấu vết dọn
--      dữ liệu quá hạn tự động (purged_at) trên speaking_sessions.
--   3. Bảng sổ cái usage/latency chi tiết dbo.speaking_usage_logs (operation_key unique, stage, provider,
--      model, input/output units, duration_ms phục vụ p50/p95, estimated_cost_usd, status).
--   4. Bảng cấu hình vận hành dbo.speaking_runtime_settings (singleton id=1) phục vụ PATCH /admin/speaking/settings
--      có kiểm toán (audit), không bao giờ lưu API key/secret trong CSDL.
-- Lưu ý tương thích: Thay đổi nới lỏng scenario_id/scenario_version sang NULL đi kèm CHECK constraint
--   chặt chẽ: chỉ được NULL khi lesson_mode = 'FREE_TALK'. Không xóa hay đổi tên bất kỳ bảng/cột cũ nào.
-- Database: tnenglish_speaking (SQL Server).
-- ====================================================================================================
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
GO
USE tnenglish_speaking;
GO
BEGIN TRAN;

-- Kiểm tra các bảng nền tảng của Speaking đã tồn tại trước khi nâng cấp.
IF OBJECT_ID(N'dbo.speaking_scenarios', N'U') IS NULL
   OR OBJECT_ID(N'dbo.speaking_scenario_versions', N'U') IS NULL
   OR OBJECT_ID(N'dbo.speaking_sessions', N'U') IS NULL
    THROW 51058, N'Thiếu các bảng nền tảng Speaking (040–057).', 1;

-- ====================================================================================================
-- 1. Cột lesson_mode cho speaking_scenarios và speaking_scenario_versions (ROLEPLAY | TOPIC)
-- ====================================================================================================
IF COL_LENGTH(N'dbo.speaking_scenarios', N'lesson_mode') IS NULL
    EXEC(N'ALTER TABLE dbo.speaking_scenarios ADD lesson_mode nvarchar(20) NOT NULL CONSTRAINT DF_speaking_scenarios_lesson_mode DEFAULT N''ROLEPLAY''');

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_speaking_scenarios_lesson_mode' AND parent_object_id = OBJECT_ID(N'dbo.speaking_scenarios'))
    EXEC(N'ALTER TABLE dbo.speaking_scenarios WITH CHECK ADD CONSTRAINT CK_speaking_scenarios_lesson_mode CHECK (lesson_mode IN (N''ROLEPLAY'', N''TOPIC''))');

IF COL_LENGTH(N'dbo.speaking_scenario_versions', N'lesson_mode') IS NULL
    EXEC(N'ALTER TABLE dbo.speaking_scenario_versions ADD lesson_mode nvarchar(20) NOT NULL CONSTRAINT DF_speaking_versions_lesson_mode DEFAULT N''ROLEPLAY''');

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_speaking_versions_lesson_mode' AND parent_object_id = OBJECT_ID(N'dbo.speaking_scenario_versions'))
    EXEC(N'ALTER TABLE dbo.speaking_scenario_versions WITH CHECK ADD CONSTRAINT CK_speaking_versions_lesson_mode CHECK (lesson_mode IN (N''ROLEPLAY'', N''TOPIC''))');

-- ====================================================================================================
-- 2. Nâng cấp speaking_sessions: lesson_mode, Free Talk nullable scenario, current_question_id,
--    voice_name và purged_at phục vụ retention tự động
-- ====================================================================================================
IF COL_LENGTH(N'dbo.speaking_sessions', N'lesson_mode') IS NULL
    EXEC(N'ALTER TABLE dbo.speaking_sessions ADD lesson_mode nvarchar(20) NOT NULL CONSTRAINT DF_speaking_sessions_lesson_mode DEFAULT N''ROLEPLAY''');

-- Nới lỏng scenario_id và scenario_version sang NULL để phục vụ Free Talk (FK tới speaking_scenarios vẫn giữ nguyên cho các dòng khác NULL).
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.speaking_sessions') AND name = N'scenario_id' AND is_nullable = 0)
    EXEC(N'ALTER TABLE dbo.speaking_sessions ALTER COLUMN scenario_id uniqueidentifier NULL');

IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.speaking_sessions') AND name = N'scenario_version' AND is_nullable = 0)
    EXEC(N'ALTER TABLE dbo.speaking_sessions ALTER COLUMN scenario_version int NULL');

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_speaking_sessions_lesson_mode' AND parent_object_id = OBJECT_ID(N'dbo.speaking_sessions'))
    EXEC(N'ALTER TABLE dbo.speaking_sessions WITH CHECK ADD CONSTRAINT CK_speaking_sessions_lesson_mode CHECK (lesson_mode IN (N''ROLEPLAY'', N''TOPIC'', N''FREE_TALK''))');

-- Ràng buộc chặt theo PLAN §6: scenario_id & scenario_version CHỈ được NULL khi lesson_mode = FREE_TALK.
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_speaking_sessions_lesson_binding' AND parent_object_id = OBJECT_ID(N'dbo.speaking_sessions'))
    EXEC(N'ALTER TABLE dbo.speaking_sessions WITH CHECK ADD CONSTRAINT CK_speaking_sessions_lesson_binding CHECK ((lesson_mode = N''FREE_TALK'' AND scenario_id IS NULL AND scenario_version IS NULL) OR (lesson_mode IN (N''ROLEPLAY'', N''TOPIC'') AND scenario_id IS NOT NULL AND scenario_version IS NOT NULL))');

IF COL_LENGTH(N'dbo.speaking_sessions', N'current_question_id') IS NULL
    EXEC(N'ALTER TABLE dbo.speaking_sessions ADD current_question_id nvarchar(64) NULL');

IF COL_LENGTH(N'dbo.speaking_sessions', N'voice_name') IS NULL
    EXEC(N'ALTER TABLE dbo.speaking_sessions ADD voice_name nvarchar(40) NULL');

IF COL_LENGTH(N'dbo.speaking_sessions', N'purged_at') IS NULL
    EXEC(N'ALTER TABLE dbo.speaking_sessions ADD purged_at datetime2 NULL');

-- ====================================================================================================
-- 3. Bảng sổ cái usage/latency chi tiết dbo.speaking_usage_logs (PLAN §6 ai_usage_logs & §10)
-- ====================================================================================================
IF OBJECT_ID(N'dbo.speaking_usage_logs', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.speaking_usage_logs (
        id uniqueidentifier NOT NULL CONSTRAINT PK_speaking_usage_logs PRIMARY KEY,
        operation_key nvarchar(120) NOT NULL,
        session_id uniqueidentifier NULL,
        scenario_id uniqueidentifier NULL,
        scenario_version int NULL,
        purpose nvarchar(20) NOT NULL,
        session_mode nvarchar(20) NOT NULL,
        lesson_mode nvarchar(20) NOT NULL CONSTRAINT DF_speaking_usage_lesson_mode DEFAULT N'ROLEPLAY',
        stage nvarchar(32) NOT NULL,
        provider nvarchar(40) NOT NULL,
        model_name nvarchar(80) NOT NULL,
        unit_type nvarchar(24) NOT NULL,
        input_units bigint NOT NULL CONSTRAINT DF_speaking_usage_in DEFAULT 0,
        output_units bigint NOT NULL CONSTRAINT DF_speaking_usage_out DEFAULT 0,
        duration_ms int NOT NULL CONSTRAINT DF_speaking_usage_duration DEFAULT 0,
        estimated_cost_usd decimal(12, 6) NULL,
        status nvarchar(20) NOT NULL,
        created_at datetime2 NOT NULL,
        CONSTRAINT UQ_speaking_usage_logs_op UNIQUE (operation_key),
        CONSTRAINT FK_speaking_usage_logs_session FOREIGN KEY (session_id) REFERENCES dbo.speaking_sessions(id),
        CONSTRAINT CK_speaking_usage_purpose CHECK (purpose IN (N'LEARNER', N'ADMIN_TEST')),
        CONSTRAINT CK_speaking_usage_session_mode CHECK (session_mode IN (N'REALTIME', N'TURN_BASED')),
        CONSTRAINT CK_speaking_usage_lesson_mode CHECK (lesson_mode IN (N'ROLEPLAY', N'TOPIC', N'FREE_TALK')),
        CONSTRAINT CK_speaking_usage_stage CHECK (stage IN (N'STT', N'LLM_TURN', N'LLM_REALTIME_EVAL', N'LLM_REPORT', N'TTS', N'REALTIME_GRANT')),
        CONSTRAINT CK_speaking_usage_unit_type CHECK (unit_type IN (N'AUDIO_BYTES', N'TOKENS', N'CHARS', N'CONNECTION')),
        CONSTRAINT CK_speaking_usage_units CHECK (input_units >= 0 AND output_units >= 0 AND duration_ms >= 0),
        CONSTRAINT CK_speaking_usage_cost CHECK (estimated_cost_usd IS NULL OR estimated_cost_usd >= 0),
        CONSTRAINT CK_speaking_usage_status CHECK (status IN (N'SUCCEEDED', N'FAILED'))
    );
    CREATE INDEX IX_speaking_usage_logs_created ON dbo.speaking_usage_logs (created_at DESC, purpose, stage);
    CREATE INDEX IX_speaking_usage_logs_scenario ON dbo.speaking_usage_logs (scenario_id, created_at DESC);
END;

-- ====================================================================================================
-- 4. Bảng cấu hình vận hành dbo.speaking_runtime_settings (singleton id=1, không lưu secret)
-- ====================================================================================================
IF OBJECT_ID(N'dbo.speaking_runtime_settings', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.speaking_runtime_settings (
        id int NOT NULL CONSTRAINT PK_speaking_runtime_settings PRIMARY KEY,
        catalog_enabled bit NULL,
        new_sessions_enabled bit NULL,
        realtime_enabled bit NULL,
        webrtc_enabled bit NULL,
        turn_based_enabled bit NULL,
        reports_enabled bit NULL,
        topic_speaking_enabled bit NOT NULL CONSTRAINT DF_speaking_settings_topic DEFAULT 0,
        free_talk_enabled bit NOT NULL CONSTRAINT DF_speaking_settings_free_talk DEFAULT 0,
        numeric_rubric_enabled bit NOT NULL CONSTRAINT DF_speaking_settings_numeric_rubric DEFAULT 0,
        live_objective_eval_enabled bit NOT NULL CONSTRAINT DF_speaking_settings_live_eval DEFAULT 1,
        daily_quota_seconds int NULL,
        retention_days int NULL,
        default_voice nvarchar(40) NULL,
        updated_by nvarchar(64) NULL,
        updated_at datetime2 NOT NULL,
        row_version int NOT NULL CONSTRAINT DF_speaking_settings_version DEFAULT 0,
        CONSTRAINT CK_speaking_runtime_settings_singleton CHECK (id = 1),
        CONSTRAINT CK_speaking_runtime_settings_quota CHECK (daily_quota_seconds IS NULL OR daily_quota_seconds BETWEEN 60 AND 14400),
        CONSTRAINT CK_speaking_runtime_settings_retention CHECK (retention_days IS NULL OR retention_days BETWEEN 1 AND 365)
    );
END;

IF NOT EXISTS (SELECT 1 FROM dbo.speaking_runtime_settings WHERE id = 1)
    INSERT INTO dbo.speaking_runtime_settings (id, updated_at) VALUES (1, SYSUTCDATETIME());

COMMIT TRAN;
GO

-- ====================================================================================================
-- XÁC MINH (VERIFICATION QUERIES)
-- ====================================================================================================
SELECT t.name AS table_name, c.name AS column_name, TYPE_NAME(c.user_type_id) AS type_name, c.is_nullable
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
WHERE (t.name IN (N'speaking_scenarios', N'speaking_scenario_versions') AND c.name = N'lesson_mode')
   OR (t.name = N'speaking_sessions' AND c.name IN (N'lesson_mode', N'scenario_id', N'scenario_version', N'current_question_id', N'voice_name', N'purged_at'))
ORDER BY t.name, c.name;

SELECT name, is_disabled, is_not_trusted
FROM sys.check_constraints
WHERE name IN (
    N'CK_speaking_scenarios_lesson_mode',
    N'CK_speaking_versions_lesson_mode',
    N'CK_speaking_sessions_lesson_mode',
    N'CK_speaking_sessions_lesson_binding',
    N'CK_speaking_usage_stage',
    N'CK_speaking_runtime_settings_singleton'
)
ORDER BY name;

SELECT COUNT_BIG(*) AS runtime_settings_rows FROM dbo.speaking_runtime_settings;
DBCC CHECKCONSTRAINTS (N'dbo.speaking_scenarios') WITH ALL_CONSTRAINTS;
DBCC CHECKCONSTRAINTS (N'dbo.speaking_scenario_versions') WITH ALL_CONSTRAINTS;
DBCC CHECKCONSTRAINTS (N'dbo.speaking_sessions') WITH ALL_CONSTRAINTS;
DBCC CHECKCONSTRAINTS (N'dbo.speaking_runtime_settings') WITH ALL_CONSTRAINTS;
GO

-- ====================================================================================================
-- KỊCH BẢN ROLLBACK (CHỈ THỰC THI KHI ĐÃ ĐƯỢC DUYỆT VÀ DỪNG DỊCH VỤ)
-- Ưu tiên: rollback mã nguồn ứng dụng và giữ nguyên các bảng/cột additive.
-- BREAKING nếu thu hẹp lại NOT NULL cho scenario_id/scenario_version khi đã có phiên FREE_TALK:
--   phải xóa/lưu trữ trước các dòng lesson_mode = N'FREE_TALK', sau đó:
-- USE tnenglish_speaking;
-- BEGIN TRAN;
-- DROP TABLE IF EXISTS dbo.speaking_runtime_settings;
-- DROP TABLE IF EXISTS dbo.speaking_usage_logs;
-- ALTER TABLE dbo.speaking_sessions DROP CONSTRAINT IF EXISTS CK_speaking_sessions_lesson_binding;
-- ALTER TABLE dbo.speaking_sessions DROP CONSTRAINT IF EXISTS CK_speaking_sessions_lesson_mode;
-- ALTER TABLE dbo.speaking_sessions DROP CONSTRAINT IF EXISTS DF_speaking_sessions_lesson_mode;
-- ALTER TABLE dbo.speaking_sessions DROP COLUMN IF EXISTS purged_at, voice_name, current_question_id, lesson_mode;
-- ALTER TABLE dbo.speaking_sessions ALTER COLUMN scenario_id uniqueidentifier NOT NULL;
-- ALTER TABLE dbo.speaking_sessions ALTER COLUMN scenario_version int NOT NULL;
-- ALTER TABLE dbo.speaking_scenario_versions DROP CONSTRAINT IF EXISTS CK_speaking_versions_lesson_mode;
-- ALTER TABLE dbo.speaking_scenario_versions DROP CONSTRAINT IF EXISTS DF_speaking_versions_lesson_mode;
-- ALTER TABLE dbo.speaking_scenario_versions DROP COLUMN IF EXISTS lesson_mode;
-- ALTER TABLE dbo.speaking_scenarios DROP CONSTRAINT IF EXISTS CK_speaking_scenarios_lesson_mode;
-- ALTER TABLE dbo.speaking_scenarios DROP CONSTRAINT IF EXISTS DF_speaking_scenarios_lesson_mode;
-- ALTER TABLE dbo.speaking_scenarios DROP COLUMN IF EXISTS lesson_mode;
-- COMMIT TRAN;
-- ====================================================================================================
