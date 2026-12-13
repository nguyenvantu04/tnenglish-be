/* 229 - Tạo danh mục riêng cho video 2–10 Daily Dictation A1.
API tạo danh mục hiện lỗi Unknown Listening catalog cache owner trước khi ghi.
Chỉ bổ sung hai module_topics, không sửa cache, account hoặc bài số 1.
SQLCMD ExpectedServer, BackupVerified=YES; chạy sau backup228 và VERIFYONLY.
Rollback: chỉ xóa hai danh mục này khi không có bài tham chiếu và owner duyệt;
không xóa danh mục/bài tự động, không RESTORE đè DB đang dùng. */
:on error exit
SET NOCOUNT ON;
SET XACT_ABORT ON;
USE [tnenglish_listening];
GO
-- Kiểm tra instance, xác nhận backup và schema trước khi bổ sung danh mục nền.
IF N'$(ExpectedServer)'<>CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) OR N'$(BackupVerified)'<>N'YES'
 THROW 51229,N'Phải xác minh đúng instance và backup trước khi tạo danh mục.',1;
IF OBJECT_ID(N'dictation.module_topics',N'U') IS NULL OR OBJECT_ID(N'shadowing.module_topics',N'U') IS NULL
 THROW 51229,N'Thiếu bảng danh mục module.',1;
BEGIN TRANSACTION;
-- Tên và slug riêng, chạy lại giữ nguyên danh mục có sẵn, không ghi đè biên tập.
IF NOT EXISTS(SELECT 1 FROM dictation.module_topics WITH(UPDLOCK,HOLDLOCK) WHERE name=N'Daily Dictation A1')
 INSERT dictation.module_topics(name,name_en,slug,description,is_active,topic_version)
 VALUES(N'Daily Dictation A1',N'Daily Dictation A1',N'daily-dictation-a1-easy-learning-english',N'Easy Learning English - Daily Dictation A1. Owner xác nhận có phép riêng để sử dụng trên TNEnglish.',1,0);
IF NOT EXISTS(SELECT 1 FROM shadowing.module_topics WITH(UPDLOCK,HOLDLOCK) WHERE name=N'Daily Dictation A1')
 INSERT shadowing.module_topics(name,name_en,slug,description,is_active,topic_version)
 VALUES(N'Daily Dictation A1',N'Daily Dictation A1',N'daily-dictation-a1-easy-learning-english',N'Easy Learning English - Daily Dictation A1. Owner xác nhận có phép riêng để sử dụng trên TNEnglish.',1,0);
-- Chặn dùng lại danh mục đã bị ngừng hoạt động, không tự bật lại dữ liệu cũ.
IF (SELECT COUNT(*) FROM dictation.module_topics WHERE name=N'Daily Dictation A1' AND is_active=1)<>1
 OR (SELECT COUNT(*) FROM shadowing.module_topics WHERE name=N'Daily Dictation A1' AND is_active=1)<>1
 THROW 51229,N'Danh mục thiếu, trùng hoặc đã ngừng hoạt động.',1;
COMMIT TRANSACTION;
-- Xác minh metadata nền, không xuất định danh hoặc nội dung người học.
SELECT N'dictation' AS module,id,name,slug,is_active,topic_version FROM dictation.module_topics WHERE name=N'Daily Dictation A1';
SELECT N'shadowing' AS module,id,name,slug,is_active,topic_version FROM shadowing.module_topics WHERE name=N'Daily Dictation A1';
GO
