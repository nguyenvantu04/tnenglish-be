/* 208 - Tiền kiểm CHỈ ĐỌC rollout usage/Premium trên SQL Server local hiện hữu.
Không đổi dữ liệu/schema, không xuất user/order ID, response AI hoặc secret.
Rollback: không cần, chỉ SELECT metadata và số lượng. Không dùng làm bằng chứng
đã thực thi migration199, kiểm chứng concurrency hoặc restore rehearsal. */
:on error exit
SET NOCOUNT ON;
SET XACT_ABORT ON;
USE [master];
GO
-- Khóa đúng SQL Server Windows local; không cho đổi sang instance khác ngoài ý muốn.
IF CONVERT(nvarchar(128),SERVERPROPERTY('ServerName'))<>N'MyPC_Tu'
 THROW 51208,N'Instance không phải SQL Server local được duyệt.',1;
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) AS server_name,
 IS_SRVROLEMEMBER(N'sysadmin') AS operator_sysadmin,
 CONVERT(nvarchar(4000),SERVERPROPERTY('InstanceDefaultBackupPath')) AS backup_directory;
-- Inventory DB và session tổng hợp để đối chiếu target canonical, không đọc connection secret.
SELECT name,state_desc FROM sys.databases WHERE name LIKE N'tnenglish%' ORDER BY name;
SELECT DB_NAME(database_id) AS database_name,COUNT_BIG(*) AS application_sessions
 FROM sys.dm_exec_sessions WHERE is_user_process=1 AND session_id<>@@SPID
 GROUP BY database_id HAVING DB_NAME(database_id) LIKE N'tnenglish%';
GO
USE [tnenglish];
GO
-- Đơn PENDING cũ có thể đã grant ở Identity nhưng mất phản hồi; chỉ đếm, không retry/cấp lại.
SELECT status,COUNT_BIG(*) AS order_count FROM dbo.premium_payments GROUP BY status;
SELECT COUNT_BIG(*) AS pending_orders,
 SUM(CASE WHEN expires_at<SYSUTCDATETIME() THEN 1 ELSE 0 END) AS pending_expired,
 SUM(CASE WHEN paid_at IS NOT NULL THEN 1 ELSE 0 END) AS pending_with_paid_at
 FROM dbo.premium_payments WHERE status='PENDING';
SELECT COL_LENGTH(N'dbo.premium_payments',N'catalog_version') AS catalog_version_length,
 COL_LENGTH(N'dbo.premium_payments',N'entitlement_snapshot') AS snapshot_length;
GO
USE [tnenglish_auth];
GO
-- Kiểm tra tính sẵn sàng schema tài khoản và receipt, không xuất tài khoản/mật khẩu.
SELECT COL_LENGTH(N'dbo.users',N'security_version') AS security_version_length,
 OBJECT_ID(N'dbo.premium_grant_receipts',N'U') AS grant_receipt_object;
GO
USE [tnenglish_listening];
GO
-- Chờ các attempt/job đang chạy trước khi dừng writers để không tạo provider dispatch mơ hồ.
SELECT status,COUNT_BIG(*) AS catalog_attempts FROM shadowing.shadowing_attempts GROUP BY status;
SELECT mode,state,COUNT_BIG(*) AS personal_attempts FROM shadowing.personal_media_attempts GROUP BY mode,state;
SELECT state,COUNT_BIG(*) AS personal_media FROM shadowing.personal_media GROUP BY state;
SELECT OBJECT_ID(N'shadowing.scoring_usage',N'U') AS scoring_ledger_object;
GO
USE [tnenglish_vocabulary];
GO
-- Số job Context Reading có thể chạy khi service khởi động; không gọi provider để kiểm tra.
SELECT status,COUNT_BIG(*) AS context_reading_jobs FROM dbo.vocabulary_context_reading GROUP BY status;
SELECT OBJECT_ID(N'dbo.word_lookup_usage',N'U') AS lookup_ledger_object,
 OBJECT_ID(N'dbo.word_lookup_tracking',N'U') AS lookup_tracking_object;
GO
USE [tnenglish_speaking];
GO
-- Phiên HELD cần drain; không ngắt microphone/session đang dùng chỉ để restart service.
SELECT state,COUNT_BIG(*) AS reservations FROM dbo.speaking_reservations GROUP BY state;
GO
USE [tnenglish_literacy];
GO
-- Kiểm tra hàng đợi Writing và job Reading trước restart toàn service, không xuất nội dung bài.
SELECT state,COUNT_BIG(*) AS writing_evaluations FROM writing.writing_evaluations GROUP BY state;
SELECT state,COUNT_BIG(*) AS reading_explanations FROM reading.reading_ai_explanations GROUP BY state;
-- Không giả định tên bảng cache; inventory cột trạng thái module Reading từ metadata hiện hành.
SELECT t.name AS reading_table,c.name AS status_column FROM sys.tables t
 JOIN sys.schemas s ON s.schema_id=t.schema_id JOIN sys.columns c ON c.object_id=t.object_id
 WHERE s.name=N'reading' AND c.name IN(N'status',N'state');
GO
