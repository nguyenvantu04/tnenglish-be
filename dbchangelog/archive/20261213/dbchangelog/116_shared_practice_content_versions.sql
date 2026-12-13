/* Nguồn nội dung bất biến dùng lại giữa Dictation và Shadowing trên cùng SQL Server.
Không ghép các bài cũ theo ID; không đổi trạng thái, transcript, kết quả hay phê duyệt hiện có.
Rollback: dừng hai service, xuất hai bảng này và kho private-media/practice-content trước.
Chỉ DROP sau khi gỡ code dùng registry; các bài đã nhận vẫn có media/câu độc lập và được giữ nguyên.
Không xóa file kho nguồn khi chưa xác minh mọi tham chiếu/retention.
*/
USE tnenglish_dictation;
SET XACT_ABORT ON;
BEGIN TRY
BEGIN TRAN;
-- Mỗi dòng là một snapshot bất biến, kèm digest audio và payload; không ghi đè khi người biên tập sửa.
IF OBJECT_ID(N'tnenglish_dictation.dbo.practice_content_versions',N'U') IS NULL
 CREATE TABLE tnenglish_dictation.dbo.practice_content_versions(
  id uniqueidentifier NOT NULL PRIMARY KEY,
  content_id uniqueidentifier NOT NULL,
  version_number bigint NOT NULL,
  fingerprint varchar(64) NOT NULL,
  audio_sha256 varchar(64) NOT NULL,
  payload nvarchar(max) NOT NULL,
  origin_module varchar(12) NOT NULL,
  origin_lesson_id bigint NOT NULL,
  created_by nvarchar(128) NOT NULL,
  created_at datetimeoffset NOT NULL DEFAULT SYSDATETIMEOFFSET(),
  CONSTRAINT UQ_practice_content_version UNIQUE(content_id,version_number),
  CONSTRAINT UQ_practice_content_fingerprint UNIQUE(content_id,fingerprint),
  CONSTRAINT CK_practice_content_json CHECK(ISJSON(payload)=1),
  CONSTRAINT CK_practice_content_module CHECK(origin_module IN('dictation','shadowing'))
 );
-- Bài luyện tập giữ ID/câu/lịch sử riêng; liên kết chỉ mô tả phiên bản đã nhận, không kéo theo xóa nguồn.
IF OBJECT_ID(N'tnenglish_dictation.dbo.practice_content_links',N'U') IS NULL
 CREATE TABLE tnenglish_dictation.dbo.practice_content_links(
  module varchar(12) NOT NULL,
  lesson_id bigint NOT NULL,
  version_id uniqueidentifier NOT NULL,
  linked_at datetimeoffset NOT NULL DEFAULT SYSDATETIMEOFFSET(),
  PRIMARY KEY(module,lesson_id),
  CONSTRAINT FK_practice_content_link_version FOREIGN KEY(version_id) REFERENCES dbo.practice_content_versions(id),
  CONSTRAINT CK_practice_content_link_module CHECK(module IN('dictation','shadowing'))
 );
-- Tra cứu counterpart theo phiên bản; ID bài ở DB riêng nên không tạo FK cross-database giả.
IF NOT EXISTS(SELECT 1 FROM tnenglish_dictation.sys.indexes WHERE name='IX_practice_content_link_version' AND object_id=OBJECT_ID(N'tnenglish_dictation.dbo.practice_content_links'))
 CREATE INDEX IX_practice_content_link_version ON tnenglish_dictation.dbo.practice_content_links(version_id,module);
COMMIT TRAN;
END TRY
BEGIN CATCH
 IF @@TRANCOUNT>0 ROLLBACK TRAN;
 THROW;
END CATCH;
-- Xác minh cấu trúc/dữ liệu, migration mới không seed nội dung hay thay đổi các bài cũ.
SELECT COUNT_BIG(*) versions FROM tnenglish_dictation.dbo.practice_content_versions;
SELECT COUNT_BIG(*) links FROM tnenglish_dictation.dbo.practice_content_links;
SELECT COLUMN_NAME,DATA_TYPE FROM tnenglish_dictation.INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME IN('practice_content_versions','practice_content_links');
/* SQL rollback sau khi gỡ code registry, xuất backup và xác minh không còn ghi:
BEGIN TRAN;
IF OBJECT_ID(N'tnenglish_dictation.dbo.practice_content_links',N'U') IS NOT NULL DROP TABLE tnenglish_dictation.dbo.practice_content_links;
IF OBJECT_ID(N'tnenglish_dictation.dbo.practice_content_versions',N'U') IS NOT NULL DROP TABLE tnenglish_dictation.dbo.practice_content_versions;
COMMIT TRAN;
*/
