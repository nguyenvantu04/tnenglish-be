-- 120: Khắc phục migration 118 không thực thi được vì nvarchar(4096) vượt giới hạn SQL Server.
-- Giữ nguyên file 118; chạy file này thay cho 118 nếu registry chưa được tạo.
-- Dùng nvarchar(max) để giữ đủ ciphertext AES-GCM của API key Unicode tối đa 2000 ký tự.
USE [tnenglish];
GO
SET XACT_ABORT ON;
BEGIN TRY
    BEGIN TRAN;
    -- Tạo bảng phiên bản kết nối; không seed API key hoặc sao chép cấu hình nhà cung cấp.
    IF OBJECT_ID(N'dbo.ai_connection_versions', N'U') IS NULL
    BEGIN
        CREATE TABLE dbo.ai_connection_versions (
            id uniqueidentifier NOT NULL PRIMARY KEY,
            name nvarchar(100) NOT NULL,
            capability varchar(32) NOT NULL CONSTRAINT CK_ai_connection_capability CHECK (capability='TEXT_LLM'),
            base_url nvarchar(300) NOT NULL,
            model nvarchar(160) NOT NULL,
            encrypted_key nvarchar(max) NOT NULL,
            created_by nvarchar(128) NOT NULL,
            created_at datetime2 NOT NULL CONSTRAINT DF_ai_connection_created DEFAULT SYSUTCDATETIME()
        );
    END;
    -- Nếu bảng đã được tạo bởi triển khai khác, chỉ mở rộng dung lượng cột, không thay dữ liệu mã hóa.
    ELSE IF COL_LENGTH(N'dbo.ai_connection_versions', N'encrypted_key') IS NOT NULL
        AND COL_LENGTH(N'dbo.ai_connection_versions', N'encrypted_key') <> -1
        ALTER TABLE dbo.ai_connection_versions ALTER COLUMN encrypted_key nvarchar(max) NOT NULL;

    -- Tạo bảng gán tác vụ, giữ nguyên danh sách tác vụ và revision của migration 118.
    IF OBJECT_ID(N'dbo.ai_task_bindings', N'U') IS NULL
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
    -- Tạo khóa singleton để tuần tự hóa cập nhật binding; không tự gán tác vụ.
    IF OBJECT_ID(N'dbo.ai_registry_mutex', N'U') IS NULL
        CREATE TABLE dbo.ai_registry_mutex(id int NOT NULL PRIMARY KEY CHECK(id=1));
    IF NOT EXISTS (SELECT 1 FROM dbo.ai_registry_mutex WHERE id=1)
        INSERT dbo.ai_registry_mutex(id) VALUES(1);

    -- Tạo bảng audit, không lưu API key hoặc payload nhạy cảm.
    IF OBJECT_ID(N'dbo.ai_registry_audit', N'U') IS NULL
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
END TRY
BEGIN CATCH
    -- Hoàn tác toàn bộ thay đổi của lần chạy nếu có lỗi; trả lỗi cho sqlcmd -b.
    IF XACT_STATE() <> 0 ROLLBACK TRAN;
    THROW;
END CATCH;
GO
-- Xác minh đủ bốn bảng và cột ciphertext không bị giới hạn 4000 ký tự, không đọc khóa mã hóa.
SELECT name FROM sys.tables WHERE name IN ('ai_connection_versions','ai_task_bindings','ai_registry_mutex','ai_registry_audit');
SELECT TYPE_NAME(user_type_id) AS data_type, max_length, is_nullable
FROM sys.columns WHERE object_id=OBJECT_ID(N'dbo.ai_connection_versions') AND name=N'encrypted_key';
-- Xác minh mutex và số bản ghi; kết nối/binding/audit mới phải rỗng, mutex phải có đúng dòng 1.
SELECT id FROM dbo.ai_registry_mutex;
SELECT (SELECT COUNT_BIG(*) FROM dbo.ai_connection_versions) AS connections,
       (SELECT COUNT_BIG(*) FROM dbo.ai_task_bindings) AS bindings,
       (SELECT COUNT_BIG(*) FROM dbo.ai_registry_audit) AS audit_entries;
GO
-- Rollback khi các bảng chưa tồn tại trước migration: tắt registry ở tất cả service, dừng consumer,
-- sao lưu DB và khóa chủ riêng, xác nhận không có dữ liệu cần giữ trước khi chạy khối dưới.
-- Không xóa bảng nếu chúng đã tồn tại trước migration này; khi đó giữ nvarchar(max), không thu hẹp tự động.
-- BEGIN TRAN;
-- DROP TABLE IF EXISTS dbo.ai_registry_audit;
-- DROP TABLE IF EXISTS dbo.ai_task_bindings;
-- DROP TABLE IF EXISTS dbo.ai_registry_mutex;
-- DROP TABLE IF EXISTS dbo.ai_connection_versions;
-- COMMIT TRAN;
-- Không xóa hay thay file khóa chủ khi còn ciphertext hoặc bản sao lưu cần giải mã.
