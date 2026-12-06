/* 214 - Tăng riêng Premium theo phê duyệt: Speaking 3600 giây, Writing 15,
Reading 90, Context Reading 15, Word Lookup 60 mỗi ngày; không đổi Free/giá/múi giờ.
Chạy SQLCMD sau backup COPY_ONLY/CHECKSUM và VERIFYONLY của tnenglish:
-v ExpectedServer="<instance đã kiểm tra>" BackupVerified="YES".
Không sửa ledger, adjustment, tài khoản, thời hạn hoặc thanh toán. Chính sách được đọc
trực tiếp, không cần restart/writers-stop. Cả năm thay đổi commit nguyên tử.
Rollback: dùng 223_premium_daily_allowances_rollback.sql sau phê duyệt riêng;
rollback không hoàn lượt, không xóa audit. Không chạy rollback tự động. */
:on error exit
SET NOCOUNT ON;
SET XACT_ABORT ON;
USE [tnenglish];
GO
-- Fail closed khi thiếu backup hoặc trỏ nhầm instance/bảng; không tự tạo DB thay thế.
IF N'$(BackupVerified)'<>N'YES' OR N'$(ExpectedServer)'<>CONVERT(nvarchar(128),SERVERPROPERTY('ServerName'))
 THROW 51214,N'Phải xác minh backup và đúng ExpectedServer trước migration214.',1;
IF OBJECT_ID(N'dbo.ai_allowance_policies',N'U') IS NULL OR OBJECT_ID(N'dbo.ai_allowance_audit',N'U') IS NULL
 THROW 51214,N'Thiếu bảng chính sách/audit.',1;
BEGIN TRANSACTION;
-- Danh sách cố định đã duyệt; request_id ổn định giúp chạy lại không tăng revision/audit.
DECLARE @targets TABLE(feature varchar(80) PRIMARY KEY,daily_limit int,request_id uniqueidentifier);
INSERT @targets VALUES
 ('reading.explanation',90,'21400000-0000-4000-8000-000000000001'),
 ('speaking.practice',3600,'21400000-0000-4000-8000-000000000002'),
 ('vocabulary.context-reading',15,'21400000-0000-4000-8000-000000000003'),
 ('vocabulary.word-lookup',60,'21400000-0000-4000-8000-000000000004'),
 ('writing.grading',15,'21400000-0000-4000-8000-000000000005');
-- Dùng cùng khóa transaction với Admin API, theo thứ tự cố định để tránh ghi đè quản trị.
DECLARE @feature varchar(80),@resource nvarchar(255),@r int;
DECLARE policies CURSOR LOCAL FAST_FORWARD FOR SELECT feature FROM @targets ORDER BY feature;
OPEN policies;
FETCH NEXT FROM policies INTO @feature;
WHILE @@FETCH_STATUS=0
BEGIN
 SET @resource=N'ai-allowance:policy:'+@feature+N':PREMIUM';
 EXEC @r=sys.sp_getapplock @Resource=@resource,@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=5000;
 IF @r<0 THROW 51214,N'Không lấy được khóa chính sách Premium.',1;
 FETCH NEXT FROM policies INTO @feature;
END;
CLOSE policies;
DEALLOCATE policies;
-- Chỉ chấp nhận pre-image kế thừa revision0 hoặc kết quả nguyên vẹn do chính migration này tạo.
IF (SELECT COUNT(*) FROM dbo.ai_allowance_policies p WITH(UPDLOCK,HOLDLOCK) JOIN @targets t ON t.feature=p.feature WHERE p.[plan]='PREMIUM')<>5
 THROW 51214,N'Thiếu chính sách Premium; không áp dụng một phần.',1;
IF EXISTS(SELECT 1 FROM @targets t JOIN dbo.ai_allowance_policies p ON p.feature=t.feature AND p.[plan]='PREMIUM'
 LEFT JOIN dbo.ai_allowance_audit a ON a.request_id=t.request_id
 WHERE NOT (p.daily_limit IS NULL AND p.revision=0 AND a.id IS NULL)
 AND NOT EXISTS(SELECT 1 FROM dbo.ai_allowance_audit ok WHERE ok.request_id=t.request_id
 AND p.daily_limit=t.daily_limit AND p.revision=1 AND ok.actor=N'migration:214' AND ok.action='POLICY'
 AND ok.user_id IS NULL AND ok.feature=t.feature AND ok.[plan]='PREMIUM' AND ok.period_key IS NULL
 AND ok.before_value=N'INHERIT' AND ok.after_value=CONVERT(nvarchar(20),t.daily_limit)
 AND ok.reason=N'Owner approved Premium daily allowances: speaking 60 minutes, operations 3x.'))
 THROW 51214,N'Chính sách/audit đã thay đổi; cần đối soát, không ghi đè.',1;
-- Lưu before/after bất biến trước khi cập nhật; Free và usage không nằm trong câu UPDATE.
INSERT dbo.ai_allowance_audit(request_id,actor,action,user_id,feature,[plan],period_key,before_value,after_value,reason)
 SELECT t.request_id,N'migration:214','POLICY',NULL,t.feature,'PREMIUM',NULL,N'INHERIT',CONVERT(nvarchar(20),t.daily_limit),
 N'Owner approved Premium daily allowances: speaking 60 minutes, operations 3x.'
 FROM @targets t JOIN dbo.ai_allowance_policies p ON p.feature=t.feature AND p.[plan]='PREMIUM'
 WHERE p.daily_limit IS NULL AND p.revision=0;
UPDATE p SET daily_limit=t.daily_limit,revision=revision+1,updated_at=SYSUTCDATETIME()
 FROM dbo.ai_allowance_policies p JOIN @targets t ON t.feature=p.feature
 WHERE p.[plan]='PREMIUM' AND p.daily_limit IS NULL AND p.revision=0;
-- Xác minh đầy đủ trước commit; lỗi bất kỳ sẽ rollback toàn bộ transaction.
IF EXISTS(SELECT 1 FROM @targets t LEFT JOIN dbo.ai_allowance_policies p ON p.feature=t.feature AND p.[plan]='PREMIUM'
 WHERE p.feature IS NULL OR p.daily_limit<>t.daily_limit OR p.revision<>1)
 THROW 51214,N'Hạn mức Premium sau migration không khớp.',1;
COMMIT TRANSACTION;
-- Chỉ xuất cấu hình sản phẩm, không xuất thông tin người dùng.
SELECT feature,[plan],daily_limit,revision FROM dbo.ai_allowance_policies ORDER BY feature,[plan];
GO
