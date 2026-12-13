-- 122: Mở rộng registry theo giao thức; không tạo credentials, không gán hoặc bật provider tự động.
-- Chạy sau 120 và 121. Phải nâng cấp API/consumer cùng phiên bản trước khi sử dụng tác vụ mới.
USE [tnenglish];
GO
SET XACT_ABORT ON;
BEGIN TRY
    BEGIN TRAN;
    -- Chặn chạy sai thứ tự để không tạo một registry thiếu bảng/khóa/audit.
    IF OBJECT_ID(N'dbo.ai_connection_versions',N'U') IS NULL OR OBJECT_ID(N'dbo.ai_task_bindings',N'U') IS NULL
        THROW 50122,N'Cần áp dụng migration 120 trước.',1;
    IF OBJECT_ID(N'dbo.ai_call_events',N'U') IS NULL OR OBJECT_ID(N'dbo.ai_runtime_heartbeats',N'U') IS NULL
        THROW 50123,N'Cần áp dụng migration 121 trước.',1;
    -- Bổ sung metadata không bí mật; api_secret được mã hóa riêng, không trộn vào URL hoặc model.
    IF COL_LENGTH(N'dbo.ai_connection_versions',N'region') IS NULL
        ALTER TABLE dbo.ai_connection_versions ADD region nvarchar(80) NOT NULL CONSTRAINT DF_ai_connection_region DEFAULT N'';
    IF COL_LENGTH(N'dbo.ai_connection_versions',N'voice') IS NULL
        ALTER TABLE dbo.ai_connection_versions ADD voice nvarchar(160) NOT NULL CONSTRAINT DF_ai_connection_voice DEFAULT N'';
    IF COL_LENGTH(N'dbo.ai_connection_versions',N'encrypted_secret') IS NULL
        ALTER TABLE dbo.ai_connection_versions ADD encrypted_secret nvarchar(max) NULL;
    IF COL_LENGTH(N'dbo.ai_connection_versions',N'agent_name') IS NULL
        ALTER TABLE dbo.ai_connection_versions ADD agent_name nvarchar(100) NOT NULL CONSTRAINT DF_ai_connection_agent DEFAULT N'';
    -- Thay constraint theo danh sách giao thức đã có adapter; không cho model chat đóng vai realtime/STT/TTS.
    IF EXISTS(SELECT 1 FROM sys.check_constraints WHERE parent_object_id=OBJECT_ID(N'dbo.ai_connection_versions') AND name=N'CK_ai_connection_capability')
        ALTER TABLE dbo.ai_connection_versions DROP CONSTRAINT CK_ai_connection_capability;
    ALTER TABLE dbo.ai_connection_versions WITH CHECK ADD CONSTRAINT CK_ai_connection_capability
        CHECK(capability IN ('TEXT_LLM','STT_OPENAI','REALTIME_GEMINI','AZURE_PRONUNCIATION','TTS_GEMINI','TTS_ELEVENLABS','LIVEKIT'));
    -- Mở danh mục binding cho các luồng có consumer; không sửa binding hiện hữu.
    IF EXISTS(SELECT 1 FROM sys.check_constraints WHERE parent_object_id=OBJECT_ID(N'dbo.ai_task_bindings') AND name=N'CK_ai_binding_task')
        ALTER TABLE dbo.ai_task_bindings DROP CONSTRAINT CK_ai_binding_task;
    ALTER TABLE dbo.ai_task_bindings WITH CHECK ADD CONSTRAINT CK_ai_binding_task CHECK(task IN
        ('reading.explanation','writing.grading','vocabulary.context-reading','vocabulary.word-lookup','speaking.text',
         'dictation.stt','shadowing.stt','speaking.stt','shadowing.pronunciation','speaking.realtime',
         'speaking.voice-preview','speaking.tts','speaking.livekit'));
    -- Heartbeat hỗ trợ các pin mới. Sự kiện cuộc gọi vẫn chỉ thu LLM văn bản trong đợt này.
    IF EXISTS(SELECT 1 FROM sys.check_constraints WHERE parent_object_id=OBJECT_ID(N'dbo.ai_runtime_heartbeats') AND name=N'CK_ai_runtime_task')
        ALTER TABLE dbo.ai_runtime_heartbeats DROP CONSTRAINT CK_ai_runtime_task;
    ALTER TABLE dbo.ai_runtime_heartbeats WITH CHECK ADD CONSTRAINT CK_ai_runtime_task CHECK(task IN
        ('reading.explanation','writing.grading','vocabulary.context-reading','vocabulary.word-lookup','speaking.text',
         'dictation.stt','shadowing.stt','speaking.stt','shadowing.pronunciation','speaking.realtime',
         'speaking.voice-preview','speaking.tts','speaking.livekit'));
    COMMIT TRAN;
END TRY
BEGIN CATCH
    -- Lỗi bất kỳ phải hoàn tác toàn bộ để không để lại schema nửa chừng.
    IF XACT_STATE()<>0 ROLLBACK TRAN;
    THROW;
END CATCH;
GO
-- Xác minh cột và constraint; tuyệt đối không xuất ciphertext hoặc khóa chủ.
SELECT name,TYPE_NAME(user_type_id) AS data_type,max_length FROM sys.columns
WHERE object_id=OBJECT_ID(N'dbo.ai_connection_versions') AND name IN ('region','voice','encrypted_secret','agent_name');
SELECT name,definition,is_not_trusted FROM sys.check_constraints
WHERE name IN ('CK_ai_connection_capability','CK_ai_binding_task','CK_ai_runtime_task');
SELECT capability,COUNT_BIG(*) AS versions FROM dbo.ai_connection_versions GROUP BY capability;
GO
-- Rollback có kiểm soát (BREAKING nếu đã dùng loại mới): dừng/drain consumer và API, tắt registry,
-- sao lưu DB và khóa chủ. Khôi phục backup trước migration nếu cần quay về ứng dụng cũ.
-- Không tự xóa kết nối/binding/audit mới: ciphertext cần được giữ cùng khóa chủ để phục hồi.
-- Nếu CHƯA tạo loại mới, có thể giữ cột mở rộng và constraint rộng khi rollback mã nguồn;
-- ứng dụng cũ chỉ an toàn khi không có binding/connection capability khác TEXT_LLM.
-- Xác minh điều kiện rollback không phá dữ liệu bằng truy vấn dưới; nếu có dòng, dùng backup có phối hợp.
-- SELECT id,capability FROM dbo.ai_connection_versions WHERE capability<>'TEXT_LLM';
-- SELECT task FROM dbo.ai_task_bindings WHERE task NOT IN ('reading.explanation','writing.grading','vocabulary.context-reading','vocabulary.word-lookup','speaking.text');
