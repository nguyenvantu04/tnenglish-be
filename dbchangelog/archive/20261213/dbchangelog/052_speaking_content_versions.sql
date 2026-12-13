-- 052: Mở rộng nội dung Roleplay có mục tiêu, revision nháp và cấp độ A1–C2.
-- Database: tnenglish_speaking. Không sửa changelog cũ, không tạo dữ liệu bài mẫu.
-- Yêu cầu triển khai: sao lưu DB, dừng Speaking service cũ trước khi cập nhật source.
-- Additive; rollback DROP cột là BREAKING với source mới.
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
USE tnenglish_speaking;
GO
BEGIN TRAN;
-- Kiểm tra bảng nền trước khi thay đổi; không tạo lại schema chưa được cài đặt.
IF OBJECT_ID(N'dbo.speaking_scenarios', N'U') IS NULL OR OBJECT_ID(N'dbo.speaking_scenario_versions', N'U') IS NULL
    THROW 51052, N'Chưa có schema Speaking 040.', 1;
-- Nội dung nháp riêng trên cùng identity; bản learner vẫn đọc version bất biến.
IF COL_LENGTH(N'dbo.speaking_scenarios', N'content_json') IS NULL
    EXEC(N'ALTER TABLE dbo.speaking_scenarios ADD content_json nvarchar(max) NOT NULL CONSTRAINT DF_speaking_content DEFAULT N''{}''');
IF COL_LENGTH(N'dbo.speaking_scenarios', N'draft_revision') IS NULL
    EXEC(N'ALTER TABLE dbo.speaking_scenarios ADD draft_revision int NOT NULL CONSTRAINT DF_speaking_draft_revision DEFAULT 1');
IF COL_LENGTH(N'dbo.speaking_scenarios', N'published_revision') IS NULL
    EXEC(N'ALTER TABLE dbo.speaking_scenarios ADD published_revision int NULL');
-- Không backfill tiêu chí từ chuỗi goal cũ: admin phải review trước lần publish tiếp theo.
IF COL_LENGTH(N'dbo.speaking_scenario_versions', N'content_json') IS NULL
    EXEC(N'ALTER TABLE dbo.speaking_scenario_versions ADD content_json nvarchar(max) NOT NULL CONSTRAINT DF_speaking_version_content DEFAULT N''{}''');
-- Kiểm tra JSON và revision; dùng SQL động để nhận biết cột vừa thêm trong cùng transaction.
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name=N'CK_speaking_content_json')
    EXEC(N'ALTER TABLE dbo.speaking_scenarios WITH CHECK ADD CONSTRAINT CK_speaking_content_json CHECK (ISJSON(content_json)=1 AND draft_revision>0 AND (published_revision IS NULL OR published_revision>0))');
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name=N'CK_speaking_version_content_json')
    EXEC(N'ALTER TABLE dbo.speaking_scenario_versions WITH CHECK ADD CONSTRAINT CK_speaking_version_content_json CHECK (ISJSON(content_json)=1)');
-- Đồng bộ cấp độ với đặc tả base. Giữ nguyên dữ liệu A1–B2 và tên constraint hiện có.
IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name=N'CK_speaking_scenarios_level')
    ALTER TABLE dbo.speaking_scenarios DROP CONSTRAINT CK_speaking_scenarios_level;
ALTER TABLE dbo.speaking_scenarios WITH CHECK ADD CONSTRAINT CK_speaking_scenarios_level
    CHECK (level IN (N'A1',N'A2',N'B1',N'B2',N'C1',N'C2'));
COMMIT TRAN;
GO
-- Xác minh cột và constraint trusted sau khi chạy; không hiển thị nội dung hội thoại.
SELECT OBJECT_NAME(object_id) AS table_name,name,is_nullable FROM sys.columns
WHERE object_id IN (OBJECT_ID(N'dbo.speaking_scenarios'),OBJECT_ID(N'dbo.speaking_scenario_versions'))
AND name IN (N'content_json',N'draft_revision',N'published_revision');
SELECT name,is_disabled,is_not_trusted FROM sys.check_constraints
WHERE name IN (N'CK_speaking_content_json',N'CK_speaking_version_content_json',N'CK_speaking_scenarios_level');
GO
-- ROLLBACK BREAKING (thao tác thủ công có chủ đích):
-- 1. Dừng source mới và sao lưu content_json/draft_revision/published_revision cùng identity/version.
-- 2. Nếu đã có bài C1/C2, không ép về A1–B2; restore pre-image hoặc di chuyển nội dung sau review.
-- 3. Giữ cột additive khi rollback application là phương án không mất dữ liệu được ưu tiên.
-- 4. Nếu bắt buộc xóa cột: sau backup, DROP CK_speaking_content_json và CK_speaking_version_content_json;
--    DROP các DEFAULT DF_speaking_content, DF_speaking_draft_revision, DF_speaking_version_content;
--    DROP content_json/draft_revision/published_revision của speaking_scenarios và content_json của versions
--    trong transaction. Chỉ khôi phục CHECK A1–B2 khi SELECT level xác nhận không có C1/C2.
-- 5. Xác minh sys.columns/sys.check_constraints và số lượng identity/version so với bản backup.
