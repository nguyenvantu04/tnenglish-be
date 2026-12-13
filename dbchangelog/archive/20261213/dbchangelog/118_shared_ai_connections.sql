-- 118: Registry kết nối AI TEXT_LLM tại DB tnenglish; không sao chép khóa cũ hoặc tự gán tác vụ.
-- Triển khai mã mới trước/sau script đều giữ cấu hình cũ khi app.ai-registry.enabled=false.
USE [tnenglish];
GO
SET XACT_ABORT ON;
BEGIN TRAN;
-- Phiên bản kết nối bất biến; khóa chỉ lưu dạng AES-GCM do ứng dụng mã hóa.
IF OBJECT_ID(N'dbo.ai_connection_versions',N'U') IS NULL
BEGIN
    CREATE TABLE dbo.ai_connection_versions (
        id uniqueidentifier NOT NULL PRIMARY KEY,
        name nvarchar(100) NOT NULL,
        capability varchar(32) NOT NULL CONSTRAINT CK_ai_connection_capability CHECK (capability='TEXT_LLM'),
        base_url nvarchar(300) NOT NULL,
        model nvarchar(160) NOT NULL,
        encrypted_key nvarchar(4096) NOT NULL,
        created_by nvarchar(128) NOT NULL,
        created_at datetime2 NOT NULL CONSTRAINT DF_ai_connection_created DEFAULT SYSUTCDATETIME()
    );
END;
-- Mỗi lần gán tạo một revision dưới khóa hàng mutex; NULL nghĩa là dùng cấu hình cũ.
IF OBJECT_ID(N'dbo.ai_task_bindings',N'U') IS NULL
BEGIN
    CREATE TABLE dbo.ai_task_bindings (
        task varchar(64) NOT NULL PRIMARY KEY,
        connection_id uniqueidentifier NULL REFERENCES dbo.ai_connection_versions(id),
        revision bigint NOT NULL CONSTRAINT DF_ai_binding_revision DEFAULT 0,
        updated_by nvarchar(128) NOT NULL,
        updated_at datetime2 NOT NULL CONSTRAINT DF_ai_binding_updated DEFAULT SYSUTCDATETIME(),
        CONSTRAINT CK_ai_binding_task CHECK (task IN ('reading.explanation','writing.grading','vocabulary.context-reading','vocabulary.word-lookup','speaking.text'))
    );
END;
-- Khóa singleton tuần tự hóa cập nhật/khởi tạo binding và kiểm tra optimistic concurrency.
IF OBJECT_ID(N'dbo.ai_registry_mutex',N'U') IS NULL
    CREATE TABLE dbo.ai_registry_mutex(id int NOT NULL PRIMARY KEY CHECK(id=1));
IF NOT EXISTS(SELECT 1 FROM dbo.ai_registry_mutex WHERE id=1)
    INSERT dbo.ai_registry_mutex(id) VALUES(1);
-- Audit không lưu khóa hoặc payload nhạy cảm; không xóa lịch sử kết nối đang dùng.
IF OBJECT_ID(N'dbo.ai_registry_audit',N'U') IS NULL
BEGIN
    CREATE TABLE dbo.ai_registry_audit (
        id bigint IDENTITY PRIMARY KEY,
        action varchar(32) NOT NULL,
        task varchar(64) NULL,
        connection_id uniqueidentifier NULL,
        actor nvarchar(128) NOT NULL,
        created_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME()
    );
END;
COMMIT TRAN;
-- Xác minh cấu trúc và trạng thái gán; tuyệt đối không SELECT encrypted_key trong bàn giao.
SELECT name FROM sys.tables WHERE name IN ('ai_connection_versions','ai_task_bindings','ai_registry_mutex','ai_registry_audit');
SELECT id,name,capability,base_url,model,created_at FROM dbo.ai_connection_versions;
SELECT task,connection_id,revision,updated_at FROM dbo.ai_task_bindings;
GO
-- Rollback: trước tiên tắt app.ai-registry.enabled ở tất cả service rồi khởi động lại.
-- Sao lưu DB cùng file master-key ngoài DB trước khi xóa. Chỉ chạy khối dưới khi đã xác nhận không còn consumer.
-- BEGIN TRAN;
-- DROP TABLE IF EXISTS dbo.ai_registry_audit;
-- DROP TABLE IF EXISTS dbo.ai_task_bindings;
-- DROP TABLE IF EXISTS dbo.ai_registry_mutex;
-- DROP TABLE IF EXISTS dbo.ai_connection_versions;
-- COMMIT TRAN;
-- Xóa file master-key chỉ khi không còn dữ liệu mã hóa cần phục hồi.
