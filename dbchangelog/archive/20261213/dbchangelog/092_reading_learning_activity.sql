-- 092: Cho phép skill READING trong receipt thời gian học API chính, giữ toàn bộ giá trị cũ.
USE tnenglish;
GO
SET XACT_ABORT ON;
BEGIN TRAN;
-- Guard bảng bắt buộc: không tự tạo bảng activity thay hệ thống hiện hữu.
IF OBJECT_ID(N'dbo.learning_active_sessions',N'U') IS NULL THROW 51092,N'Thiếu bảng learning_active_sessions.',1;
-- Thay constraint additive trong transaction; không UPDATE/DELETE dữ liệu lịch sử.
IF EXISTS(SELECT 1 FROM sys.check_constraints WHERE name=N'ck_learning_active_skill' AND parent_object_id=OBJECT_ID(N'dbo.learning_active_sessions'))
 ALTER TABLE dbo.learning_active_sessions DROP CONSTRAINT ck_learning_active_skill;
ALTER TABLE dbo.learning_active_sessions WITH CHECK ADD CONSTRAINT ck_learning_active_skill
 CHECK(skill IN('DICTATION','SHADOWING','VOCABULARY','SPEAKING','READING'));
COMMIT TRAN;
-- Xác minh constraint và thống kê theo skill, không lộ thông tin cá nhân.
SELECT name,definition,is_disabled,is_not_trusted FROM sys.check_constraints WHERE name=N'ck_learning_active_skill';
SELECT skill,COUNT_BIG(*) AS receipt_count FROM dbo.learning_active_sessions GROUP BY skill;
-- Rollback: tắt tracker Reading ở FE/API và giữ constraint additive để bảo toàn receipt READING đã có.
-- Chỉ khôi phục constraint bốn skill sau khi chủ dự án duyệt lưu trữ receipt READING riêng và xác minh không còn row READING.
-- Không tự xóa receipt hoặc restore đè DB API để rollback.
GO
