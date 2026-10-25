-- ====================================================================================================
-- DATABASE CHANGELOG: 016_standardize_uuid_columns.sql
-- Dự án: TnEnglish (English Learning Platform)
-- Database: Microsoft SQL Server (tnenglish + tnenglish_dictation)
-- Mục đích: CHUẨN HÓA toàn bộ cột ID/khóa tham chiếu dạng UUID (java.util.UUID = 36 ký tự)
--          về đúng chuẩn NVARCHAR(36) — đồng bộ với entity (đã đặt @Column(length = 36)).
-- Bối cảnh: Bảng auth (changelog 011) đã dùng NVARCHAR(36), nhưng các cột sau đang bị
--          Hibernate tạo với length mặc định 255: premium_payments.id (PK) + user_id của
--          premium_payments / user_daily_activities / user_vocabulary_progress /
--          shadowing_attempts / dictation_results.
--          SQL Server KHÔNG cho ALTER COLUMN nếu cột đang bị PK / unique constraint / index
--          tham chiếu → phải DROP các đối tượng đó, ALTER, rồi RECREATE.
--          Nếu không, các service (api/dictation/shadowing) sẽ fail khi khởi động vì
--          Hibernate cố ALTER user_id 255→36.
-- ⚠ BREAKING: DROP + recreate PK_premium_payments và một số index/unique constraint.
-- Ngày thực hiện: 2026-10-25
-- ====================================================================================================

-- ====================================================================================================
-- BƯỚC 1: TRONG tnenglish — premium_payments (id PK + user_id)
-- ====================================================================================================
USE tnenglish;
GO

-- 1a. DROP PK (tên động) + index user_id
DECLARE @pk NVARCHAR(128) = (
    SELECT kc.name FROM sys.key_constraints kc
    WHERE kc.parent_object_id = OBJECT_ID('dbo.premium_payments') AND kc.type = 'PK'
);
DECLARE @sql NVARCHAR(MAX);
IF @pk IS NOT NULL
BEGIN
    SET @sql = N'ALTER TABLE dbo.premium_payments DROP CONSTRAINT ' + QUOTENAME(@pk);
    EXEC sys.sp_executesql @sql;
END
GO
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name='idx_premium_payments_user_id' AND object_id=OBJECT_ID('dbo.premium_payments'))
    DROP INDEX idx_premium_payments_user_id ON dbo.premium_payments;
GO

-- 1b. ALTER cột về NVARCHAR(36)
ALTER TABLE dbo.premium_payments ALTER COLUMN id NVARCHAR(36) NOT NULL;
ALTER TABLE dbo.premium_payments ALTER COLUMN user_id NVARCHAR(36) NOT NULL;
GO

-- 1c. RECREATE PK + index
IF NOT EXISTS (SELECT 1 FROM sys.key_constraints WHERE name='PK_premium_payments')
    ALTER TABLE dbo.premium_payments ADD CONSTRAINT PK_premium_payments PRIMARY KEY (id);
CREATE INDEX idx_premium_payments_user_id ON dbo.premium_payments(user_id);
PRINT N'[OK] premium_payments.id/user_id → NVARCHAR(36)';
GO

-- ====================================================================================================
-- BƯỚC 2: TRONG tnenglish — user_daily_activities (user_id, có uk_user_day)
-- ====================================================================================================
IF EXISTS (SELECT 1 FROM sys.objects WHERE name='uk_user_day' AND type='UQ')
    ALTER TABLE dbo.user_daily_activities DROP CONSTRAINT uk_user_day;
GO
ALTER TABLE dbo.user_daily_activities ALTER COLUMN user_id NVARCHAR(36) NOT NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.objects WHERE name='uk_user_day')
    ALTER TABLE dbo.user_daily_activities ADD CONSTRAINT uk_user_day UNIQUE (user_id, activity_date);
PRINT N'[OK] user_daily_activities.user_id → NVARCHAR(36)';
GO

-- ====================================================================================================
-- BƯỚC 3: TRONG tnenglish — user_vocabulary_progress (user_id, có uk_user_vocabulary + 2 index)
-- ====================================================================================================
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name='idx_uvp_next_review' AND object_id=OBJECT_ID('dbo.user_vocabulary_progress'))
    DROP INDEX idx_uvp_next_review ON dbo.user_vocabulary_progress;
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name='idx_uvp_status' AND object_id=OBJECT_ID('dbo.user_vocabulary_progress'))
    DROP INDEX idx_uvp_status ON dbo.user_vocabulary_progress;
IF EXISTS (SELECT 1 FROM sys.objects WHERE name='uk_user_vocabulary' AND type='UQ')
    ALTER TABLE dbo.user_vocabulary_progress DROP CONSTRAINT uk_user_vocabulary;
GO
ALTER TABLE dbo.user_vocabulary_progress ALTER COLUMN user_id NVARCHAR(36) NOT NULL;
GO
CREATE INDEX idx_uvp_next_review ON dbo.user_vocabulary_progress(user_id, next_review_at);
CREATE INDEX idx_uvp_status ON dbo.user_vocabulary_progress(user_id, status);
IF NOT EXISTS (SELECT 1 FROM sys.objects WHERE name='uk_user_vocabulary')
    ALTER TABLE dbo.user_vocabulary_progress ADD CONSTRAINT uk_user_vocabulary UNIQUE (user_id, vocabulary_id);
PRINT N'[OK] user_vocabulary_progress.user_id → NVARCHAR(36)';
GO

-- ====================================================================================================
-- BƯỚC 4: TRONG tnenglish — shadowing_attempts (user_id, có IX_shadowing_attempts_user_sentence)
-- ====================================================================================================
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_shadowing_attempts_user_sentence' AND object_id=OBJECT_ID('dbo.shadowing_attempts'))
    DROP INDEX IX_shadowing_attempts_user_sentence ON dbo.shadowing_attempts;
GO
ALTER TABLE dbo.shadowing_attempts ALTER COLUMN user_id NVARCHAR(36) NOT NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_shadowing_attempts_user_sentence')
    CREATE INDEX IX_shadowing_attempts_user_sentence ON dbo.shadowing_attempts(user_id, sentence_id);
PRINT N'[OK] shadowing_attempts.user_id → NVARCHAR(36)';
GO

-- ====================================================================================================
-- BƯỚC 5: TRONG tnenglish_dictation — dictation_results.user_id (có 2 index trên user_id)
-- ====================================================================================================
USE tnenglish_dictation;
GO
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_dictation_results_user_id' AND object_id=OBJECT_ID('dbo.dictation_results'))
    DROP INDEX IX_dictation_results_user_id ON dbo.dictation_results;
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name='idx_dictation_results_user_id' AND object_id=OBJECT_ID('dbo.dictation_results'))
    DROP INDEX idx_dictation_results_user_id ON dbo.dictation_results;
GO
ALTER TABLE dbo.dictation_results ALTER COLUMN user_id NVARCHAR(36) NOT NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_dictation_results_user_id')
    CREATE INDEX IX_dictation_results_user_id ON dbo.dictation_results(user_id);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='idx_dictation_results_user_id')
    CREATE INDEX idx_dictation_results_user_id ON dbo.dictation_results(user_id);
PRINT N'[OK] dictation_results.user_id → NVARCHAR(36)';
GO

-- ====================================================================================================
-- BƯỚC 6: SCRIPT XÁC MINH (VERIFICATION QUERIES)
-- ====================================================================================================
USE tnenglish;
GO
SELECT t.name AS bang, c.name AS col, (c.max_length / 2) AS len
FROM sys.columns c
JOIN sys.tables t ON c.object_id = t.object_id
JOIN sys.types ty ON ty.user_type_id = c.user_type_id
WHERE ty.name='nvarchar'
  AND t.name IN ('premium_payments','user_daily_activities','user_vocabulary_progress','shadowing_attempts')
  AND (c.name='id' OR c.name='user_id')
ORDER BY t.name, c.column_id;

-- PK mới đã tồn tại
SELECT name FROM sys.key_constraints WHERE name='PK_premium_payments';
GO

USE tnenglish_dictation;
GO
SELECT t.name AS bang, c.name AS col, (c.max_length / 2) AS len
FROM sys.columns c
JOIN sys.tables t ON c.object_id = t.object_id
JOIN sys.types ty ON ty.user_type_id = c.user_type_id
WHERE ty.name='nvarchar' AND t.name='dictation_results' AND c.name='user_id';
GO

-- ====================================================================================================
-- BƯỚC 7: KỊCH BẢN ROLLBACK (chạy tay khi cần — trả cột về NVARCHAR(255), drop các đối tượng liên quan trước)
-- ====================================================================================================
-- USE tnenglish;
-- ALTER TABLE dbo.premium_payments DROP CONSTRAINT PK_premium_payments;
-- DROP INDEX idx_premium_payments_user_id ON dbo.premium_payments;
-- ALTER TABLE dbo.premium_payments ALTER COLUMN id NVARCHAR(255) NOT NULL;
-- ALTER TABLE dbo.premium_payments ALTER COLUMN user_id NVARCHAR(255) NOT NULL;
-- ALTER TABLE dbo.premium_payments ADD CONSTRAINT PK_premium_payments PRIMARY KEY (id);
-- CREATE INDEX idx_premium_payments_user_id ON dbo.premium_payments(user_id);
--
-- ALTER TABLE dbo.user_daily_activities DROP CONSTRAINT uk_user_day;
-- ALTER TABLE dbo.user_daily_activities ALTER COLUMN user_id NVARCHAR(255) NOT NULL;
-- ALTER TABLE dbo.user_daily_activities ADD CONSTRAINT uk_user_day UNIQUE (user_id, activity_date);
--
-- DROP INDEX idx_uvp_next_review ON dbo.user_vocabulary_progress;
-- DROP INDEX idx_uvp_status ON dbo.user_vocabulary_progress;
-- ALTER TABLE dbo.user_vocabulary_progress DROP CONSTRAINT uk_user_vocabulary;
-- ALTER TABLE dbo.user_vocabulary_progress ALTER COLUMN user_id NVARCHAR(255) NOT NULL;
-- CREATE INDEX idx_uvp_next_review ON dbo.user_vocabulary_progress(user_id, next_review_at);
-- CREATE INDEX idx_uvp_status ON dbo.user_vocabulary_progress(user_id, status);
-- ALTER TABLE dbo.user_vocabulary_progress ADD CONSTRAINT uk_user_vocabulary UNIQUE (user_id, vocabulary_id);
--
-- DROP INDEX IX_shadowing_attempts_user_sentence ON dbo.shadowing_attempts;
-- ALTER TABLE dbo.shadowing_attempts ALTER COLUMN user_id NVARCHAR(255) NOT NULL;
-- CREATE INDEX IX_shadowing_attempts_user_sentence ON dbo.shadowing_attempts(user_id, sentence_id);
--
-- USE tnenglish_dictation;
-- DROP INDEX IX_dictation_results_user_id ON dbo.dictation_results;
-- DROP INDEX idx_dictation_results_user_id ON dbo.dictation_results;
-- ALTER TABLE dbo.dictation_results ALTER COLUMN user_id NVARCHAR(255) NOT NULL;
-- CREATE INDEX IX_dictation_results_user_id ON dbo.dictation_results(user_id);
-- CREATE INDEX idx_dictation_results_user_id ON dbo.dictation_results(user_id);
