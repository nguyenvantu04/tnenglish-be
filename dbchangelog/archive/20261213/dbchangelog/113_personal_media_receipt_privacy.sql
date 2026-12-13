/*
  113 — Gắn receipt với media để xóa transcript/câu trả lời lưu trong receipt khi xóa bài.
  Không sửa changelog112 đã áp dụng. Bổ sung nullable để tương thích receipt cũ;
  tính năng mới chưa có dữ liệu trước khi thêm cột này trên local.
*/
USE [tnenglish_shadowing];
GO
SET XACT_ABORT ON;
BEGIN TRAN;
-- Cột phạm vi phục vụ thu hồi nội dung nhạy cảm; không FK để giữ tombstone chống retry trùng.
IF COL_LENGTH(N'dbo.personal_media_operations',N'media_id') IS NULL
ALTER TABLE dbo.personal_media_operations ADD media_id UNIQUEIDENTIFIER NULL;
-- Chỉ mục giúp xóa dữ liệu receipt theo tài khoản và media, không quét transcript JSON.
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.personal_media_operations') AND name=N'IX_personal_operations_media')
CREATE INDEX IX_personal_operations_media ON dbo.personal_media_operations(user_id,media_id);
COMMIT TRAN;
-- Xác minh metadata, không in nội dung học hoặc thông tin nhận dạng.
SELECT name,TYPE_NAME(user_type_id) AS data_type,is_nullable FROM sys.columns
WHERE object_id=OBJECT_ID(N'dbo.personal_media_operations') AND name=N'media_id';
GO
/* ROLLBACK THỦ CÔNG: dừng module personal-media, sao lưu bảng operations trước.
   Mất cột sẽ mất khả năng thu hồi receipt theo media; chỉ rollback cùng code tương ứng.
BEGIN TRAN;
DROP INDEX IF EXISTS IX_personal_operations_media ON dbo.personal_media_operations;
ALTER TABLE dbo.personal_media_operations DROP COLUMN media_id;
COMMIT TRAN;
*/
