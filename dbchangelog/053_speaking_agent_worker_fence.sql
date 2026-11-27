-- 053: Ràng buộc một worker media cho mỗi speaking_connections, tránh dispatch trùng gọi Gemini hai lần.
-- Database: tnenglish_speaking. Additive; không đổi trạng thái connection cũ.
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
USE tnenglish_speaking;
GO
BEGIN TRAN;
-- Cần schema gốc. Dừng service khi áp dụng migration và backup schema trước khi chạy.
IF OBJECT_ID(N'dbo.speaking_connections', N'U') IS NULL
    THROW 51053, N'Chưa có speaking_connections.', 1;
-- Worker tự tạo UUID lúc nhận job; chỉ worker thắng claim được lấy context/gửi sự kiện.
IF COL_LENGTH(N'dbo.speaking_connections', N'worker_id') IS NULL
    EXEC(N'ALTER TABLE dbo.speaking_connections ADD worker_id uniqueidentifier NULL');
COMMIT TRAN;
GO
-- Xác minh cấu trúc, không đọc token hoặc transcript.
SELECT name, TYPE_NAME(user_type_id) AS type_name, is_nullable FROM sys.columns
WHERE object_id=OBJECT_ID(N'dbo.speaking_connections') AND name=N'worker_id';
GO
-- ROLLBACK BREAKING với source mới: tắt WebRTC, dừng toàn bộ worker và Java service, sao lưu worker_id.
-- Giữ cột nullable khi rollback application là lựa chọn ưu tiên, không mất dữ liệu.
-- Nếu cần hoàn tác DDL sau backup:
-- SET XACT_ABORT ON;
-- BEGIN TRAN;
-- IF COL_LENGTH(N'dbo.speaking_connections', N'worker_id') IS NOT NULL
--     ALTER TABLE dbo.speaking_connections DROP COLUMN worker_id;
-- COMMIT TRAN;
-- SELECT name FROM sys.columns WHERE object_id=OBJECT_ID(N'dbo.speaking_connections') AND name=N'worker_id';
