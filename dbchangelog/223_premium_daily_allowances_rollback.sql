/* 223 - Rollback CÓ PHÊ DUYỆT RIÊNG cho migration214.
Chỉ đưa năm Premium về INHERIT nếu revision vẫn1 và đúng audit214.
Không hoàn/xóa usage, không sửa Free/bonus/payment/expiry. Giữ cả audit cũ và rollback.
SQLCMD: ExpectedServer, RollbackApproved=YES; backup trước khi chạy.
Không chạy tự động khi kiểm thử/deploy. Roll-forward: tạo migration mới được duyệt;
214 cố tình từ chối replay sau rollback/admin edit để không ghi đè thay đổi sau phát hành. */
:on error exit
SET NOCOUNT ON;
SET XACT_ABORT ON;
USE [tnenglish];
GO
-- Chặn trỏ nhầm instance hoặc rollback chưa được chủ dự án phê duyệt.
IF N'$(RollbackApproved)'<>N'YES' OR N'$(ExpectedServer)'<>CONVERT(nvarchar(128),SERVERPROPERTY('ServerName'))
 THROW 51223,N'Rollback chưa được duyệt hoặc sai instance.',1;
BEGIN TRANSACTION;
-- Bản đồ chính sách và ID audit rollback ổn định để bảo vệ lịch sử.
DECLARE @t TABLE(feature varchar(80),daily_limit int,request_id uniqueidentifier);
INSERT @t VALUES('reading.explanation',90,'22300000-0000-4000-8000-000000000001'),
 ('speaking.practice',3600,'22300000-0000-4000-8000-000000000002'),
 ('vocabulary.context-reading',15,'22300000-0000-4000-8000-000000000003'),
 ('vocabulary.word-lookup',60,'22300000-0000-4000-8000-000000000004'),
 ('writing.grading',15,'22300000-0000-4000-8000-000000000005');
-- Cùng namespace khóa với Admin API/migration214, không đè thao tác quản trị đang diễn ra.
DECLARE @f varchar(80),@resource nvarchar(255),@r int;
DECLARE policies CURSOR LOCAL FAST_FORWARD FOR SELECT feature FROM @t ORDER BY feature;
OPEN policies;
FETCH NEXT FROM policies INTO @f;
WHILE @@FETCH_STATUS=0
BEGIN
 SET @resource=N'ai-allowance:policy:'+@f+N':PREMIUM';
 EXEC @r=sys.sp_getapplock @Resource=@resource,@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=5000;
 IF @r<0 THROW 51223,N'Không lấy được khóa rollback.',1;
 FETCH NEXT FROM policies INTO @f;
END;
CLOSE policies;
DEALLOCATE policies;
-- Pre-image phải nguyên vẹn; rollback lần hai hoặc sau admin edit bị từ chối.
IF (SELECT COUNT(*) FROM dbo.ai_allowance_policies p WITH(UPDLOCK,HOLDLOCK) JOIN @t t ON t.feature=p.feature
 WHERE p.[plan]='PREMIUM' AND p.daily_limit=t.daily_limit AND p.revision=1)<>5
 OR (SELECT COUNT(*) FROM dbo.ai_allowance_audit WHERE actor=N'migration:214' AND action='POLICY' AND [plan]='PREMIUM')<>5
 THROW 51223,N'Chính sách đã thay đổi; không rollback đè.',1;
-- Ghi audit rollback và chỉ đổi năm dòng Premium.
INSERT dbo.ai_allowance_audit(request_id,actor,action,feature,[plan],before_value,after_value,reason)
 SELECT request_id,N'migration:223','POLICY',feature,'PREMIUM',CONVERT(nvarchar(20),daily_limit),N'INHERIT',N'Owner approved rollback of migration214.' FROM @t;
UPDATE p SET daily_limit=NULL,revision=revision+1,updated_at=SYSUTCDATETIME()
 FROM dbo.ai_allowance_policies p JOIN @t t ON p.feature=t.feature WHERE p.[plan]='PREMIUM';
COMMIT TRANSACTION;
-- Xác minh cấu hình sau rollback; không xuất thông tin người dùng.
SELECT feature,[plan],daily_limit,revision FROM dbo.ai_allowance_policies ORDER BY feature,[plan];
GO
