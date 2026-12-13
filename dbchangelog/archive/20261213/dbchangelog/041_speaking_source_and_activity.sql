-- ====================================================================================================
-- DATABASE CHANGELOG: 041_speaking_source_and_activity.sql
-- Mục đích: Cho phép nguồn sổ từ SPEAKING và kỹ năng SPEAKING trong nhật ký thời gian học.
--           Additive. Không đổi dữ liệu cũ, không sửa migration 032/036/040.
-- Database: tnenglish_vocabulary (CK_usw_source) và tnenglish (ck_learning_active_skill).
-- Đã kiểm tra constraint thật trước khi viết:
--   CK_usw_source chỉ có MANUAL/DICTATION/SHADOWING/READING/VOCABULARY/OTHER.
--   ck_learning_active_skill chỉ có DICTATION/SHADOWING/VOCABULARY. skill là varchar(16), đủ chỗ.
-- Ngày: 2026-11-24
-- ====================================================================================================
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
GO

USE tnenglish_vocabulary;
GO
BEGIN TRAN;
IF OBJECT_ID(N'dbo.user_saved_words', N'U') IS NULL
    THROW 51041, N'[BLOCKER] Chưa có user_saved_words trong tnenglish_vocabulary.', 1;
-- Thay CHECK chỉ khi chưa chứa SPEAKING. Giữ nguyên các nguồn cũ.
IF EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_usw_source' AND parent_object_id = OBJECT_ID(N'dbo.user_saved_words')
      AND definition NOT LIKE N'%SPEAKING%'
)
BEGIN
    ALTER TABLE dbo.user_saved_words DROP CONSTRAINT CK_usw_source;
    ALTER TABLE dbo.user_saved_words WITH CHECK ADD CONSTRAINT CK_usw_source
        CHECK (source IN (N'MANUAL', N'DICTATION', N'SHADOWING', N'READING', N'VOCABULARY', N'SPEAKING', N'OTHER'));
END
COMMIT TRAN;
GO

USE tnenglish;
GO
BEGIN TRAN;
IF OBJECT_ID(N'dbo.learning_active_sessions', N'U') IS NULL
    THROW 51042, N'[BLOCKER] Chưa có learning_active_sessions trong tnenglish.', 1;
IF EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'ck_learning_active_skill' AND parent_object_id = OBJECT_ID(N'dbo.learning_active_sessions')
      AND definition NOT LIKE N'%SPEAKING%'
)
BEGIN
    ALTER TABLE dbo.learning_active_sessions DROP CONSTRAINT ck_learning_active_skill;
    ALTER TABLE dbo.learning_active_sessions WITH CHECK ADD CONSTRAINT ck_learning_active_skill
        CHECK (skill IN ('DICTATION', 'SHADOWING', 'VOCABULARY', 'SPEAKING'));
END
COMMIT TRAN;
GO

-- Xác minh định nghĩa mới có SPEAKING và không mất nguồn cũ.
SELECT DB_NAME() AS db_name, name, definition
FROM tnenglish_vocabulary.sys.check_constraints
WHERE name = N'CK_usw_source';
SELECT name, definition
FROM tnenglish.sys.check_constraints
WHERE name = N'ck_learning_active_skill';
GO

-- ====================================================================================================
-- ROLLBACK
-- USE tnenglish_vocabulary;
-- BEGIN TRAN;
-- IF EXISTS (SELECT 1 FROM dbo.user_saved_words WHERE source = N'SPEAKING')
--     THROW 51043, N'Còn dữ liệu SPEAKING, không rollback constraint.', 1;
-- ALTER TABLE dbo.user_saved_words DROP CONSTRAINT CK_usw_source;
-- ALTER TABLE dbo.user_saved_words WITH CHECK ADD CONSTRAINT CK_usw_source
--     CHECK (source IN (N'MANUAL', N'DICTATION', N'SHADOWING', N'READING', N'VOCABULARY', N'OTHER'));
-- COMMIT TRAN;
-- USE tnenglish;
-- BEGIN TRAN;
-- IF EXISTS (SELECT 1 FROM dbo.learning_active_sessions WHERE skill = 'SPEAKING')
--     THROW 51044, N'Còn dữ liệu SPEAKING, không rollback constraint.', 1;
-- ALTER TABLE dbo.learning_active_sessions DROP CONSTRAINT ck_learning_active_skill;
-- ALTER TABLE dbo.learning_active_sessions WITH CHECK ADD CONSTRAINT ck_learning_active_skill
--     CHECK (skill IN ('DICTATION', 'SHADOWING', 'VOCABULARY'));
-- COMMIT TRAN;
-- ====================================================================================================
