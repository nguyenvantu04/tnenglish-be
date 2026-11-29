-- 139: Chính sách giọng do API sở hữu; thêm bảng mới, không thay kết nối, binding hoặc phiên cũ.
USE [tnenglish];
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRAN;
-- Mỗi tác vụ giữ một allowlist có revision; JSON chỉ chứa ID/tên/ngôn ngữ, không chứa khóa.
IF OBJECT_ID(N'dbo.ai_voice_policies',N'U') IS NULL
 CREATE TABLE dbo.ai_voice_policies(
  task varchar(80) NOT NULL CONSTRAINT PK_ai_voice_policies PRIMARY KEY,
  connection_id uniqueidentifier NOT NULL,
  revision bigint NOT NULL,
  default_voice nvarchar(160) NOT NULL,
  voices_json nvarchar(max) NOT NULL,
  updated_by nvarchar(160) NOT NULL,
  updated_at datetime2 NOT NULL CONSTRAINT DF_ai_voice_policy_updated DEFAULT SYSUTCDATETIME(),
  CONSTRAINT FK_ai_voice_policy_connection FOREIGN KEY(connection_id) REFERENCES dbo.ai_connection_versions(id),
  CONSTRAINT CK_ai_voice_policy_json CHECK(ISJSON(voices_json)=1),
  CONSTRAINT CK_ai_voice_policy_revision CHECK(revision>0),
  CONSTRAINT CK_ai_voice_policy_task CHECK(task IN ('speaking.realtime','speaking.voice-preview','speaking.tts'))
 );
-- Mẫu nghe thử gắn connection bất biến và voice; chỉ tạo khi admin yêu cầu, tối đa 2 MiB mỗi mẫu.
IF OBJECT_ID(N'dbo.ai_voice_samples',N'U') IS NULL
 CREATE TABLE dbo.ai_voice_samples(
  connection_id uniqueidentifier NOT NULL,
  voice_id nvarchar(160) NOT NULL,
  mime varchar(40) NOT NULL,
  audio varbinary(max) NOT NULL,
  verified_at datetime2 NOT NULL CONSTRAINT DF_ai_voice_sample_verified DEFAULT SYSUTCDATETIME(),
  CONSTRAINT PK_ai_voice_samples PRIMARY KEY(connection_id,voice_id),
  CONSTRAINT FK_ai_voice_sample_connection FOREIGN KEY(connection_id) REFERENCES dbo.ai_connection_versions(id),
  CONSTRAINT CK_ai_voice_sample_size CHECK(DATALENGTH(audio)>44 AND DATALENGTH(audio)<=2097152),
  CONSTRAINT CK_ai_voice_sample_mime CHECK(mime IN ('audio/wav','audio/mpeg'))
 );
-- Nhật ký cấu hình phục vụ tra cứu thay đổi, giữ pre-image JSON; không ghi credential.
IF OBJECT_ID(N'dbo.ai_voice_policy_audit',N'U') IS NULL
 CREATE TABLE dbo.ai_voice_policy_audit(
  id bigint IDENTITY PRIMARY KEY, task varchar(80) NOT NULL, actor nvarchar(160) NOT NULL,
  previous_json nvarchar(max) NULL, next_json nvarchar(max) NOT NULL,
  occurred_at datetime2 NOT NULL CONSTRAINT DF_ai_voice_audit_at DEFAULT SYSUTCDATETIME()
 );
COMMIT TRAN;
-- Xác minh các bảng đã tạo; policy ban đầu phải rỗng để giữ nguyên luồng cũ.
SELECT name FROM sys.tables WHERE name IN ('ai_voice_policies','ai_voice_samples','ai_voice_policy_audit');
SELECT COUNT(*) AS policy_count FROM dbo.ai_voice_policies;
SELECT COUNT(*) AS sample_count FROM dbo.ai_voice_samples;
-- Rollback: dừng API/Speaking sau drain, triển khai binary trước thay đổi, sao lưu dữ liệu mới;
-- chỉ sau đó DBA chạy các câu dưới (không tự thực thi).
-- BEGIN TRAN;
-- DROP TABLE IF EXISTS dbo.ai_voice_policy_audit;
-- DROP TABLE IF EXISTS dbo.ai_voice_policies;
-- DROP TABLE IF EXISTS dbo.ai_voice_samples;
-- COMMIT TRAN;
-- Không cần phục hồi connection/binding vì migration không sửa chúng.
