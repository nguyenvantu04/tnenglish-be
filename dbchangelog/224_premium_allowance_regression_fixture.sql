/* 224 - Dữ liệu TEST tổng hợp chỉ cho SQL Server dùng một lần tên premium-policy-test.
KHÔNG chạy trên DB phục vụ. Không tài khoản/provider thật. Dùng để kiểm thử guard/rollback214.
SQLCMD: Scenario=seed|bonus|block|cap|clear|exhaust|conflict|restore|rollback-verify.
Rollback: xóa đúng container test dùng một lần;
không xóa DB/volume production. Mọi UPDATE nằm trong transaction và có guard instance. */
:on error exit
SET NOCOUNT ON;
SET XACT_ABORT ON;
USE [tnenglish];
GO
-- Guard cứng theo hostname của container test, không chấp nhận instance đang phục vụ.
IF CONVERT(nvarchar(128),SERVERPROPERTY('ServerName'))<>N'premium-policy-test'
 THROW 51224,N'Chỉ cho phép SQL disposable premium-policy-test.',1;
BEGIN TRANSACTION;
-- Lượt đọc tổng hợp thuộc UUID giả, không tạo tài khoản hay gọi provider.
IF N'$(Scenario)'=N'seed'
 INSERT tnenglish_literacy.reading.reading_ai_usage(id,user_id,created_at)
 VALUES(NEWID(),N'00000000-0000-4000-8000-000000000214',SYSUTCDATETIME());
-- Ngoại lệ cùng kỳ UTC để kiểm chứng bonus/block/cap không thay đổi khi nâng/hạ gói.
ELSE IF N'$(Scenario)'=N'bonus'
 INSERT dbo.ai_allowance_adjustments(user_id,feature,period_key,bonus,blocked,revision)
 VALUES(N'00000000-0000-4000-8000-000000000214','reading.explanation',CONVERT(date,SYSUTCDATETIME()),3,0,1);
ELSE IF N'$(Scenario)'=N'block'
 UPDATE dbo.ai_allowance_adjustments SET blocked=1 WHERE user_id=N'00000000-0000-4000-8000-000000000214';
ELSE IF N'$(Scenario)'=N'cap'
 UPDATE dbo.ai_allowance_adjustments SET blocked=0,bonus=1000000 WHERE user_id=N'00000000-0000-4000-8000-000000000214';
ELSE IF N'$(Scenario)'=N'clear'
 UPDATE dbo.ai_allowance_adjustments SET bonus=0 WHERE user_id=N'00000000-0000-4000-8000-000000000214';
-- Tổng35 lượt >Free30 nhưng <Premium90, xác minh hạ gói không xóa usage.
ELSE IF N'$(Scenario)'=N'exhaust'
BEGIN
 DECLARE @i int=1;
 WHILE @i<35
 BEGIN
  INSERT tnenglish_literacy.reading.reading_ai_usage(id,user_id,created_at)
  VALUES(NEWID(),N'00000000-0000-4000-8000-000000000214',SYSUTCDATETIME());
  SET @i=@i+1;
 END;
END
-- Giả lập admin thay chính sách sau migration;214 phải từ chối không áp dụng từng phần.
ELSE IF N'$(Scenario)'=N'conflict'
 UPDATE dbo.ai_allowance_policies SET daily_limit=12,revision=2 WHERE feature='writing.grading' AND [plan]='PREMIUM';
-- Khôi phục đúng fixture sau kiểm thử xung đột để kiểm tra rollback223.
ELSE IF N'$(Scenario)'=N'restore'
 UPDATE dbo.ai_allowance_policies SET daily_limit=15,revision=1 WHERE feature='writing.grading' AND [plan]='PREMIUM';
-- Chỉ đọc kết quả rollback, usage/Free phải còn nguyên trong DB test.
ELSE IF N'$(Scenario)'=N'rollback-verify'
BEGIN
 IF (SELECT COUNT(*) FROM dbo.ai_allowance_policies WHERE [plan]='PREMIUM' AND daily_limit IS NULL AND revision=2)<>5
  THROW 51224,N'Rollback Premium sai.',1;
 IF (SELECT COUNT(*) FROM dbo.ai_allowance_policies WHERE [plan]='FREE' AND daily_limit IS NULL AND revision=0)<>5
  THROW 51224,N'Free bị sửa.',1;
 IF (SELECT COUNT(*) FROM dbo.ai_allowance_audit WHERE actor IN(N'migration:214',N'migration:223'))<>10
  THROW 51224,N'Audit không đủ hoặc bị lặp.',1;
 IF (SELECT COUNT(*) FROM tnenglish_literacy.reading.reading_ai_usage WHERE user_id=N'00000000-0000-4000-8000-000000000214')<>35
  THROW 51224,N'Usage test bị xóa khi đổi chính sách.',1;
 SELECT N'ROLLBACK_FREE_AUDIT_USAGE_PRESERVED' AS result;
END
ELSE THROW 51224,N'Scenario test không hợp lệ.',1;
COMMIT TRANSACTION;
GO
