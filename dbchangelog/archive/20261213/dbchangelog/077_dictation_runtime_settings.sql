-- ============================================================================
-- 077_dictation_runtime_settings.sql
-- Mục đích:
--   Tạo bảng cấu hình vận hành (singleton id = 1) và bảng lịch sử thay đổi
--   (audit log) cho dịch vụ Chính tả (tnenglish_dictation), cho phép quản trị
--   viên cấu hình động nhà cung cấp STT OpenAI-compatible (Base URL, Model,
--   API Key), bật/tắt Wav2Vec2 Forced Alignment và tuỳ chọn chống chặn bot cho
--   yt-dlp (cookies, proxy, PO Token provider, player_client) ngay trên giao
--   diện Admin mà không cần sửa application.yaml hay khởi động lại service.
-- Tương thích ngược: KHÔNG BREAKING (chỉ thêm bảng mới, không sửa bảng cũ).
-- Database áp dụng: tnenglish_dictation
-- ============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
SET NUMERIC_ROUNDABORT OFF;

USE tnenglish_dictation;

IF DB_NAME() <> N'tnenglish_dictation'
    THROW 51077, N'Script phải chạy trong cơ sở dữ liệu tnenglish_dictation.', 1;

BEGIN TRY
    BEGIN TRAN;

    -- ------------------------------------------------------------------------
    -- 1. Bảng singleton cấu hình vận hành Chính tả (chỉ cho phép 1 dòng id = 1)
    --    Giá trị NULL ở các cột override có nghĩa là sử dụng mặc định từ
    --    application.yaml / biến môi trường.
    -- ------------------------------------------------------------------------
    IF OBJECT_ID(N'dbo.dictation_runtime_settings', N'U') IS NULL
    BEGIN
        CREATE TABLE dbo.dictation_runtime_settings (
            id                          INT             NOT NULL CONSTRAINT PK_dictation_runtime_settings PRIMARY KEY,
            -- Cấu hình STT chuẩn OpenAI-compatible (/audio/transcriptions)
            stt_base_url                NVARCHAR(300)   NULL,
            stt_model                   NVARCHAR(120)   NULL,
            stt_api_key                 NVARCHAR(500)   NULL,
            -- Bật/tắt căn chỉnh âm vị Wav2Vec2 CTC chạy local trên ONNX Runtime
            forced_alignment_enabled    BIT             NULL,
            -- Cấu hình chống YouTube chặn bot cho yt-dlp
            ytdlp_cookies_file          NVARCHAR(500)   NULL,
            ytdlp_cookies_from_browser  NVARCHAR(40)    NULL,
            ytdlp_proxy                 NVARCHAR(300)   NULL,
            ytdlp_pot_provider_url      NVARCHAR(300)   NULL,
            ytdlp_player_clients        NVARCHAR(120)   NULL,
            ytdlp_force_ipv4            BIT             NULL,
            ytdlp_sleep_requests        FLOAT           NULL,
            -- Kiểm soát đồng thời (optimistic locking) và dấu vết cập nhật
            updated_by                  NVARCHAR(64)    NULL,
            updated_at                  DATETIME2(6)    NOT NULL CONSTRAINT DF_dictation_runtime_settings_updated_at DEFAULT SYSUTCDATETIME(),
            row_version                 INT             NOT NULL CONSTRAINT DF_dictation_runtime_settings_row_version DEFAULT 0,
            CONSTRAINT CK_dictation_runtime_settings_singleton CHECK (id = 1),
            CONSTRAINT CK_dictation_runtime_settings_sleep CHECK (ytdlp_sleep_requests IS NULL OR (ytdlp_sleep_requests >= 0 AND ytdlp_sleep_requests <= 10))
        );
    END;

    -- Chèn dòng mặc định id = 1 (toàn bộ override = NULL => kế thừa application.yaml)
    IF NOT EXISTS (SELECT 1 FROM dbo.dictation_runtime_settings WHERE id = 1)
    BEGIN
        INSERT INTO dbo.dictation_runtime_settings (id, updated_at, row_version)
        VALUES (1, SYSUTCDATETIME(), 0);
    END;

    -- ------------------------------------------------------------------------
    -- 2. Bảng lịch sử thay đổi cấu hình Chính tả (không lưu raw API key)
    -- ------------------------------------------------------------------------
    IF OBJECT_ID(N'dbo.dictation_settings_audit', N'U') IS NULL
    BEGIN
        CREATE TABLE dbo.dictation_settings_audit (
            id          UNIQUEIDENTIFIER NOT NULL CONSTRAINT PK_dictation_settings_audit PRIMARY KEY,
            actor_id    NVARCHAR(64)     NOT NULL,
            action      NVARCHAR(60)     NOT NULL,
            detail      NVARCHAR(1000)   NULL,
            created_at  DATETIME2(6)     NOT NULL CONSTRAINT DF_dictation_settings_audit_created_at DEFAULT SYSUTCDATETIME()
        );
        CREATE INDEX IX_dictation_settings_audit_created_at
            ON dbo.dictation_settings_audit (created_at DESC);
    END;

    COMMIT TRAN;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRAN;
    THROW;
END CATCH;

-- ============================================================================
-- VERIFICATION QUERIES (Xác minh ngay sau khi chạy)
-- ============================================================================
SELECT
    OBJECT_ID(N'dbo.dictation_runtime_settings', N'U') AS settings_table_id,
    OBJECT_ID(N'dbo.dictation_settings_audit', N'U')   AS audit_table_id;

SELECT
    id, stt_base_url, stt_model,
    CASE WHEN stt_api_key IS NULL OR LTRIM(RTRIM(stt_api_key)) = N'' THEN 0 ELSE 1 END AS has_stt_key_override,
    forced_alignment_enabled, ytdlp_cookies_from_browser, ytdlp_force_ipv4,
    ytdlp_sleep_requests, row_version, updated_at
FROM dbo.dictation_runtime_settings;

SELECT COUNT_BIG(*) AS audit_rows FROM dbo.dictation_settings_audit;

-- ============================================================================
-- ROLLBACK SCRIPT (Chỉ chạy khi cần hoàn tác hoàn toàn)
-- Lưu ý: Sao lưu dữ liệu cấu hình/audit trước khi xoá bảng nếu đã có chỉnh sửa.
-- ============================================================================
/*
USE tnenglish_dictation;
SET XACT_ABORT ON;
BEGIN TRAN;
IF OBJECT_ID(N'dbo.dictation_settings_audit', N'U') IS NOT NULL
    DROP TABLE dbo.dictation_settings_audit;
IF OBJECT_ID(N'dbo.dictation_runtime_settings', N'U') IS NOT NULL
    DROP TABLE dbo.dictation_runtime_settings;
COMMIT TRAN;
*/
