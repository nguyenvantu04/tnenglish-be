-- ====================================================================================================
-- DATABASE CHANGELOG: 057_speaking_session_purpose.sql
-- Mục đích: Bổ sung cột purpose cho dbo.speaking_sessions để tách phiên học viên thật (LEARNER)
--           khỏi phiên thử nghiệm bản nháp Admin sandbox (ADMIN_TEST) theo PLAN mục 4.4 & 9.
--           Phiên ADMIN_TEST không xuất hiện trong lịch sử học viên, không ghi activity học tập
--           và được thống kê tách riêng. Thay đổi hoàn toàn additive, không sửa migration 040–056.
-- Database: tnenglish_speaking (SQL Server).
-- ====================================================================================================
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
GO
USE tnenglish_speaking;
GO
BEGIN TRAN;
-- Xác nhận bảng speaking_sessions đã tồn tại trước khi thêm cột và ràng buộc.
IF OBJECT_ID(N'dbo.speaking_sessions', N'U') IS NULL
    THROW 51057, N'Chưa có bảng dbo.speaking_sessions.', 1;

-- Thêm cột purpose với DEFAULT N'LEARNER' để mọi phiên hiện hữu và mặc định giữ nguyên ngữ nghĩa học viên.
IF COL_LENGTH(N'dbo.speaking_sessions', N'purpose') IS NULL
    EXEC(N'ALTER TABLE dbo.speaking_sessions ADD purpose nvarchar(20) NOT NULL CONSTRAINT DF_speaking_sessions_purpose DEFAULT N''LEARNER''');

-- Ràng buộc CHECK tin cậy chỉ cho phép hai giá trị hợp lệ LEARNER hoặc ADMIN_TEST.
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_speaking_sessions_purpose' AND parent_object_id = OBJECT_ID(N'dbo.speaking_sessions'))
    EXEC(N'ALTER TABLE dbo.speaking_sessions WITH CHECK ADD CONSTRAINT CK_speaking_sessions_purpose CHECK (purpose IN (N''LEARNER'', N''ADMIN_TEST''))');

-- Bổ sung chỉ mục lọc lịch sử phiên theo user_id + purpose trên các bản ghi chưa xóa.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_speaking_sessions_owner_purpose' AND object_id = OBJECT_ID(N'dbo.speaking_sessions'))
    EXEC(N'SET QUOTED_IDENTIFIER ON; CREATE INDEX IX_speaking_sessions_owner_purpose ON dbo.speaking_sessions (user_id, purpose, created_at DESC) WHERE deleted_at IS NULL');
COMMIT TRAN;
GO

-- ====================================================================================================
-- XÁC MINH (VERIFICATION QUERIES)
-- ====================================================================================================
SELECT name, TYPE_NAME(user_type_id) AS type_name, max_length, is_nullable
FROM sys.columns
WHERE object_id = OBJECT_ID(N'dbo.speaking_sessions') AND name = N'purpose';

SELECT name, is_disabled, is_not_trusted
FROM sys.check_constraints
WHERE parent_object_id = OBJECT_ID(N'dbo.speaking_sessions') AND name = N'CK_speaking_sessions_purpose';

SELECT name, has_filter
FROM sys.indexes
WHERE object_id = OBJECT_ID(N'dbo.speaking_sessions') AND name = N'IX_speaking_sessions_owner_purpose';

DBCC CHECKCONSTRAINTS (N'dbo.speaking_sessions') WITH ALL_CONSTRAINTS;
GO

-- ====================================================================================================
-- KỊCH BẢN ROLLBACK (CHỈ THỰC THI KHI CẦN HOÀN TÁC VÀ ĐÃ ĐƯỢC DUYỆT)
-- Ưu tiên: rollback mã nguồn ứng dụng và giữ nguyên cột additive purpose (an toàn, không mất dữ liệu).
-- BREAKING nếu xóa cột: dừng Speaking service + worker, sao lưu bảng speaking_sessions, xác nhận không còn
-- phiên ADMIN_TEST cần giữ, sau đó chạy khối dưới đây trong transaction:
-- USE tnenglish_speaking;
-- BEGIN TRAN;
-- IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_speaking_sessions_owner_purpose' AND object_id = OBJECT_ID(N'dbo.speaking_sessions'))
--     DROP INDEX IX_speaking_sessions_owner_purpose ON dbo.speaking_sessions;
-- IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_speaking_sessions_purpose' AND parent_object_id = OBJECT_ID(N'dbo.speaking_sessions'))
--     ALTER TABLE dbo.speaking_sessions DROP CONSTRAINT CK_speaking_sessions_purpose;
-- IF EXISTS (SELECT 1 FROM sys.default_constraints WHERE name = N'DF_speaking_sessions_purpose' AND parent_object_id = OBJECT_ID(N'dbo.speaking_sessions'))
--     ALTER TABLE dbo.speaking_sessions DROP CONSTRAINT DF_speaking_sessions_purpose;
-- IF COL_LENGTH(N'dbo.speaking_sessions', N'purpose') IS NOT NULL
--     ALTER TABLE dbo.speaking_sessions DROP COLUMN purpose;
-- COMMIT TRAN;
-- ====================================================================================================
