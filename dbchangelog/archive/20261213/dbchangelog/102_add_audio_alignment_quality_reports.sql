/*
102 — Lưu báo cáo kiểm định căn âm cho Dictation và Shadowing (không đổi nội dung bài).
Mục đích: giữ kết quả/issue + fingerprint nội dung và SHA-256 media xuyên worker/persistence,
để chặn xuất bản khi căn âm chưa đạt hoặc báo cáo đã cũ. Không chứng nhận hồi tố bài cũ.
Các hàng hiện có giữ NULL; không tự xuất bản, sửa transcript/mốc, phát job hoặc gọi STT.
Triển khai schema trước khi khởi động JAR có trường audio_quality_report.
*/
SET NOCOUNT ON;
SET XACT_ABORT ON;

-- Kiểm tra cả hai bảng nguồn trước transaction; thiếu DB/bảng thì dừng, không đổi một nửa.
IF OBJECT_ID(N'tnenglish_dictation.dbo.dictation_lessons', N'U') IS NULL
    THROW 51000, N'Không tìm thấy bảng bài Dictation; dừng migration 102.', 1;
IF OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_lessons', N'U') IS NULL
    THROW 51000, N'Không tìm thấy bảng bài Shadowing; dừng migration 102.', 1;

BEGIN TRY
    BEGIN TRAN;
    -- Thêm cột nullable nên không thay thế hoặc tự sinh báo cáo cho dữ liệu bài cũ.
    IF COL_LENGTH(N'tnenglish_dictation.dbo.dictation_lessons', N'audio_quality_report') IS NULL
        ALTER TABLE tnenglish_dictation.dbo.dictation_lessons ADD audio_quality_report NVARCHAR(MAX) NULL;
    -- Shadowing lưu cùng định dạng JSON dùng chung với Dictation.
    IF COL_LENGTH(N'tnenglish_shadowing.dbo.shadowing_lessons', N'audio_quality_report') IS NULL
        ALTER TABLE tnenglish_shadowing.dbo.shadowing_lessons ADD audio_quality_report NVARCHAR(MAX) NULL;
    COMMIT TRAN;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    THROW;
END CATCH;

-- Xác minh kiểu dữ liệu/cột ở cả hai DB; không đọc khóa hoặc cấu hình provider.
SELECT N'Dictation' AS module_name, c.name, t.name AS type_name, c.max_length, c.is_nullable
FROM tnenglish_dictation.sys.columns c JOIN tnenglish_dictation.sys.types t ON c.user_type_id=t.user_type_id
JOIN tnenglish_dictation.sys.tables b ON c.object_id=b.object_id
WHERE b.name=N'dictation_lessons' AND c.name=N'audio_quality_report';
SELECT N'Shadowing' AS module_name, c.name, t.name AS type_name, c.max_length, c.is_nullable
FROM tnenglish_shadowing.sys.columns c JOIN tnenglish_shadowing.sys.types t ON c.user_type_id=t.user_type_id
JOIN tnenglish_shadowing.sys.tables b ON c.object_id=b.object_id
WHERE b.name=N'shadowing_lessons' AND c.name=N'audio_quality_report';

/*
ROLLBACK — BREAKING với JAR mới: trước hết dừng CHỈ hai service liên quan, sao lưu DB và
export đầy đủ id/audio_quality_report bằng sqlcmd Unicode. Khôi phục JAR cũ trước khi
bỏ cột; không phục hồi toàn DB hoặc ghi đè bài/progress. Khi đã xác nhận backup:

SET XACT_ABORT ON;
BEGIN TRAN;
-- Xoá duy nhất cột báo cáo mới; toàn bộ transcript, media, mốc và trạng thái bài giữ nguyên.
IF COL_LENGTH(N'tnenglish_dictation.dbo.dictation_lessons',N'audio_quality_report') IS NOT NULL
    ALTER TABLE tnenglish_dictation.dbo.dictation_lessons DROP COLUMN audio_quality_report;
IF COL_LENGTH(N'tnenglish_shadowing.dbo.shadowing_lessons',N'audio_quality_report') IS NOT NULL
    ALTER TABLE tnenglish_shadowing.dbo.shadowing_lessons DROP COLUMN audio_quality_report;
COMMIT TRAN;
-- Xác minh rollback: cả hai giá trị phải NULL.
SELECT COL_LENGTH(N'tnenglish_dictation.dbo.dictation_lessons',N'audio_quality_report') AS dictation_column,
       COL_LENGTH(N'tnenglish_shadowing.dbo.shadowing_lessons',N'audio_quality_report') AS shadowing_column;
*/
