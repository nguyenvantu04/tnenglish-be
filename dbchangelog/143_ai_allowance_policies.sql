-- Chính sách AI: chỉ thêm bảng quản trị; NULL giữ nguyên hạn mức runtime, không thay Free/Premium đang dùng.
USE tnenglish;
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRAN;
-- Chính sách theo tính năng/gói; revision dùng chống ghi đè giữa quản trị viên.
IF OBJECT_ID(N'dbo.ai_allowance_policies',N'U') IS NULL
CREATE TABLE dbo.ai_allowance_policies(
 feature varchar(80) NOT NULL,[plan] varchar(10) NOT NULL,daily_limit int NULL,
 revision bigint NOT NULL DEFAULT 0,updated_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),
 CONSTRAINT PK_ai_allowance_policies PRIMARY KEY(feature,[plan]),
 CONSTRAINT CK_ai_allowance_plan CHECK([plan] IN('FREE','PREMIUM')),
 CONSTRAINT CK_ai_allowance_limit CHECK(daily_limit IS NULL OR daily_limit BETWEEN 0 AND 1000000));
-- Khởi tạo kế thừa, tuyệt đối không suy diễn mức mới cho gói trả phí.
INSERT dbo.ai_allowance_policies(feature,[plan])
SELECT f.feature,p.[plan] FROM (VALUES('speaking.practice'),('writing.grading'),('reading.explanation'),('vocabulary.context-reading'),('vocabulary.word-lookup')) f(feature)
CROSS JOIN (VALUES('FREE'),('PREMIUM')) p([plan])
WHERE NOT EXISTS(SELECT 1 FROM dbo.ai_allowance_policies x WHERE x.feature=f.feature AND x.[plan]=p.[plan]);
-- Giá trị runtime do module báo về; không lấy secret hoặc cấu hình provider.
IF OBJECT_ID(N'dbo.ai_allowance_baselines',N'U') IS NULL
CREATE TABLE dbo.ai_allowance_baselines(feature varchar(80) NOT NULL PRIMARY KEY,daily_limit int NOT NULL,
 observed_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),CONSTRAINT CK_ai_allowance_baseline CHECK(daily_limit BETWEEN 1 AND 1000000));
-- Ngoại lệ từng người chỉ có tác dụng trong đúng kỳ tính năng, không kéo dài vô hạn.
IF OBJECT_ID(N'dbo.ai_allowance_adjustments',N'U') IS NULL
CREATE TABLE dbo.ai_allowance_adjustments(user_id nvarchar(36) NOT NULL,feature varchar(80) NOT NULL,period_key date NOT NULL,
 bonus int NOT NULL DEFAULT 0,blocked bit NOT NULL DEFAULT 0,revision bigint NOT NULL DEFAULT 0,
 CONSTRAINT PK_ai_allowance_adjustments PRIMARY KEY(user_id,feature,period_key),
 CONSTRAINT CK_ai_allowance_bonus CHECK(bonus BETWEEN 0 AND 1000000));
-- Nhật ký bất biến, request_id duy nhất bảo vệ thao tác cộng bù khi response bị mất.
IF OBJECT_ID(N'dbo.ai_allowance_audit',N'U') IS NULL
CREATE TABLE dbo.ai_allowance_audit(id bigint IDENTITY PRIMARY KEY,request_id uniqueidentifier NOT NULL UNIQUE,
 actor nvarchar(100) NOT NULL,action varchar(20) NOT NULL,user_id nvarchar(36) NULL,
 feature varchar(80) NOT NULL,[plan] varchar(10) NULL,period_key date NULL,
 before_value nvarchar(200) NOT NULL,after_value nvarchar(200) NOT NULL,reason nvarchar(500) NOT NULL,
 created_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME());
-- Chỉ mục phục vụ lịch sử theo tài khoản, không chứa prompt hoặc nội dung người học.
IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.ai_allowance_audit') AND name='IX_ai_allowance_audit_user')
CREATE INDEX IX_ai_allowance_audit_user ON dbo.ai_allowance_audit(user_id,id DESC);
COMMIT;
-- Xác minh: 10 chính sách kế thừa và cấu trúc bảng, không lộ dữ liệu nhạy cảm.
SELECT feature,[plan],daily_limit,revision FROM dbo.ai_allowance_policies ORDER BY feature,[plan];
SELECT name FROM sys.tables WHERE name LIKE 'ai_allowance_%';
-- Rollback: đưa module về bản code trước, dừng ghi quản trị, lưu bản sao 4 bảng và lịch sử.
-- Sau khi duyệt backup riêng, có thể DROP lần lượt ai_allowance_audit, ai_allowance_adjustments,
-- ai_allowance_baselines, ai_allowance_policies. KHÔNG chạy rollback tự động; sẽ mất lịch sử cấp bù.
