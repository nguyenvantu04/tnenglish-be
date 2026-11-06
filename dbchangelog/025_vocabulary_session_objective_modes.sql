-- ====================================================================================================
-- DATABASE CHANGELOG: 025_vocabulary_session_objective_modes.sql
-- Mục đích: bổ sung cột cho các chế độ luyện tập khách quan (TYPING, LISTENING, CLOZE, MIXED)
--          vào bảng vocabulary_session_items trong CSDL tnenglish_vocabulary.
--          - item_mode: chế độ của thẻ (FLASHCARD, REVERSE, TYPING, LISTENING, CLOZE)
--          - cloze_prompt: câu ví dụ đục lỗ hoặc gợi ý câu cho CLOZE mode
--          - check_outcome: kết quả kiểm tra (CORRECT, INCORRECT, REVEALED)
--          - user_answer: câu trả lời mà người học đã nhập
-- Ràng buộc an toàn: Transact-SQL an toàn, kiểm tra tồn tại từng cột trước khi ALTER,
--                  BEGIN TRAN / COMMIT TRAN, verification query và rollback procedure.
-- Ngày: 2026-11-01
-- ====================================================================================================

IF DB_ID(N'tnenglish_vocabulary') IS NULL
BEGIN
    THROW 51050, N'[BLOCKER] Chưa có database tnenglish_vocabulary. Cần chạy 019 trước.', 1;
END;
GO

USE tnenglish_vocabulary;
GO

BEGIN TRANSACTION;
BEGIN TRY
    IF OBJECT_ID(N'dbo.vocabulary_session_items', N'U') IS NULL
        THROW 51051, N'[BLOCKER] Chưa có bảng vocabulary_session_items. Cần chạy 022 trước.', 1;

    IF COL_LENGTH(N'dbo.vocabulary_session_items', N'item_mode') IS NULL
    BEGIN
        PRINT N'[THEM COT] vocabulary_session_items.item_mode — chế độ luyện tập của occurrence.';
        ALTER TABLE dbo.vocabulary_session_items ADD item_mode NVARCHAR(20) NULL;
    END;

    IF COL_LENGTH(N'dbo.vocabulary_session_items', N'cloze_prompt') IS NULL
    BEGIN
        PRINT N'[THEM COT] vocabulary_session_items.cloze_prompt — câu đục lỗ hoặc ngữ cảnh cho cloze mode.';
        ALTER TABLE dbo.vocabulary_session_items ADD cloze_prompt NVARCHAR(1000) NULL;
    END;

    IF COL_LENGTH(N'dbo.vocabulary_session_items', N'check_outcome') IS NULL
    BEGIN
        PRINT N'[THEM COT] vocabulary_session_items.check_outcome — kết quả chấm điểm (CORRECT, INCORRECT, REVEALED).';
        ALTER TABLE dbo.vocabulary_session_items ADD check_outcome NVARCHAR(20) NULL;
    END;

    IF COL_LENGTH(N'dbo.vocabulary_session_items', N'user_answer') IS NULL
    BEGIN
        PRINT N'[THEM COT] vocabulary_session_items.user_answer — câu trả lời người học đã gõ.';
        ALTER TABLE dbo.vocabulary_session_items ADD user_answer NVARCHAR(255) NULL;
    END;

    COMMIT TRANSACTION;
    PRINT N'[XONG] Đã thêm thành công các cột phục vụ objective modes vào vocabulary_session_items.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

-- ----------------------------------------------------------------------------------------------------
-- SCRIPT XÁC MINH (VERIFICATION QUERIES)
-- ----------------------------------------------------------------------------------------------------
SELECT
    COL_LENGTH(N'dbo.vocabulary_session_items', N'item_mode') AS item_mode_len,
    COL_LENGTH(N'dbo.vocabulary_session_items', N'cloze_prompt') AS cloze_prompt_len,
    COL_LENGTH(N'dbo.vocabulary_session_items', N'check_outcome') AS check_outcome_len,
    COL_LENGTH(N'dbo.vocabulary_session_items', N'user_answer') AS user_answer_len;
GO

-- ----------------------------------------------------------------------------------------------------
-- KỊCH BẢN ROLLBACK (CHỈ CHẠY KHI CẦN HOÀN TÁC MIGRATION)
-- ----------------------------------------------------------------------------------------------------
/*
USE tnenglish_vocabulary;
GO
BEGIN TRANSACTION;
BEGIN TRY
    IF COL_LENGTH(N'dbo.vocabulary_session_items', N'user_answer') IS NOT NULL
        ALTER TABLE dbo.vocabulary_session_items DROP COLUMN user_answer;

    IF COL_LENGTH(N'dbo.vocabulary_session_items', N'check_outcome') IS NOT NULL
        ALTER TABLE dbo.vocabulary_session_items DROP COLUMN check_outcome;

    IF COL_LENGTH(N'dbo.vocabulary_session_items', N'cloze_prompt') IS NOT NULL
        ALTER TABLE dbo.vocabulary_session_items DROP COLUMN cloze_prompt;

    IF COL_LENGTH(N'dbo.vocabulary_session_items', N'item_mode') IS NOT NULL
        ALTER TABLE dbo.vocabulary_session_items DROP COLUMN item_mode;

    COMMIT TRANSACTION;
    PRINT N'[ROLLBACK XONG] Đã hoàn tác các cột objective modes.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
*/
