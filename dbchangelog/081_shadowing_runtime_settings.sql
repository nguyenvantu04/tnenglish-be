-- ============================================================================
-- 081_shadowing_runtime_settings.sql
-- Mục đích:
--   Tạo bảng cấu hình vận hành (singleton id = 1) và bảng lịch sử cập nhật
--   (audit log) cho dịch vụ Shadowing (tnenglish_shadowing), cho phép quản trị
--   viên cấu hình trực tiếp trên giao diện:
--     1. Azure Speech Pronunciation Assessment (vùng + API Key) cho chế độ
--        chấm phát âm chuyên sâu gói Premium/Admin.
--     2. Nhà cung cấp nhận dạng giọng nói Whisper (Base URL, Model, API Key)
--        cho chế độ chấm cơ bản và luồng import bài học tự động.
--     3. Bật/tắt căn chỉnh mốc âm thanh chính xác khi import bài mới.
--   Dùng kiểu DATETIMEOFFSET(6) khớp hoàn toàn với Hibernate 6 cho Instant.
-- Tương thích ngược: KHÔNG BREAKING (chỉ tạo bảng mới).
-- Database áp dụng: tnenglish_shadowing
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

USE tnenglish_shadowing;

IF DB_NAME() <> N'tnenglish_shadowing'
    THROW 51081, N'Script phải chạy trong cơ sở dữ liệu tnenglish_shadowing.', 1;

BEGIN TRY
    BEGIN TRAN;

    IF OBJECT_ID(N'dbo.shadowing_runtime_settings', N'U') IS NULL
    BEGIN
        CREATE TABLE dbo.shadowing_runtime_settings (
            id                          INT                NOT NULL CONSTRAINT PK_shadowing_runtime_settings PRIMARY KEY,
            -- Chấm phát âm chuyên sâu (Azure Speech)
            azure_region                NVARCHAR(64)       NULL,
            azure_speech_key            NVARCHAR(500)      NULL,
            -- Nhận dạng giọng nói (Chấm cơ bản & Tạo học liệu)
            stt_base_url                NVARCHAR(300)      NULL,
            stt_model                   NVARCHAR(120)      NULL,
            stt_api_key                 NVARCHAR(500)      NULL,
            -- Căn chỉnh mốc âm thanh chính xác khi import
            forced_alignment_enabled    BIT                NULL,
            -- Chống giới hạn khi tải YouTube
            ytdlp_cookies_file          NVARCHAR(500)      NULL,
            ytdlp_cookies_from_browser  NVARCHAR(40)       NULL,
            ytdlp_proxy                 NVARCHAR(300)      NULL,
            ytdlp_pot_provider_url      NVARCHAR(300)      NULL,
            ytdlp_force_ipv4            BIT                NULL,
            -- Phiên bản và dấu vết cập nhật
            updated_by                  NVARCHAR(64)       NULL,
            updated_at                  DATETIMEOFFSET(6)  NOT NULL CONSTRAINT DF_shadowing_runtime_settings_updated_at DEFAULT SYSUTCDATETIME(),
            row_version                 INT                NOT NULL CONSTRAINT DF_shadowing_runtime_settings_row_version DEFAULT 0,
            CONSTRAINT CK_shadowing_runtime_settings_singleton CHECK (id = 1)
        );
    END;

    IF NOT EXISTS (SELECT 1 FROM dbo.shadowing_runtime_settings WHERE id = 1)
    BEGIN
        INSERT INTO dbo.shadowing_runtime_settings (id, updated_at, row_version)
        VALUES (1, SYSUTCDATETIME(), 0);
    END;

    IF OBJECT_ID(N'dbo.shadowing_settings_audit', N'U') IS NULL
    BEGIN
        CREATE TABLE dbo.shadowing_settings_audit (
            id          UNIQUEIDENTIFIER   NOT NULL CONSTRAINT PK_shadowing_settings_audit PRIMARY KEY,
            actor_id    NVARCHAR(64)       NOT NULL,
            action      NVARCHAR(60)       NOT NULL,
            detail      NVARCHAR(1000)     NULL,
            created_at  DATETIMEOFFSET(6)  NOT NULL CONSTRAINT DF_shadowing_settings_audit_created_at DEFAULT SYSUTCDATETIME()
        );
        CREATE INDEX IX_shadowing_settings_audit_created_at
            ON dbo.shadowing_settings_audit (created_at DESC);
    END;

    COMMIT TRAN;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRAN;
    THROW;
END CATCH;

-- ============================================================================
-- VERIFICATION QUERIES
-- ============================================================================
SELECT
    OBJECT_ID(N'dbo.shadowing_runtime_settings', N'U') AS settings_table_id,
    OBJECT_ID(N'dbo.shadowing_settings_audit', N'U')   AS audit_table_id;

SELECT id, azure_region, stt_base_url, stt_model, forced_alignment_enabled, row_version, updated_at
FROM dbo.shadowing_runtime_settings;

-- ============================================================================
-- ROLLBACK SCRIPT
-- ============================================================================
/*
USE tnenglish_shadowing;
SET XACT_ABORT ON;
BEGIN TRAN;
IF OBJECT_ID(N'dbo.shadowing_settings_audit', N'U') IS NOT NULL
    DROP TABLE dbo.shadowing_settings_audit;
IF OBJECT_ID(N'dbo.shadowing_runtime_settings', N'U') IS NOT NULL
    DROP TABLE dbo.shadowing_runtime_settings;
COMMIT TRAN;
*/
