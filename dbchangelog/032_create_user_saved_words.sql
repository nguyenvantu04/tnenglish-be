-- ====================================================================================================
-- DATABASE CHANGELOG: 032_create_user_saved_words.sql
-- Dự án   : TnEnglish
-- Database: tnenglish_vocabulary (vocabulary-service). KHÔNG đụng database tnenglish của api.
-- Mục đích: Tạo bảng dbo.user_saved_words cho tính năng "My Wordlist" — sổ từ cá nhân.
--           Người học lưu từ chưa thuộc/chưa hiểu khi đang luyện (nghe chép chính tả, shadowing,
--           đọc hiểu, flashcard) hoặc tự nhập tay; sau đó tra cứu, ghi chú và ôn tập lại.
-- Bảng tác động: dbo.user_saved_words (MỚI). Không sửa/xoá bảng hay cột hiện có.
-- Không BREAKING: thuần additive.
-- Ngày: 2026-11-18
-- ====================================================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

-- Chặn chạy nhầm database: bảng phải nằm cùng DB với vocabularies để có FK tới catalog.
IF DB_ID(N'tnenglish_vocabulary') IS NULL
    THROW 51320, N'[BLOCKER] Chưa có database tnenglish_vocabulary. Chạy 019 trước.', 1;
GO

USE tnenglish_vocabulary;
GO

IF OBJECT_ID(N'dbo.vocabularies', N'U') IS NULL
    THROW 51321, N'[BLOCKER] Không thấy dbo.vocabularies trong tnenglish_vocabulary.', 1;
GO

BEGIN TRANSACTION;
BEGIN TRY
    IF OBJECT_ID(N'dbo.user_saved_words', N'U') IS NULL
    BEGIN
        PRINT N'[TAO BANG] dbo.user_saved_words — sổ từ cá nhân (My Wordlist).';
        CREATE TABLE dbo.user_saved_words (
            id                BIGINT IDENTITY(1,1) NOT NULL,
            -- Tham chiếu thuần tới user của auth-service (không FK chéo database), giống user_vocabulary_progress.
            user_id           NVARCHAR(36)   NOT NULL,
            -- Từ/cụm từ đúng như người học đã chọn (giữ hoa/thường để hiển thị).
            word              NVARCHAR(100)  NOT NULL,
            -- Dạng chuẩn hoá (trim, gộp khoảng trắng, bỏ dấu câu đầu/cuối, lowercase) để chống trùng.
            word_normalized   NVARCHAR(100)  NOT NULL,
            meaning           NVARCHAR(500)  NULL,
            pronunciation     NVARCHAR(255)  NULL,
            part_of_speech    NVARCHAR(20)   NULL,
            audio_url         NVARCHAR(500)  NULL,
            -- Ghi chú riêng của người học.
            note              NVARCHAR(1000) NULL,
            -- Câu ngữ cảnh nơi gặp từ (vd. câu trong bài nghe chép).
            context_sentence  NVARCHAR(1000) NULL,
            -- Nơi lưu từ: MANUAL | DICTATION | SHADOWING | READING | VOCABULARY | OTHER.
            source            NVARCHAR(20)   NOT NULL CONSTRAINT DF_usw_source DEFAULT (N'MANUAL'),
            -- Định danh nguồn (vd. id bài dictation) để quay lại bài; không ràng buộc FK vì khác service.
            source_ref        NVARCHAR(200)  NULL,
            -- Liên kết tuỳ chọn tới mục từ catalog khi tìm thấy (để dùng audio/phiên âm chuẩn).
            vocabulary_id     BIGINT         NULL,
            -- Trạng thái ôn tập đơn giản của sổ từ (độc lập với SRS của user_vocabulary_progress).
            mastered          BIT            NOT NULL CONSTRAINT DF_usw_mastered DEFAULT (0),
            review_count      INT            NOT NULL CONSTRAINT DF_usw_review_count DEFAULT (0),
            correct_streak    INT            NOT NULL CONSTRAINT DF_usw_correct_streak DEFAULT (0),
            last_reviewed_at  DATETIMEOFFSET(6) NULL,
            created_at        DATETIMEOFFSET(6) NOT NULL CONSTRAINT DF_usw_created DEFAULT (SYSUTCDATETIME()),
            updated_at        DATETIMEOFFSET(6) NOT NULL CONSTRAINT DF_usw_updated DEFAULT (SYSUTCDATETIME()),
            CONSTRAINT PK_user_saved_words PRIMARY KEY (id),
            -- Một user không lưu trùng cùng một từ đã chuẩn hoá.
            CONSTRAINT UK_usw_user_word UNIQUE (user_id, word_normalized),
            CONSTRAINT CK_usw_source CHECK (source IN (N'MANUAL', N'DICTATION', N'SHADOWING', N'READING', N'VOCABULARY', N'OTHER')),
            -- Xoá mục từ catalog không xoá từ của người học: chỉ gỡ liên kết.
            CONSTRAINT FK_usw_vocabulary FOREIGN KEY (vocabulary_id) REFERENCES dbo.vocabularies (id) ON DELETE SET NULL
        );

        -- Danh sách theo user, mặc định sắp mới nhất trước.
        CREATE INDEX idx_usw_user_created ON dbo.user_saved_words (user_id, created_at DESC);
        -- Lọc theo trạng thái thuộc/chưa thuộc + đếm badge.
        CREATE INDEX idx_usw_user_mastered ON dbo.user_saved_words (user_id, mastered);
        -- FK index để ON DELETE SET NULL không quét toàn bảng.
        CREATE INDEX idx_usw_vocabulary_id ON dbo.user_saved_words (vocabulary_id);
    END
    ELSE
        PRINT N'[BO QUA] dbo.user_saved_words đã tồn tại.';

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

-- ====================================================================================================
-- [XAC MINH] Cấu trúc bảng, ràng buộc và index sau khi chạy.
-- ====================================================================================================
SELECT c.name AS column_name, t.name AS data_type, c.max_length, c.is_nullable
FROM sys.columns c
JOIN sys.types t ON t.user_type_id = c.user_type_id
WHERE c.object_id = OBJECT_ID(N'dbo.user_saved_words')
ORDER BY c.column_id;

SELECT name, type_desc
FROM sys.objects
WHERE parent_object_id = OBJECT_ID(N'dbo.user_saved_words')
ORDER BY name;

SELECT name AS index_name
FROM sys.indexes
WHERE object_id = OBJECT_ID(N'dbo.user_saved_words') AND name IS NOT NULL
ORDER BY name;

SELECT COUNT(*) AS saved_word_rows FROM dbo.user_saved_words;
GO

-- ====================================================================================================
-- [ROLLBACK] Chạy thủ công khi cần hoàn tác. Bảng mới, không ai khác phụ thuộc.
-- CẢNH BÁO: DROP sẽ mất toàn bộ sổ từ người học — sao lưu trước nếu bảng đã có dữ liệu:
--   SELECT * INTO dbo.user_saved_words_backup_032 FROM dbo.user_saved_words;
--
-- USE tnenglish_vocabulary;
-- BEGIN TRAN;
--     IF OBJECT_ID(N'dbo.user_saved_words', N'U') IS NOT NULL
--         DROP TABLE dbo.user_saved_words;
-- COMMIT TRAN;
-- SELECT OBJECT_ID(N'dbo.user_saved_words') AS should_be_null;
-- ====================================================================================================
