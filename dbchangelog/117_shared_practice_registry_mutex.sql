/* Khóa tuần tự registry qua một hàng SQL chuẩn, dùng được từ cả hai datasource.
Không sửa nội dung phiên bản/bài học. Tránh phụ thuộc return-code stored procedure qua driver JDBC.
*/
USE tnenglish_dictation;
SET XACT_ABORT ON;
BEGIN TRY
BEGIN TRAN;
-- Bảng chỉ có đúng khóa 1; UPDLOCK/HOLDLOCK trên hàng này tuần tự hóa hai chiều cùng transaction.
IF OBJECT_ID(N'dbo.practice_content_mutex',N'U') IS NULL
 CREATE TABLE dbo.practice_content_mutex(id int NOT NULL PRIMARY KEY,CONSTRAINT CK_practice_content_mutex CHECK(id=1));
IF NOT EXISTS(SELECT 1 FROM dbo.practice_content_mutex WITH(UPDLOCK,HOLDLOCK) WHERE id=1)
 INSERT dbo.practice_content_mutex(id) VALUES(1);
COMMIT;
END TRY
BEGIN CATCH
 IF @@TRANCOUNT>0 ROLLBACK;
 THROW;
END CATCH;
-- Xác minh có đúng một hàng; không có phiên bản nào được tự tạo.
SELECT id FROM dbo.practice_content_mutex;
SELECT COUNT_BIG(*) versions FROM dbo.practice_content_versions;
/* Rollback: dừng code dùng registry rồi mới chạy, không xóa snapshot hay bài luyện tập.
BEGIN TRAN;
IF OBJECT_ID(N'dbo.practice_content_mutex',N'U') IS NOT NULL DROP TABLE dbo.practice_content_mutex;
COMMIT;
*/
