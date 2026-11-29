/*
  112 — Thư viện media cá nhân Premium, lưu trong DB Shadowing; không dùng kho bài công khai.
  Dữ liệu cũ không bị sửa. Mỗi media có chủ sở hữu, transcript bất biến theo phiên bản,
  thao tác idempotent, hạn mức theo tháng UTC, lịch sử riêng cho hai chế độ học.
  Rollback: dừng tính năng /shadowing/personal trước, sao lưu các bảng personal_* và
  thư mục uploads/personal-media. Sau khi chủ dự án xác nhận bỏ dữ liệu mới, chạy khối
  rollback ở cuối. Không xóa file media bằng SQL; xử lý thư mục đã sao lưu riêng.
*/
USE [tnenglish_shadowing];
GO
SET XACT_ABORT ON;
BEGIN TRAN;
-- Media nguồn: không có FK đến kho bài công khai hay DB tài khoản; user_id lấy từ JWT.
IF OBJECT_ID(N'dbo.personal_media', N'U') IS NULL
CREATE TABLE dbo.personal_media (
 id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
 user_id NVARCHAR(36) NOT NULL,
 title NVARCHAR(255) NOT NULL,
 source_kind VARCHAR(12) NOT NULL,
 youtube_id VARCHAR(11) NULL,
 state VARCHAR(20) NOT NULL,
 source_name NVARCHAR(120) NULL,
 source_type VARCHAR(80) NULL,
 source_bytes BIGINT NOT NULL DEFAULT 0,
 storage_bytes BIGINT NOT NULL DEFAULT 0,
 duration_seconds FLOAT NOT NULL DEFAULT 0,
 version INT NOT NULL DEFAULT 0,
 revision BIGINT NOT NULL DEFAULT 1,
 error_code VARCHAR(80) NULL,
 lease_token UNIQUEIDENTIFIER NULL,
 lease_until DATETIME2 NULL,
 created_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
 updated_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
 CONSTRAINT CK_personal_media_state CHECK (state IN ('QUEUED','PROCESSING','TRANSCRIBING','REVIEW','READY','FAILED','DELETED')),
 CONSTRAINT CK_personal_media_source CHECK (source_kind IN ('AUDIO','VIDEO','YOUTUBE'))
);
-- Chỉ mục quyền sở hữu/danh sách và hàng đợi nền; không suy quyền từ UUID không đoán được.
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.personal_media') AND name=N'IX_personal_media_owner')
CREATE INDEX IX_personal_media_owner ON dbo.personal_media(user_id,state,created_at DESC);
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.personal_media') AND name=N'IX_personal_media_jobs')
CREATE INDEX IX_personal_media_jobs ON dbo.personal_media(state,created_at);
-- Phiên bản transcript chỉ INSERT; sửa bài không đổi đáp án hay điểm của lịch sử cũ.
IF OBJECT_ID(N'dbo.personal_media_versions', N'U') IS NULL
CREATE TABLE dbo.personal_media_versions (
 media_id UNIQUEIDENTIFIER NOT NULL,
 version INT NOT NULL,
 sentences_json NVARCHAR(MAX) NOT NULL,
 origin VARCHAR(12) NOT NULL,
 created_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
 CONSTRAINT PK_personal_media_versions PRIMARY KEY(media_id,version),
 CONSTRAINT FK_personal_media_versions_media FOREIGN KEY(media_id) REFERENCES dbo.personal_media(id)
);
-- Sổ hạn mức: reserved trước gọi AI, consumed khi sắp gửi; kết quả mơ hồ không tự gửi lại.
IF OBJECT_ID(N'dbo.personal_media_usage', N'U') IS NULL
CREATE TABLE dbo.personal_media_usage (
 id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
 user_id NVARCHAR(36) NOT NULL,
 media_id UNIQUEIDENTIFIER NOT NULL,
 month_utc CHAR(7) NOT NULL,
 seconds INT NOT NULL,
 state VARCHAR(12) NOT NULL,
 created_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
 CONSTRAINT CK_personal_usage_seconds CHECK(seconds>0),
 CONSTRAINT CK_personal_usage_state CHECK(state IN ('RESERVED','CONSUMED','RELEASED'))
);
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.personal_media_usage') AND name=N'IX_personal_usage_owner_month')
CREATE INDEX IX_personal_usage_owner_month ON dbo.personal_media_usage(user_id,month_utc,state);
-- Receipt chống thao tác trùng khi mất ACK/reload; giữ tombstone receipt sau khi xóa media.
IF OBJECT_ID(N'dbo.personal_media_operations', N'U') IS NULL
CREATE TABLE dbo.personal_media_operations (
 user_id NVARCHAR(36) NOT NULL,
 operation_key VARCHAR(100) NOT NULL,
 action VARCHAR(30) NOT NULL,
 body_hash CHAR(64) NOT NULL,
 receipt_json NVARCHAR(MAX) NOT NULL,
 created_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
 CONSTRAINT PK_personal_media_operations PRIMARY KEY(user_id,operation_key)
);
-- Tiến độ từng chế độ gắn với phiên bản; sửa transcript không ghi đè tiến độ cũ.
IF OBJECT_ID(N'dbo.personal_media_progress', N'U') IS NULL
CREATE TABLE dbo.personal_media_progress (
 media_id UNIQUEIDENTIFIER NOT NULL,
 version INT NOT NULL,
 mode VARCHAR(12) NOT NULL,
 sentence_index INT NOT NULL,
 completed_json NVARCHAR(MAX) NOT NULL,
 updated_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
 CONSTRAINT PK_personal_media_progress PRIMARY KEY(media_id,version,mode),
 CONSTRAINT FK_personal_progress_version FOREIGN KEY(media_id,version) REFERENCES dbo.personal_media_versions(media_id,version)
);
-- Kết quả Dictation/Shadowing bất biến; bản ghi chấm tạm không phát công khai.
IF OBJECT_ID(N'dbo.personal_media_attempts', N'U') IS NULL
CREATE TABLE dbo.personal_media_attempts (
 id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
 media_id UNIQUEIDENTIFIER NOT NULL,
 user_id NVARCHAR(36) NOT NULL,
 version INT NOT NULL,
 sentence_index INT NOT NULL,
 mode VARCHAR(12) NOT NULL,
 state VARCHAR(12) NOT NULL,
 answer NVARCHAR(2000) NULL,
 scorer VARCHAR(12) NULL,
 audio_name VARCHAR(80) NULL,
 result_json NVARCHAR(MAX) NULL,
 created_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
 updated_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
 CONSTRAINT FK_personal_attempt_version FOREIGN KEY(media_id,version) REFERENCES dbo.personal_media_versions(media_id,version)
);
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'dbo.personal_media_attempts') AND name=N'IX_personal_attempt_owner')
CREATE INDEX IX_personal_attempt_owner ON dbo.personal_media_attempts(user_id,media_id,created_at DESC);
-- Ticket phát media ngắn hạn: chỉ lưu hash, không token; xóa media thu hồi toàn bộ ticket.
IF OBJECT_ID(N'dbo.personal_media_tickets', N'U') IS NULL
CREATE TABLE dbo.personal_media_tickets (
 token_hash CHAR(64) NOT NULL PRIMARY KEY,
 media_id UNIQUEIDENTIFIER NOT NULL,
 user_id NVARCHAR(36) NOT NULL,
 asset VARCHAR(12) NOT NULL,
 expires_at DATETIME2 NOT NULL,
 CONSTRAINT FK_personal_ticket_media FOREIGN KEY(media_id) REFERENCES dbo.personal_media(id)
);
COMMIT TRAN;
-- Xác minh các bảng và chỉ mục vừa tạo, không trả transcript hay dữ liệu cá nhân.
SELECT name FROM sys.tables WHERE name LIKE 'personal_media%' ORDER BY name;
SELECT t.name AS table_name,i.name AS index_name FROM sys.indexes i JOIN sys.tables t ON i.object_id=t.object_id
WHERE t.name LIKE 'personal_media%' AND i.name IS NOT NULL ORDER BY t.name,i.name;
GO
/* ROLLBACK THỦ CÔNG — BREAKING đối với dữ liệu tính năng mới, chỉ chạy sau sao lưu:
BEGIN TRAN;
DROP TABLE IF EXISTS dbo.personal_media_tickets;
DROP TABLE IF EXISTS dbo.personal_media_attempts;
DROP TABLE IF EXISTS dbo.personal_media_progress;
DROP TABLE IF EXISTS dbo.personal_media_operations;
DROP TABLE IF EXISTS dbo.personal_media_usage;
DROP TABLE IF EXISTS dbo.personal_media_versions;
DROP TABLE IF EXISTS dbo.personal_media;
COMMIT TRAN;
*/
