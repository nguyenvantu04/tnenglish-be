-- ====================================================================================================
-- DATABASE CHANGELOG: 009_add_word_timing_json_to_dictation_sentences.sql
-- Dự án: TnEnglish (English Learning Platform)
-- Database: Microsoft SQL Server (tnenglish)
-- Mục đích: Thêm cột `word_timings` (JSON) vào bảng dictation_sentences để lưu mốc thời gian
--          của từng CUE (một từ) tạo nên câu.
-- Bối cảnh: Pipeline xử lý phụ đề YouTube đã có sẵn mốc thời gian theo từ (caption json3
--          chứa `tOffsetMs` cho từng từ) nhưng trước đây bị vứt đi khi gom các cue thành câu.
--          Lưu lại mốc này cho phép giao diện tua đến CHÍNH XÁC từ mà người học bấm vào —
--          tính năng "bấm vào từ gõ sai để nghe lại đúng từ đó".
--          Cột NULL với các câu cũ và với nguồn caption không có mốc theo từ; giao diện tự
--          fallback sang nghe lại cả câu khi thiếu dữ liệu.
-- Ngày thực hiện: 2026-10-21
-- ====================================================================================================

USE tnenglish;
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 1: KIỂM TRA BẢNG TỒN TẠI
-- Script phải an toàn khi chạy nhiều lần (idempotent) và không được làm hỏng dữ liệu đang có.
-- ----------------------------------------------------------------------------------------------------
IF OBJECT_ID('dbo.dictation_sentences', 'U') IS NULL
BEGIN
    PRINT N'[LỖI] Bảng dbo.dictation_sentences không tồn tại. Vui lòng chạy ứng dụng để Hibernate sinh bảng trước.';
    RETURN;
END
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 2: THÊM CỘT `word_timings`
-- NVARCHAR(MAX) lưu JSON dạng: [{"text":"the","start":1.52,"end":1.76}, ...]
-- Cho phép NULL vì nhiều bài cũ không có mốc thời gian theo từ.
-- ----------------------------------------------------------------------------------------------------
IF COL_LENGTH('dbo.dictation_sentences', 'word_timings') IS NULL
BEGIN
    PRINT N'[THÊM CỘT] Thêm cột word_timings (NVARCHAR(MAX) NULL) vào bảng dbo.dictation_sentences';

    BEGIN TRANSACTION;

    ALTER TABLE dbo.dictation_sentences
        ADD word_timings NVARCHAR(MAX) NULL;

    COMMIT TRANSACTION;

    PRINT N'[OK] Đã thêm cột word_timings vào bảng dbo.dictation_sentences.';
END
ELSE
BEGIN
    PRINT N'[BỎ QUA] Cột word_timings đã tồn tại trên bảng dbo.dictation_sentences.';
END
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 3: SCRIPT XÁC MINH (VERIFICATION QUERIES)
-- Chạy các câu lệnh SELECT dưới đây sau khi thực thi để kiểm tra cấu trúc và dữ liệu.
-- ----------------------------------------------------------------------------------------------------

-- 3.1. Kiểm tra cột word_timings đã tồn tại đúng kiểu dữ liệu và cho phép NULL.
SELECT
    c.name          AS column_name,
    t.name          AS data_type,
    c.max_length    AS max_length,
    c.is_nullable   AS is_nullable
FROM sys.columns c
         JOIN sys.types t ON t.user_type_id = c.user_type_id
WHERE c.object_id = OBJECT_ID('dbo.dictation_sentences')
  AND c.name = 'word_timings';

-- 3.2. Thống kê: bao nhiêu câu đã có / chưa có mốc thời gian theo từ.
SELECT
    CASE WHEN word_timings IS NULL THEN N'CHƯA CÓ' ELSE N'ĐÃ CÓ' END AS trang_thai,
    COUNT(*) AS so_cau
FROM dbo.dictation_sentences
GROUP BY CASE WHEN word_timings IS NULL THEN N'CHƯA CÓ' ELSE N'ĐÃ CÓ' END;

-- 3.3. Kiểm tra JSON hợp lệ của các bản ghi đã có (câu có dữ liệu nhưng JSON hỏng).
SELECT
    id,
    order_index,
    LEN(word_timings) AS do_dai_json,
    ISJSON(word_timings) AS json_hop_le
FROM dbo.dictation_sentences
WHERE word_timings IS NOT NULL
ORDER BY id;

-- 3.4. Lấy thử 1 bản ghi để xem cấu trúc JSON.
SELECT TOP 1
    id,
    order_index,
    word_timings
FROM dbo.dictation_sentences
WHERE word_timings IS NOT NULL
ORDER BY id;
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 4: KỊCH BẢN ROLLBACK
-- Chạy khối dưới đây (bằng tay) nếu cần hoàn tác thay đổi.
-- Lưu ý: rollback sẽ XÓA vĩnh viễn toàn bộ mốc thời gian theo từ đã lưu.
-- ----------------------------------------------------------------------------------------------------
-- BEGIN TRANSACTION;
--
-- IF COL_LENGTH('dbo.dictation_sentences', 'word_timings') IS NOT NULL
-- BEGIN
--     ALTER TABLE dbo.dictation_sentences DROP COLUMN word_timings;
--     PRINT N'[ROLLBACK] Đã xóa cột word_timings khỏi bảng dbo.dictation_sentences.';
-- END
--
-- COMMIT TRANSACTION;
