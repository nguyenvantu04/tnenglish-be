-- 121: Thu thập heartbeat runtime và lời gọi AI văn bản thật, không lưu khóa/prompt/user ID/nội dung phản hồi.
-- Áp dụng sau 120; cấp quyền SELECT/INSERT/UPDATE/DELETE tối thiểu trên hai bảng cho service phát telemetry.
USE [tnenglish];
GO
SET XACT_ABORT ON;
BEGIN TRY
    BEGIN TRAN;
    -- Mỗi tiến trình có instance_id riêng; bản heartbeat cũ không bị tiến trình mới ghi đè.
    IF OBJECT_ID(N'dbo.ai_runtime_heartbeats', N'U') IS NULL
    BEGIN
        CREATE TABLE dbo.ai_runtime_heartbeats (
            instance_id uniqueidentifier NOT NULL,
            task varchar(64) NOT NULL,
            registry_enabled bit NOT NULL,
            source varchar(16) NOT NULL,
            connection_id uniqueidentifier NULL,
            started_at datetime2 NOT NULL,
            last_seen_at datetime2 NOT NULL,
            dropped_events bigint NOT NULL,
            CONSTRAINT PK_ai_runtime_heartbeats PRIMARY KEY(instance_id,task),
            CONSTRAINT CK_ai_runtime_source CHECK(source IN ('SHARED','MODULE','UNRESOLVED')),
            CONSTRAINT CK_ai_runtime_task CHECK(task IN ('reading.explanation','writing.grading','vocabulary.context-reading','vocabulary.word-lookup','speaking.text'))
        );
    END;
    -- Mỗi dòng là một lời gọi adapter LLM (không gồm probe Admin); retry transport nội bộ tính cùng lời gọi.
    -- Không gắn FK để việc lưu telemetry không phụ thuộc vòng đời kết nối và không chặn nghiệp vụ.
    IF OBJECT_ID(N'dbo.ai_call_events', N'U') IS NULL
    BEGIN
        CREATE TABLE dbo.ai_call_events (
            id bigint IDENTITY NOT NULL PRIMARY KEY,
            instance_id uniqueidentifier NOT NULL,
            task varchar(64) NOT NULL,
            connection_id uniqueidentifier NULL,
            outcome varchar(24) NOT NULL,
            latency_ms bigint NOT NULL,
            occurred_at datetime2 NOT NULL,
            CONSTRAINT CK_ai_call_latency CHECK(latency_ms>=0),
            CONSTRAINT CK_ai_call_outcome CHECK(outcome IN ('SUCCESS','AUTH_FAILED','RATE_LIMITED','TIMEOUT','INVALID_RESPONSE','PROVIDER_ERROR')),
            CONSTRAINT CK_ai_call_task CHECK(task IN ('reading.explanation','writing.grading','vocabulary.context-reading','vocabulary.word-lookup','speaking.text'))
        );
    END;
    -- Index phục vụ bộ lọc thời gian/tác vụ/kết nối; chỉ tạo nếu chưa có.
    IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.ai_call_events') AND name=N'IX_ai_call_events_time')
        CREATE INDEX IX_ai_call_events_time ON dbo.ai_call_events(occurred_at DESC) INCLUDE(task,connection_id,outcome,latency_ms);
    COMMIT TRAN;
END TRY
BEGIN CATCH
    -- Đảm bảo lỗi tạo schema không để lại một phần thay đổi.
    IF XACT_STATE()<>0 ROLLBACK TRAN;
    THROW;
END CATCH;
GO
-- Xác minh schema và số bản ghi, không SELECT dữ liệu credentials từ bảng registry.
SELECT name FROM sys.tables WHERE name IN ('ai_runtime_heartbeats','ai_call_events');
SELECT COUNT_BIG(*) AS heartbeat_rows FROM dbo.ai_runtime_heartbeats;
SELECT COUNT_BIG(*) AS call_rows FROM dbo.ai_call_events;
GO
-- Rollback: tắt app.ai-monitoring.enabled ở consumer, khởi động lại có kiểm soát và sao lưu dữ liệu giám sát.
-- Chỉ xóa hai bảng mới; không tác động registry, binding hoặc dữ liệu bài học.
-- BEGIN TRAN;
-- DROP TABLE IF EXISTS dbo.ai_call_events;
-- DROP TABLE IF EXISTS dbo.ai_runtime_heartbeats;
-- COMMIT TRAN;
