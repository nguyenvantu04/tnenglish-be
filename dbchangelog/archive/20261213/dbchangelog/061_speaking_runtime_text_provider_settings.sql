-- ====================================================================================================
-- DATABASE CHANGELOG: 061_speaking_runtime_text_provider_settings.sql
-- Dự án   : TnEnglish
-- Database: tnenglish_speaking (sở hữu bởi speaking-service). KHÔNG đụng database khác.
-- Mục đích: Bổ sung 3 cột cấu hình provider chấm điểm / nhận xét chuẩn OpenAI-compatible
--           (text_base_url, text_model, text_api_key) trên bảng dbo.speaking_runtime_settings
--           để quản trị viên có thể thay đổi provider/model và kiểm tra kết nối trực tiếp trên
--           giao diện Admin mà không cần sửa application.yaml hay khởi động lại service.
-- Lý do   : Gemini Live chỉ dùng cho hội thoại giọng nói realtime; phần nhận xét từng lượt,
--           đánh giá mục tiêu và báo cáo Giáo viên AI dùng provider OpenAI-compatible tùy chỉnh.
--           Khi để NULL/rỗng trong DB, hệ thống tự động dùng fallback từ application.yaml / env.
-- Tác động: Bảng dbo.speaking_runtime_settings — thêm 3 cột NULLABLE:
--           - text_base_url NVARCHAR(300) NULL
--           - text_model    NVARCHAR(120) NULL
--           - text_api_key  NVARCHAR(500) NULL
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

-- Bước 1: Kiểm tra bảng dbo.speaking_runtime_settings tồn tại và thêm cột text_base_url nếu chưa có.
IF OBJECT_ID(N'dbo.speaking_runtime_settings', N'U') IS NOT NULL
   AND COL_LENGTH(N'dbo.speaking_runtime_settings', N'text_base_url') IS NULL
BEGIN
    ALTER TABLE dbo.speaking_runtime_settings
        ADD text_base_url NVARCHAR(300) NULL;
END;

-- Bước 2: Thêm cột text_model nếu chưa có để lưu tên model tùy chỉnh (vd: gpt-4o-mini, deepseek-chat...).
IF OBJECT_ID(N'dbo.speaking_runtime_settings', N'U') IS NOT NULL
   AND COL_LENGTH(N'dbo.speaking_runtime_settings', N'text_model') IS NULL
BEGIN
    ALTER TABLE dbo.speaking_runtime_settings
        ADD text_model NVARCHAR(120) NULL;
END;

-- Bước 3: Thêm cột text_api_key nếu chưa có (chỉ ghi một chiều từ Admin, API không bao giờ trả lại giá trị gốc).
IF OBJECT_ID(N'dbo.speaking_runtime_settings', N'U') IS NOT NULL
   AND COL_LENGTH(N'dbo.speaking_runtime_settings', N'text_api_key') IS NULL
BEGIN
    ALTER TABLE dbo.speaking_runtime_settings
        ADD text_api_key NVARCHAR(500) NULL;
END;

COMMIT TRAN;
GO

-- ====================================================================================================
-- SCRIPT XÁC MINH (VERIFICATION QUERIES)
-- Kiểm tra cấu trúc 3 cột mới trên dbo.speaking_runtime_settings và trạng thái bản ghi id = 1.
-- Lưu ý: Chỉ kiểm tra cờ đã cấu hình (HAS_KEY), không in giá trị khóa bí mật.
-- ====================================================================================================
SELECT c.name AS column_name,
       t.name AS data_type,
       c.max_length,
       c.is_nullable
FROM sys.columns c
JOIN sys.types t ON c.user_type_id = t.user_type_id
WHERE c.object_id = OBJECT_ID(N'dbo.speaking_runtime_settings')
  AND c.name IN (N'text_base_url', N'text_model', N'text_api_key')
ORDER BY c.column_id;
GO

SELECT id,
       text_base_url,
       text_model,
       CASE WHEN text_api_key IS NOT NULL AND LEN(LTRIM(RTRIM(text_api_key))) > 0 THEN 1 ELSE 0 END AS has_db_api_key,
       row_version,
       updated_at
FROM dbo.speaking_runtime_settings
WHERE id = 1;
GO

-- ====================================================================================================
-- KỊCH BẢN ROLLBACK (HOÀN TÁC KHI CẦN)
-- Xóa 3 cột cấu hình provider OpenAI-compatible khỏi bảng dbo.speaking_runtime_settings.
-- LƯU Ý: Chỉ chạy rollback sau khi đã dừng/hạ phiên bản speaking-service không còn map 3 cột này
-- vì Hibernate đang chạy ở chế độ ddl-auto: validate.
-- ====================================================================================================
/*
USE tnenglish_speaking;
GO
BEGIN TRAN;
IF OBJECT_ID(N'dbo.speaking_runtime_settings', N'U') IS NOT NULL
BEGIN
    IF COL_LENGTH(N'dbo.speaking_runtime_settings', N'text_api_key') IS NOT NULL
        ALTER TABLE dbo.speaking_runtime_settings DROP COLUMN text_api_key;
    IF COL_LENGTH(N'dbo.speaking_runtime_settings', N'text_model') IS NOT NULL
        ALTER TABLE dbo.speaking_runtime_settings DROP COLUMN text_model;
    IF COL_LENGTH(N'dbo.speaking_runtime_settings', N'text_base_url') IS NOT NULL
        ALTER TABLE dbo.speaking_runtime_settings DROP COLUMN text_base_url;
END;
COMMIT TRAN;
GO
*/
