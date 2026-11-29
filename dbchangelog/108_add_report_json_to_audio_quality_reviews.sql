/*
108 — Bổ sung cột report_json vào bảng audio_quality_reviews cho Dictation và Shadowing.
Lý do: phiên bản đầu của migration 104 đã chạy trước khi AudioReviewStore bổ sung cột report_json
để lưu snapshot JSON của báo cáo kiểm định tại thời điểm quản trị viên duyệt thủ công.
Idempotent: chỉ thêm cột nếu bảng tồn tại và chưa có cột report_json; giữ nguyên dữ liệu cũ.
*/
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;

IF OBJECT_ID(N'tnenglish_dictation.dbo.audio_quality_reviews', N'U') IS NULL
    THROW 51000, N'Chưa có bảng audio_quality_reviews ở tnenglish_dictation; cần chạy migration 104 trước.', 1;
IF OBJECT_ID(N'tnenglish_shadowing.dbo.audio_quality_reviews', N'U') IS NULL
    THROW 51000, N'Chưa có bảng audio_quality_reviews ở tnenglish_shadowing; cần chạy migration 104 trước.', 1;

BEGIN TRY
    BEGIN TRAN;

    -- Bổ sung cột report_json cho DB Dictation nếu chưa tồn tại.
    IF COL_LENGTH(N'tnenglish_dictation.dbo.audio_quality_reviews', N'report_json') IS NULL
    BEGIN
        ALTER TABLE tnenglish_dictation.dbo.audio_quality_reviews
            ADD report_json NVARCHAR(MAX) NOT NULL
                CONSTRAINT DF_dictation_audio_quality_reviews_report_json DEFAULT N'{}';
        ALTER TABLE tnenglish_dictation.dbo.audio_quality_reviews
            DROP CONSTRAINT DF_dictation_audio_quality_reviews_report_json;
    END;

    -- Bổ sung cột report_json cho DB Shadowing nếu chưa tồn tại.
    IF COL_LENGTH(N'tnenglish_shadowing.dbo.audio_quality_reviews', N'report_json') IS NULL
    BEGIN
        ALTER TABLE tnenglish_shadowing.dbo.audio_quality_reviews
            ADD report_json NVARCHAR(MAX) NOT NULL
                CONSTRAINT DF_shadowing_audio_quality_reviews_report_json DEFAULT N'{}';
        ALTER TABLE tnenglish_shadowing.dbo.audio_quality_reviews
            DROP CONSTRAINT DF_shadowing_audio_quality_reviews_report_json;
    END;

    COMMIT TRAN;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    THROW;
END CATCH;

-- Script xác minh (Verification Queries): kiểm tra đủ cột report_json ở cả hai DB.
SELECT N'Dictation' AS module_name, COLUMN_NAME, DATA_TYPE, IS_NULLABLE
FROM tnenglish_dictation.INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = N'dbo' AND TABLE_NAME = N'audio_quality_reviews' AND COLUMN_NAME = N'report_json';

SELECT N'Shadowing' AS module_name, COLUMN_NAME, DATA_TYPE, IS_NULLABLE
FROM tnenglish_shadowing.INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = N'dbo' AND TABLE_NAME = N'audio_quality_reviews' AND COLUMN_NAME = N'report_json';

/*
ROLLBACK — BREAKING với JAR có AudioReviewStore ghi cột report_json:
1. Dừng dictation-service và shadowing-service, sao lưu bảng audio_quality_reviews ở cả hai DB.
2. Khôi phục JAR cũ không ghi report_json trước khi xóa cột.
3. Chạy khối sau khi đã xác nhận sao lưu:

SET XACT_ABORT ON;
BEGIN TRAN;
IF COL_LENGTH(N'tnenglish_dictation.dbo.audio_quality_reviews', N'report_json') IS NOT NULL
    ALTER TABLE tnenglish_dictation.dbo.audio_quality_reviews DROP COLUMN report_json;
IF COL_LENGTH(N'tnenglish_shadowing.dbo.audio_quality_reviews', N'report_json') IS NOT NULL
    ALTER TABLE tnenglish_shadowing.dbo.audio_quality_reviews DROP COLUMN report_json;
COMMIT TRAN;

-- Xác minh rollback: cả hai giá trị phải NULL.
SELECT COL_LENGTH(N'tnenglish_dictation.dbo.audio_quality_reviews', N'report_json') AS dictation_col,
       COL_LENGTH(N'tnenglish_shadowing.dbo.audio_quality_reviews', N'report_json') AS shadowing_col;
*/
