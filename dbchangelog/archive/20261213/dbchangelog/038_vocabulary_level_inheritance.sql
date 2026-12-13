/* Quy tắc cấp độ: bộ đơn cấp kế thừa; MULTI phân loại theo unit.
   BREAKING về ngữ nghĩa: vocabularies.level không còn là nguồn cấp độ.
   Không xóa dữ liệu cũ. Chạy trước khi triển khai phiên bản BE/FE mới. */
USE tnenglish_vocabulary;
SET XACT_ABORT ON;
BEGIN TRAN;
-- Kiểm tra các bảng/cột bắt buộc trước khi thay đổi dữ liệu.
IF OBJECT_ID('dbo.vocabulary_sets','U') IS NULL OR COL_LENGTH('dbo.word_sets','cefr_level') IS NULL
    THROW 50001, N'Thiếu bảng hoặc cột cấp độ; cần migration nền trước.', 1;
-- Lưu pre-image duy nhất cho hoàn tác, kể cả trạng thái xuất bản/version.
IF OBJECT_ID('dbo.level_migration_038_collections','U') IS NULL
    SELECT id, level, is_published, content_version INTO dbo.level_migration_038_collections FROM dbo.vocabulary_sets;
IF OBJECT_ID('dbo.level_migration_038_units','U') IS NULL
    SELECT id, cefr_level INTO dbo.level_migration_038_units FROM dbo.word_sets;
-- Chỉ thực hiện chuyển đổi một lần, không diễn giải lại nội dung do admin chỉnh sau triển khai.
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE class=0 AND name=N'level_migration_038')
BEGIN
    -- Bộ không có cấp CEFR đơn hợp lệ được biểu diễn rõ là đa cấp độ.
    UPDATE dbo.vocabulary_sets SET level='MULTI', content_version=content_version+1
    WHERE level IS NULL OR level NOT IN ('A1','A2','B1','B2','C1','C2','MULTI');
    -- Lưu mức hiện tại vào unit cho chuyển đổi MULTI sau này; không sửa từ/nghĩa.
    UPDATE s SET cefr_level=c.level FROM dbo.word_sets s
    JOIN dbo.vocabulary_sets c ON c.id=s.vocabulary_set_id WHERE c.level<>'MULTI';
    -- Không suy đoán cấp độ unit từ từ riêng lẻ. Bộ đa cấp thiếu phân loại trở về nháp.
    UPDATE c SET is_published=0, content_version=content_version+1 FROM dbo.vocabulary_sets c
    WHERE c.level='MULTI' AND c.is_published=1 AND EXISTS
      (SELECT 1 FROM dbo.word_sets s WHERE s.vocabulary_set_id=c.id
       AND (s.cefr_level IS NULL OR s.cefr_level NOT IN ('A1','A2','B1','B2','C1','C2')));
    EXEC sys.sp_addextendedproperty @name=N'level_migration_038', @value=N'applied';
END;
COMMIT;
-- Xác minh chế độ bộ và các unit cần admin phân loại trước xuất bản.
SELECT level, is_published, COUNT(*) AS collections FROM dbo.vocabulary_sets GROUP BY level,is_published;
SELECT c.id AS collection_id,c.name,s.id AS unit_id,s.name,s.cefr_level
FROM dbo.word_sets s JOIN dbo.vocabulary_sets c ON c.id=s.vocabulary_set_id
WHERE c.level='MULTI' AND s.cefr_level IS NULL;
/* ROLLBACK: dừng ghi nội dung, sao lưu DB, khôi phục bản BE/FE cũ rồi chạy khối sau.
   Pre-image chỉ phù hợp khi chưa có chỉnh sửa mới; nếu có phải đối chiếu thủ công,
   không ghi đè các bản ghi admin đã thay đổi sau migration.
BEGIN TRAN;
UPDATE c SET level=b.level,is_published=b.is_published,content_version=b.content_version
FROM dbo.vocabulary_sets c JOIN dbo.level_migration_038_collections b ON b.id=c.id;
UPDATE s SET cefr_level=b.cefr_level FROM dbo.word_sets s JOIN dbo.level_migration_038_units b ON b.id=s.id;
EXEC sys.sp_dropextendedproperty @name=N'level_migration_038';
COMMIT;
*/
