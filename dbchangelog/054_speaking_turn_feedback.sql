-- 054: Lưu feedback/mục tiêu có evidence cùng assistant turn trong transaction answer hiện có.
-- Database: tnenglish_speaking. Không sửa transcript cũ, không suy diễn điểm phát âm.
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
USE tnenglish_speaking;
GO
BEGIN TRAN;
-- Kiểm tra schema gốc trước khi thêm cột nullable, giữ tương thích dữ liệu cũ.
IF OBJECT_ID(N'dbo.speaking_turns', N'U') IS NULL THROW 51054, N'Chưa có speaking_turns.', 1;
IF COL_LENGTH(N'dbo.speaking_turns', N'feedback_json') IS NULL
    EXEC(N'ALTER TABLE dbo.speaking_turns ADD feedback_json nvarchar(max) NULL');
-- Chỉ JSON hợp lệ hoặc NULL; schema chi tiết được xác minh tại application trước khi persist.
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name=N'CK_speaking_turn_feedback')
    EXEC(N'ALTER TABLE dbo.speaking_turns WITH CHECK ADD CONSTRAINT CK_speaking_turn_feedback CHECK (feedback_json IS NULL OR ISJSON(feedback_json)=1)');
COMMIT TRAN;
GO
-- Xác minh cột và constraint trusted, không hiển thị nội dung người học.
SELECT name,is_nullable FROM sys.columns WHERE object_id=OBJECT_ID(N'dbo.speaking_turns') AND name=N'feedback_json';
SELECT name,is_disabled,is_not_trusted FROM sys.check_constraints WHERE name=N'CK_speaking_turn_feedback';
GO
-- ROLLBACK BREAKING với source mới: dừng service, sao lưu feedback_json kèm turn ID.
-- Giữ cột nullable khi rollback application là lựa chọn ưu tiên.
-- Nếu cần xóa DDL sau backup:
-- SET XACT_ABORT ON;
-- BEGIN TRAN;
-- IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name=N'CK_speaking_turn_feedback')
--     ALTER TABLE dbo.speaking_turns DROP CONSTRAINT CK_speaking_turn_feedback;
-- IF COL_LENGTH(N'dbo.speaking_turns', N'feedback_json') IS NOT NULL
--     ALTER TABLE dbo.speaking_turns DROP COLUMN feedback_json;
-- COMMIT TRAN;
-- SELECT name FROM sys.columns WHERE object_id=OBJECT_ID(N'dbo.speaking_turns') AND name=N'feedback_json';
