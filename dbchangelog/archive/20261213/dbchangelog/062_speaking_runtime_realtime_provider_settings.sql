-- ====================================================================================================
-- DATABASE CHANGELOG: 062_speaking_runtime_realtime_provider_settings.sql
-- Dự án   : TnEnglish
-- Database: tnenglish_speaking (sở hữu bởi speaking-service). KHÔNG đụng database khác.
-- Mục đích: Bổ sung 3 cột cấu hình AI Hội thoại Realtime (Gemini Live) trên bảng
--           dbo.speaking_runtime_settings để quản trị viên có thể cấu hình Endpoint, Model và
--           API Key ngay trên trang Admin (có kiểm tra hỗ trợ bidiGenerateContent trước khi lưu),
--           áp dụng ngay cho phiên nói mới và đồng bộ xuống speaking-agent mà không cần sửa YAML.
-- Lý do   : Khi để NULL/rỗng trong DB, hệ thống tự động dùng fallback từ application.yaml / env
--           (và worker dùng GOOGLE_API_KEY mặc định). Có nút Khôi phục mặc định 1 click để xóa
--           đồng bộ cả 3 cột về NULL, tránh rơi vào trạng thái nửa cấu hình.
-- Tác động: Bảng dbo.speaking_runtime_settings — thêm 3 cột NULLABLE:
--           - realtime_base_url NVARCHAR(300) NULL
--           - realtime_model    NVARCHAR(120) NULL
--           - realtime_api_key  NVARCHAR(500) NULL
--           Không BREAKING (các cột mới đều cho phép NULL và tương thích ngược hoàn toàn).
-- Ngày    : 2026-11-26
-- ====================================================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

USE tnenglish_speaking;
GO

BEGIN TRAN;

-- Bước 1: Kiểm tra bảng dbo.speaking_runtime_settings tồn tại và thêm cột realtime_base_url nếu chưa có.
IF OBJECT_ID(N'dbo.speaking_runtime_settings', N'U') IS NOT NULL
   AND COL_LENGTH(N'dbo.speaking_runtime_settings', N'realtime_base_url') IS NULL
BEGIN
    ALTER TABLE dbo.speaking_runtime_settings
        ADD realtime_base_url NVARCHAR(300) NULL;
END;

-- Bước 2: Thêm cột realtime_model để lưu model Gemini Live hỗ trợ bidiGenerateContent.
IF OBJECT_ID(N'dbo.speaking_runtime_settings', N'U') IS NOT NULL
   AND COL_LENGTH(N'dbo.speaking_runtime_settings', N'realtime_model') IS NULL
BEGIN
    ALTER TABLE dbo.speaking_runtime_settings
        ADD realtime_model NVARCHAR(120) NULL;
END;

-- Bước 3: Thêm cột realtime_api_key (ghi 1 chiều từ Admin; API vận hành không bao giờ trả lại giá trị gốc).
IF OBJECT_ID(N'dbo.speaking_runtime_settings', N'U') IS NOT NULL
   AND COL_LENGTH(N'dbo.speaking_runtime_settings', N'realtime_api_key') IS NULL
BEGIN
    ALTER TABLE dbo.speaking_runtime_settings
        ADD realtime_api_key NVARCHAR(500) NULL;
END;

COMMIT TRAN;
GO

-- ====================================================================================================
-- SCRIPT XÁC MINH (VERIFICATION QUERIES)
-- Kiểm tra cấu trúc 3 cột mới trên dbo.speaking_runtime_settings và trạng thái bản ghi id = 1.
-- Lưu ý: Chỉ kiểm tra cờ đã cấu hình (has_db_realtime_api_key), tuyệt đối không in khóa bí mật.
-- ====================================================================================================
SELECT c.name AS column_name,
       t.name AS data_type,
       c.max_length,
       c.is_nullable
FROM sys.columns c
JOIN sys.types t ON c.user_type_id = t.user_type_id
WHERE c.object_id = OBJECT_ID(N'dbo.speaking_runtime_settings')
  AND c.name IN (N'realtime_base_url', N'realtime_model', N'realtime_api_key')
ORDER BY c.column_id;
GO

SELECT id,
       text_base_url,
       text_model,
       CASE WHEN text_api_key IS NOT NULL AND LEN(LTRIM(RTRIM(text_api_key))) > 0 THEN 1 ELSE 0 END AS has_db_text_api_key,
       realtime_base_url,
       realtime_model,
       CASE WHEN realtime_api_key IS NOT NULL AND LEN(LTRIM(RTRIM(realtime_api_key))) > 0 THEN 1 ELSE 0 END AS has_db_realtime_api_key,
       row_version,
       updated_at
FROM dbo.speaking_runtime_settings
WHERE id = 1;
GO

-- ====================================================================================================
-- KỊCH BẢN ROLLBACK (HOÀN TÁC KHI CẦN)
-- Xóa 3 cột cấu hình AI Realtime khỏi bảng dbo.speaking_runtime_settings.
-- LƯU Ý: Chỉ chạy rollback sau khi dừng phiên bản speaking-service map 3 cột này (Hibernate validate).
-- ====================================================================================================
/*
USE tnenglish_speaking;
GO
BEGIN TRAN;
IF OBJECT_ID(N'dbo.speaking_runtime_settings', N'U') IS NOT NULL
BEGIN
    IF COL_LENGTH(N'dbo.speaking_runtime_settings', N'realtime_api_key') IS NOT NULL
        ALTER TABLE dbo.speaking_runtime_settings DROP COLUMN realtime_api_key;
    IF COL_LENGTH(N'dbo.speaking_runtime_settings', N'realtime_model') IS NOT NULL
        ALTER TABLE dbo.speaking_runtime_settings DROP COLUMN realtime_model;
    IF COL_LENGTH(N'dbo.speaking_runtime_settings', N'realtime_base_url') IS NOT NULL
        ALTER TABLE dbo.speaking_runtime_settings DROP COLUMN realtime_base_url;
END;
COMMIT TRAN;
GO
*/
