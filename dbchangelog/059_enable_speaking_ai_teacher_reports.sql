-- ====================================================================================================
-- DATABASE CHANGELOG: 059_enable_speaking_ai_teacher_reports.sql
-- Dự án   : TnEnglish
-- Database: tnenglish_speaking (sở hữu bởi speaking-service). KHÔNG đụng database khác.
-- Mục đích: Bật cờ reports_enabled = 1 và numeric_rubric_enabled = 1 trên bảng cấu hình vận hành
--           dbo.speaking_runtime_settings (id = 1) để người học nhận được nhận xét chi tiết và thang
--           điểm luyện tập 0–4 từ Giáo viên Tiếng Anh AI (Gemini 2.5 Flash) ngay sau mỗi phiên nói.
-- Lý do   : Trước đó bản ghi runtime_settings số 1 đang để reports_enabled = 0 và numeric_rubric_enabled = 0,
--           khiến sau khi hoàn tất phiên nói trang kết quả trả trạng thái UNAVAILABLE (chưa có nhận xét).
-- Tác động: Bảng dbo.speaking_runtime_settings — cập nhật cột reports_enabled, numeric_rubric_enabled,
--           updated_at và tăng row_version thêm 1 cho dòng id = 1. Không BREAKING.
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

-- Bước 1: Kiểm tra an toàn bảng dbo.speaking_runtime_settings và các cột cấu hình tồn tại trước khi cập nhật.
IF OBJECT_ID(N'dbo.speaking_runtime_settings', N'U') IS NOT NULL
   AND COL_LENGTH(N'dbo.speaking_runtime_settings', N'reports_enabled') IS NOT NULL
   AND COL_LENGTH(N'dbo.speaking_runtime_settings', N'numeric_rubric_enabled') IS NOT NULL
BEGIN
    -- Nếu dòng cấu hình mặc định id = 1 đã tồn tại, bật reports_enabled = 1 và numeric_rubric_enabled = 1.
    IF EXISTS (SELECT 1 FROM dbo.speaking_runtime_settings WHERE id = 1)
    BEGIN
        UPDATE dbo.speaking_runtime_settings
        SET reports_enabled = 1,
            numeric_rubric_enabled = 1,
            updated_at = SYSUTCDATETIME(),
            row_version = row_version + 1
        WHERE id = 1
          AND (ISNULL(reports_enabled, 0) <> 1 OR numeric_rubric_enabled <> 1);
    END
    ELSE
    BEGIN
        -- Nếu dòng id = 1 chưa tồn tại (môi trường mới), khởi tạo dòng mặc định với nhận xét AI bật sẵn.
        INSERT INTO dbo.speaking_runtime_settings (
            id, catalog_enabled, new_sessions_enabled, realtime_enabled, webrtc_enabled,
            turn_based_enabled, reports_enabled, topic_speaking_enabled, free_talk_enabled,
            numeric_rubric_enabled, live_objective_eval_enabled, daily_quota_seconds,
            retention_days, default_voice, updated_by, updated_at, row_version
        )
        VALUES (
            1, 1, 1, 1, 1,
            0, 1, 0, 0,
            1, 1, 1800,
            30, N'Aoede', N'migration-059', SYSUTCDATETIME(), 1
        );
    END;
END;

COMMIT TRAN;
GO

-- ====================================================================================================
-- SCRIPT XÁC MINH (VERIFICATION QUERIES)
-- Kiểm tra lại trạng thái cấu hình vận hành ngay sau khi áp dụng thay đổi.
-- ====================================================================================================
SELECT id,
       reports_enabled,
       numeric_rubric_enabled,
       live_objective_eval_enabled,
       realtime_enabled,
       webrtc_enabled,
       row_version,
       updated_at
FROM dbo.speaking_runtime_settings
WHERE id = 1;
GO

-- ====================================================================================================
-- KỊCH BẢN ROLLBACK (HOÀN TÁC KHI CẦN)
-- Tắt lại cờ reports_enabled = 0 và numeric_rubric_enabled = 0 trên dòng id = 1.
-- ====================================================================================================
/*
USE tnenglish_speaking;
GO
BEGIN TRAN;
IF OBJECT_ID(N'dbo.speaking_runtime_settings', N'U') IS NOT NULL
   AND EXISTS (SELECT 1 FROM dbo.speaking_runtime_settings WHERE id = 1)
BEGIN
    UPDATE dbo.speaking_runtime_settings
    SET reports_enabled = 0,
        numeric_rubric_enabled = 0,
        updated_at = SYSUTCDATETIME(),
        row_version = row_version + 1
    WHERE id = 1;
END;
COMMIT TRAN;
GO
SELECT id, reports_enabled, numeric_rubric_enabled, row_version
FROM dbo.speaking_runtime_settings
WHERE id = 1;
GO
*/
