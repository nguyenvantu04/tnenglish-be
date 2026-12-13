-- 110: Mở thêm WRITING trong receipt thời gian học, không thay/xóa lịch sử của năm skill cũ.
USE tnenglish;
GO
SET XACT_ABORT ON;
BEGIN TRAN;
-- Kiểm tra bảng và constraint trước khi thay; giữ khóa trong transaction ngắn.
IF OBJECT_ID(N'dbo.learning_active_sessions',N'U') IS NULL THROW 51110,N'Thiếu learning_active_sessions; không tự tạo thay hệ thống.',1;
IF EXISTS(SELECT 1 FROM sys.check_constraints WHERE name=N'ck_learning_active_skill' AND parent_object_id=OBJECT_ID(N'dbo.learning_active_sessions'))
 ALTER TABLE dbo.learning_active_sessions DROP CONSTRAINT ck_learning_active_skill;
-- Additive: tất cả giá trị hiện có vẫn hợp lệ. Không UPDATE/DELETE dữ liệu.
ALTER TABLE dbo.learning_active_sessions WITH CHECK ADD CONSTRAINT ck_learning_active_skill
 CHECK(skill IN('DICTATION','SHADOWING','VOCABULARY','SPEAKING','READING','WRITING'));
COMMIT TRAN;
-- Xác minh constraint trusted và thống kê tổng hợp, không đọc user/essay.
SELECT name,definition,is_disabled,is_not_trusted FROM sys.check_constraints WHERE name=N'ck_learning_active_skill';
SELECT skill,COUNT_BIG(*) AS receipts FROM dbo.learning_active_sessions GROUP BY skill;
-- Rollback: tắt tracker/nhánh WRITING ở API; giữ constraint additive để bảo toàn receipt đã có.
-- Chỉ khôi phục constraint cũ sau khi owner duyệt lưu trữ riêng và xác minh không còn WRITING; không tự xóa/restore DB.
GO
