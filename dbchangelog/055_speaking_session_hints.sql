-- 055: Hạn mức gợi ý theo phiên, dùng nội dung snapshot, không gọi provider hay cập nhật mục tiêu.
-- Database: tnenglish_speaking. Chỉ additive; chưa thực thi trong lượt triển khai source.
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
USE tnenglish_speaking;
GO
BEGIN TRAN;
-- Yêu cầu schema phiên hiện hữu, tránh áp nhầm database thiếu bảng nền.
IF OBJECT_ID(N'dbo.speaking_sessions', N'U') IS NULL THROW 51055, N'Chưa có speaking_sessions.', 1;
-- Giữ số lần nhận gợi ý sau reload/restart, mặc định dữ liệu cũ là chưa dùng gợi ý.
IF COL_LENGTH(N'dbo.speaking_sessions', N'hint_count') IS NULL
    EXEC(N'ALTER TABLE dbo.speaking_sessions ADD hint_count int NOT NULL CONSTRAINT DF_speaking_hint_count DEFAULT 0');
-- Mốc thời gian phục vụ khoảng cách tối thiểu giữa hai yêu cầu gợi ý.
IF COL_LENGTH(N'dbo.speaking_sessions', N'last_hint_at') IS NULL
    EXEC(N'ALTER TABLE dbo.speaking_sessions ADD last_hint_at datetime2(3) NULL');
-- Ràng buộc tối đa năm gợi ý mỗi phiên, không tăng quota provider.
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name=N'CK_speaking_hint_count')
    EXEC(N'ALTER TABLE dbo.speaking_sessions WITH CHECK ADD CONSTRAINT CK_speaking_hint_count CHECK (hint_count BETWEEN 0 AND 5)');
COMMIT TRAN;
GO
-- Xác minh cột, giá trị mặc định và constraint trusted; không đọc hội thoại.
SELECT name,is_nullable FROM sys.columns WHERE object_id=OBJECT_ID(N'dbo.speaking_sessions') AND name IN (N'hint_count',N'last_hint_at');
SELECT name,is_disabled,is_not_trusted FROM sys.check_constraints WHERE name=N'CK_speaking_hint_count';
SELECT COUNT_BIG(*) AS invalid_hint_count FROM dbo.speaking_sessions WHERE hint_count NOT BETWEEN 0 AND 5;
GO
-- ROLLBACK BREAKING với source mới: dừng Speaking, sao lưu số gợi ý và thời điểm theo ID phiên.
-- Ưu tiên giữ cột additive khi rollback application để không mất dữ liệu.
-- Nếu bắt buộc rollback DDL sau backup:
-- SET XACT_ABORT ON;
-- BEGIN TRAN;
-- IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name=N'CK_speaking_hint_count')
--     ALTER TABLE dbo.speaking_sessions DROP CONSTRAINT CK_speaking_hint_count;
-- IF EXISTS (SELECT 1 FROM sys.default_constraints WHERE name=N'DF_speaking_hint_count')
--     ALTER TABLE dbo.speaking_sessions DROP CONSTRAINT DF_speaking_hint_count;
-- IF COL_LENGTH(N'dbo.speaking_sessions', N'hint_count') IS NOT NULL
--     ALTER TABLE dbo.speaking_sessions DROP COLUMN hint_count;
-- IF COL_LENGTH(N'dbo.speaking_sessions', N'last_hint_at') IS NOT NULL
--     ALTER TABLE dbo.speaking_sessions DROP COLUMN last_hint_at;
-- COMMIT TRAN;
-- SELECT name FROM sys.columns WHERE object_id=OBJECT_ID(N'dbo.speaking_sessions') AND name IN (N'hint_count',N'last_hint_at');
