/* 199 - Sổ dùng lượng bền vững và biên nhận cấp Premium, không đổi giá/quota/kỳ hạn.
Áp dụng vào sáu DB canonical sau consolidation182/195, KHÔNG chạy bootstrap cho DB đang dùng.
Yêu cầu SQLCMD: ExpectedServer, BackupVerified=YES, WritersStopped=YES, CanonicalCutoverVerified=YES.
Operator backup ba DB bị tác động + tnenglish; dừng writers Word Lookup/Shadowing
và webhook Premium, chờ job đang chạy kết thúc, triển khai Identity/Platform/Vocabulary/Listening đồng bộ.
Counter Word Lookup cũ ở RAM không thể tái dựng: cửa sổ ngày UTC chứa cutover không được
coi là 0. Migration đặt complete_from sang ngày UTC kế tiếp; yêu cầu mới tạm unavailable
đến mốc đó. Nên migration trước 00:00 UTC và chỉ bật lại Word Lookup sau mốc đó.
BREAKING wire rollout: endpoint internal premium/grant yêu cầu grantKey; không rolling-mix
Platform cũ với Identity mới trong lúc nhận webhook. Không tác động quyền admin cấp gói trực tiếp.
Rollback: dừng writers, rollback source cả bốn service cùng lúc; giữ nguyên các bảng/cột mới
và biên nhận để không làm mất bằng chứng hoặc cấp lại đơn. Không DROP/DELETE ledger để hoàn quota.
Nếu buộc loại schema: xuất/kiểm tra backup ledger + receipts và đối soát tất cả đơn trước,
chỉ làm bằng migration rollback riêng được owner duyệt. Không giảm premium_expires_at tự động.
Không seed dữ liệu cá nhân, không gọi provider hoặc tạo thanh toán. Transaction độc lập từng DB;
lỗi giữa các DB: giữ DB đã commit, sửa lỗi rồi chạy lại script idempotent, không reset DB. */
:on error exit
SET NOCOUNT ON;
SET XACT_ABORT ON;
USE [master];
GO
-- Fail closed: operator cấp biến SQLCMD chính xác, script không tự chọn server/mốc cutover.
IF N'$(BackupVerified)'<>N'YES' OR N'$(WritersStopped)'<>N'YES'
 THROW 51199,N'Yêu cầu backup đã xác minh và dừng writers trước migration199.',1;
IF N'$(ExpectedServer)'<>CONVERT(nvarchar(128),SERVERPROPERTY('ServerName'))
 THROW 51199,N'Instance không khớp ExpectedServer; không chạy migration199.',1;
-- DB nguồn cũ được giữ để rollback theo195; không yêu cầu DROP nguồn để nâng cấp target.
IF N'$(CanonicalCutoverVerified)'<>N'YES'
 THROW 51199,N'Phải xác nhận các service đã cutover DB canonical; không ghi tiếp DB nguồn cũ.',1;
-- Kiểm tra các DB service đã tồn tại; không tự tạo/ghi vào bộ DB kỹ năng cũ.
IF DB_ID(N'tnenglish') IS NULL OR DB_ID(N'tnenglish_auth') IS NULL
 OR DB_ID(N'tnenglish_listening') IS NULL OR DB_ID(N'tnenglish_vocabulary') IS NULL
 THROW 51199,N'Thiếu DB canonical; hoàn tất consolidation trước migration199.',1;
GO
USE [tnenglish_vocabulary];
GO
BEGIN TRANSACTION;
-- Sổ Word Lookup chỉ giữ hash input và response hợp lệ để replay; không lưu raw context/key/provider.
IF OBJECT_ID(N'dbo.word_lookup_usage',N'U') IS NULL
BEGIN
 CREATE TABLE dbo.word_lookup_usage(
  user_id nvarchar(36) NOT NULL,
  request_id uniqueidentifier NOT NULL,
  body_hash varchar(64) NOT NULL,
  period_key date NOT NULL,
  state varchar(20) NOT NULL,
  result_json nvarchar(max) NULL,
  created_at datetime2(7) NOT NULL CONSTRAINT DF_word_lookup_usage_created DEFAULT SYSUTCDATETIME(),
  updated_at datetime2(7) NOT NULL CONSTRAINT DF_word_lookup_usage_updated DEFAULT SYSUTCDATETIME(),
  CONSTRAINT PK_word_lookup_usage PRIMARY KEY(user_id,request_id),
  CONSTRAINT CK_word_lookup_usage_state CHECK(state IN('HELD','DISPATCHED','SUCCEEDED','UNKNOWN','RELEASED')),
  CONSTRAINT CK_word_lookup_usage_json CHECK(result_json IS NULL OR ISJSON(result_json)=1)
 );
 CREATE INDEX IX_word_lookup_usage_period ON dbo.word_lookup_usage(user_id,period_key,state);
 CREATE INDEX IX_word_lookup_usage_active ON dbo.word_lookup_usage(state,updated_at) INCLUDE(user_id);
 CREATE INDEX IX_word_lookup_usage_created ON dbo.word_lookup_usage(created_at) INCLUDE(state);
END;
-- Mốc nguồn dữ liệu đầy đủ: tránh giả bộ counter RAM lịch sử bằng 0 trong ngày cutover.
IF OBJECT_ID(N'dbo.word_lookup_tracking',N'U') IS NULL
 CREATE TABLE dbo.word_lookup_tracking(
  id int NOT NULL CONSTRAINT PK_word_lookup_tracking PRIMARY KEY CONSTRAINT CK_word_lookup_tracking_singleton CHECK(id=1),
  complete_from date NOT NULL,
  installed_at datetime2(7) NOT NULL CONSTRAINT DF_word_lookup_tracking_installed DEFAULT SYSUTCDATETIME()
 );
IF NOT EXISTS(SELECT 1 FROM dbo.word_lookup_tracking WHERE id=1)
 INSERT dbo.word_lookup_tracking(id,complete_from) VALUES(1,CONVERT(date,DATEADD(day,1,SYSUTCDATETIME())));
COMMIT TRANSACTION;
-- Xác minh chỉ cấu trúc/mốc coverage và số lượng, không xuất response/ngữ cảnh người dùng.
SELECT name FROM sys.tables WHERE name IN(N'word_lookup_usage',N'word_lookup_tracking');
SELECT complete_from,installed_at FROM dbo.word_lookup_tracking WHERE id=1;
SELECT state,COUNT_BIG(*) AS operation_count FROM dbo.word_lookup_usage GROUP BY state;
GO
USE [tnenglish_listening];
GO
BEGIN TRANSACTION;
-- Ledger không FK tới lịch sử attempt: xóa bản ghi học/ghi âm không hoàn lại lượt đã nhận.
IF OBJECT_ID(N'shadowing.scoring_usage',N'U') IS NULL
BEGIN
 CREATE TABLE shadowing.scoring_usage(
  user_id nvarchar(36) NOT NULL,
  source varchar(10) NOT NULL,
  operation_id varchar(100) NOT NULL,
  created_at datetime2(7) NOT NULL CONSTRAINT DF_scoring_usage_created DEFAULT SYSUTCDATETIME(),
  CONSTRAINT PK_scoring_usage PRIMARY KEY(user_id,source,operation_id),
  CONSTRAINT CK_scoring_usage_source CHECK(source IN('CATALOG','PERSONAL'))
 );
 CREATE INDEX IX_scoring_usage_user_created ON shadowing.scoring_usage(user_id,created_at);
END;
GO
-- Sao chép consumption từ lịch sử còn tồn tại; không thể hồi phục lịch sử đã xóa trước cutover.
-- Phải quiesce cả hai luồng để tránh count/insert tranh chấp với bản app cũ.
INSERT shadowing.scoring_usage(user_id,source,operation_id,created_at)
SELECT a.user_id,'CATALOG',CONVERT(varchar(100),a.id),a.created_at
FROM shadowing.shadowing_attempts a
WHERE NOT EXISTS(SELECT 1 FROM shadowing.scoring_usage u WHERE u.user_id=a.user_id AND u.source='CATALOG' AND u.operation_id=CONVERT(varchar(100),a.id));
-- Chỉ backfill SHADOWING, không tính lượt DICTATION không gọi chấm phát âm.
INSERT shadowing.scoring_usage(user_id,source,operation_id,created_at)
SELECT a.user_id,'PERSONAL',CONVERT(varchar(100),a.id),a.created_at
FROM shadowing.personal_media_attempts a
WHERE a.mode='SHADOWING' AND NOT EXISTS(SELECT 1 FROM shadowing.scoring_usage u WHERE u.user_id=a.user_id AND u.source='PERSONAL' AND u.operation_id=CONVERT(varchar(100),a.id));
COMMIT TRANSACTION;
-- Xác minh backfill không thiếu attempt đang còn trong lịch sử; không xuất nội dung học.
SELECT source,COUNT_BIG(*) AS operation_count FROM shadowing.scoring_usage GROUP BY source;
SELECT COUNT_BIG(*) AS missing_catalog FROM shadowing.shadowing_attempts a WHERE NOT EXISTS(SELECT 1 FROM shadowing.scoring_usage u WHERE u.user_id=a.user_id AND u.source='CATALOG' AND u.operation_id=CONVERT(varchar(100),a.id));
SELECT COUNT_BIG(*) AS missing_personal FROM shadowing.personal_media_attempts a WHERE a.mode='SHADOWING' AND NOT EXISTS(SELECT 1 FROM shadowing.scoring_usage u WHERE u.user_id=a.user_id AND u.source='PERSONAL' AND u.operation_id=CONVERT(varchar(100),a.id));
GO
USE [tnenglish_auth];
GO
BEGIN TRANSACTION;
-- Receipt cùng DB/transaction với users, khóa đơn + khóa user ngăn grant lặp khi mất HTTP response.
IF OBJECT_ID(N'dbo.premium_grant_receipts',N'U') IS NULL
 CREATE TABLE dbo.premium_grant_receipts(
  grant_key varchar(100) NOT NULL CONSTRAINT PK_premium_grant_receipts PRIMARY KEY,
  user_id nvarchar(36) NOT NULL,
  package_type varchar(30) NOT NULL,
  granted_at datetime2(7) NOT NULL,
  expires_at datetime2(7) NOT NULL,
  CONSTRAINT CK_premium_grant_receipts_package CHECK(package_type IN('ONE_MONTH','THREE_MONTHS','ONE_YEAR'))
 );
COMMIT TRANSACTION;
-- Xác minh chỉ số biên nhận; không tự cấp lại/backfill đơn cũ vì không biết transaction Identity đã commit chưa.
SELECT COUNT_BIG(*) AS grant_receipts FROM dbo.premium_grant_receipts;
GO
USE [tnenglish];
GO
BEGIN TRANSACTION;
-- Snapshot điều khoản khi tạo đơn mới; đơn cũ để NULL, không bịa phiên bản đã bán.
IF COL_LENGTH(N'dbo.premium_payments',N'catalog_version') IS NULL
 ALTER TABLE dbo.premium_payments ADD catalog_version varchar(80) NULL;
IF COL_LENGTH(N'dbo.premium_payments',N'entitlement_snapshot') IS NULL
 ALTER TABLE dbo.premium_payments ADD entitlement_snapshot nvarchar(max) NULL;
COMMIT TRANSACTION;
-- Xác minh hai cột mới và số đơn còn chờ cần operator đối soát trước bật webhook.
SELECT name,TYPE_NAME(user_type_id) AS type_name,max_length FROM sys.columns WHERE object_id=OBJECT_ID(N'dbo.premium_payments') AND name IN(N'catalog_version',N'entitlement_snapshot');
SELECT status,COUNT_BIG(*) AS orders FROM dbo.premium_payments GROUP BY status;
GO
/* Gate thủ công: đơn PENDING tồn tại trước cutover nhưng Identity có thể đã grant mà Platform
chưa nhận response phải được đối soát trước retry. Không tự suy luận từ premium_expires_at;
receipt mới chỉ bảo vệ grant sau khi toàn bộ phiên bản mới đã triển khai.
Source mới từ chối tự grant đơn PENDING thiếu catalog_version/entitlement_snapshot;
không tự bổ sung snapshot hoặc đổi status để vượt gate. Operator đối soát từng đơn riêng. */
