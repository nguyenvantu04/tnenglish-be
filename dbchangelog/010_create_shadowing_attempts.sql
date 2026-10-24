-- ====================================================================================================
-- DATABASE CHANGELOG: 010_create_shadowing_attempts.sql
-- Dự án: TnEnglish (English Learning Platform)
-- Database: Microsoft SQL Server (tnenglish)
-- Mục đích: Tạo bảng `shadowing_attempts` — lưu từng lần người dùng ghi âm shadowing
--          (nghe câu gốc → đọc theo → gửi chấm điểm phát âm) cùng kết quả chấm.
-- Bối cảnh: Microservice mới `services/shadowing-service` (port 8082) sở hữu riêng bảng này.
--          Theo nguyên tắc microservice, bảng KHÔNG tạo FK chéo tới `users` hay
--          `dictation_sentences` — chỉ tham chiếu bằng ID thuần (user_id NVARCHAR, sentence_id BIGINT).
--          Nội dung câu (transcript) do service lấy trực tiếp từ api qua REST khi cần, không lưu trùng.
-- Ngày thực hiện: 2026-10-25
-- ====================================================================================================

USE tnenglish;
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 1: TẠO BẢNG shadowing_attempts (nếu chưa có)
-- Script idempotent: chạy nhiều lần vẫn an toàn.
-- ----------------------------------------------------------------------------------------------------
IF OBJECT_ID('dbo.shadowing_attempts', 'U') IS NULL
BEGIN
    PRINT N'[TAO BANG] Tạo bảng dbo.shadowing_attempts';

    BEGIN TRANSACTION;

    CREATE TABLE dbo.shadowing_attempts (
        -- Khóa chính tự tăng.
        id                    BIGINT IDENTITY(1,1)  NOT NULL,
        -- ID người dùng (khớp users.id bên api) — tham chiếu thuần, KHÔNG FK chéo giữa service.
        user_id               NVARCHAR(255)         NOT NULL,
        -- ID bài học dictation chứa câu (khớp dictation_lessons.id).
        lesson_id             BIGINT                NOT NULL,
        -- ID câu người dùng đọc theo (khớp dictation_sentences.id).
        sentence_id           BIGINT                NOT NULL,
        -- Đường dẫn file ghi âm do shadowing-service tự serve: /shadowing/audio/{file}.
        audio_url             NVARCHAR(500)         NOT NULL,
        -- Content-Type bản ghi gốc từ MediaRecorder (audio/webm, audio/mp4, ...).
        mime_type             NVARCHAR(100)         NULL,
        -- Thời lượng bản ghi (mili-giây) — FE gửi kèm để giới hạn và hiển thị.
        duration_ms           INT                   NULL,
        -- PENDING | COMPLETED | FAILED — vòng đời bản ghi qua pipeline chấm điểm bất đồng bộ.
        status                NVARCHAR(20)          NOT NULL CONSTRAINT DF_shadowing_attempts_status DEFAULT (N'PENDING'),
        -- Engine đã chấm: azure | whisper — FE hiển thị độ chi tiết feedback theo engine.
        scorer                NVARCHAR(20)          NULL,
        -- Điểm phát âm tổng hợp 0-100 (Azure: AccuracyScore; Whisper: F1 so khớp từ).
        accuracy_score        FLOAT                 NULL,
        -- Điểm trôi chảy 0-100 (chỉ Azure Pronunciation Assessment trả về).
        fluency_score         FLOAT                 NULL,
        -- Điểm đầy đủ nội dung 0-100 — phát hiện bỏ sót từ (chỉ Azure).
        completeness_score    FLOAT                 NULL,
        -- Điểm ngữ điệu 0-100 (chỉ Azure).
        prosody_score         FLOAT                 NULL,
        -- Whisper transcribe được gì từ bản ghi (fallback path lưu lại để đối chiếu).
        transcribed_text      NVARCHAR(2000)        NULL,
        -- JSON chi tiết từng từ + phoneme:
        -- {"scorer":"azure","words":[{"word":"the","status":"correct","accuracyScore":95,
        --   "phonemes":[{"phoneme":"DH","accuracyScore":98}]}]}
        word_details          NVARCHAR(MAX)         NULL,
        -- Thông báo lỗi khi pipeline chấm thất bại (status = FAILED).
        error_message         NVARCHAR(500)         NULL,
        -- Thời điểm tạo bản ghi (UTC).
        created_at            DATETIME2             NOT NULL CONSTRAINT DF_shadowing_attempts_created_at DEFAULT (SYSUTCDATETIME()),
        -- Thời điểm chấm xong (UTC), NULL khi còn PENDING/FAILED trước retry.
        scored_at             DATETIME2             NULL,
        -- Thời điểm cập nhật lần cuối (Hibernate @UpdateTimestamp, ví dụ khi pipeline ghi kết quả).
        updated_at            DATETIME2             NULL,

        CONSTRAINT PK_shadowing_attempts PRIMARY KEY (id)
    );

    -- Index phục vụ truy vấn lịch sử theo (user, câu) — trang practice load N bản gần nhất.
    CREATE NONCLUSTERED INDEX IX_shadowing_attempts_user_sentence
        ON dbo.shadowing_attempts (user_id, sentence_id)
        INCLUDE (created_at, status, accuracy_score);

    -- Index phục vụ job dọn dẹp hằng ngày quét bản PENDING kẹt / bản cũ theo thời gian.
    CREATE NONCLUSTERED INDEX IX_shadowing_attempts_status_created
        ON dbo.shadowing_attempts (status, created_at);

    COMMIT TRANSACTION;

    PRINT N'[OK] Đã tạo bảng dbo.shadowing_attempts cùng 2 index.';
END
ELSE
BEGIN
    PRINT N'[BO QUA] Bảng dbo.shadowing_attempts đã tồn tại.';
END
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 2: SCRIPT XÁC MINH (VERIFICATION QUERIES)
-- Chạy các câu lệnh SELECT dưới đây sau khi thực thi để kiểm tra cấu trúc.
-- ----------------------------------------------------------------------------------------------------

-- 2.1. Kiểm tra bảng đã tồn tại với đúng các cột cần thiết.
SELECT
    c.name        AS column_name,
    t.name        AS data_type,
    c.max_length  AS max_length,
    c.is_nullable AS is_nullable
FROM sys.columns c
         JOIN sys.types t ON t.user_type_id = c.user_type_id
WHERE c.object_id = OBJECT_ID('dbo.shadowing_attempts')
ORDER BY c.column_id;

-- 2.2. Kiểm tra 2 index của bảng.
SELECT
    i.name  AS index_name,
    i.type_desc AS index_type
FROM sys.indexes i
WHERE i.object_id = OBJECT_ID('dbo.shadowing_attempts')
  AND i.name IS NOT NULL;

-- 2.3. Kiểm tra ràng buộc mặc định cho status/created_at.
SELECT
    dc.name AS constraint_name,
    dc.definition AS constraint_definition
FROM sys.default_constraints dc
WHERE dc.parent_object_id = OBJECT_ID('dbo.shadowing_attempts');
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 3: KỊCH BẢN ROLLBACK
-- Chạy khối dưới đây (bằng tay) nếu cần hoàn tác thay đổi.
-- Lưu ý: rollback sẽ XÓA vĩnh viễn toàn bộ lịch sử shadowing (điểm số + đường dẫn file ghi âm).
--        File ghi âm vật lý trong uploads/shadowing/ phải dọn riêng bằng job cleanup của service.
-- ----------------------------------------------------------------------------------------------------
-- BEGIN TRANSACTION;
--
-- IF OBJECT_ID('dbo.shadowing_attempts', 'U') IS NOT NULL
-- BEGIN
--     DROP TABLE dbo.shadowing_attempts;
--     PRINT N'[ROLLBACK] Đã xóa bảng dbo.shadowing_attempts.';
-- END
--
-- COMMIT TRANSACTION;
