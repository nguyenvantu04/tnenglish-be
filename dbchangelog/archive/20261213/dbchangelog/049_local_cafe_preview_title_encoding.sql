-- 049: Sua ten mau local do sqlcmd doc UTF-8 bang code page Windows khi chay 048.
-- Dung bieu thuc Unicode de khong phu thuoc encoding cua console; khong sua file da ap dung.
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
IF CONVERT(nvarchar(128), SERVERPROPERTY('ServerName')) <> N'MyPC_Tu'
    THROW 51052, N'Chi cho phep tren MyPC_Tu.', 1;
GO
USE tnenglish_speaking;
GO
BEGIN TRAN;
-- Chi sua dung mau DRAFT chua xuat ban; giu nguyen moi tinh huong khac.
UPDATE dbo.speaking_scenarios SET title=N'Ordering at a caf'+NCHAR(233),updated_at=SYSUTCDATETIME()
WHERE id='48ca0000-0000-4000-8000-000000000001' AND status=N'DRAFT' AND published_version IS NULL;
COMMIT TRAN;
GO
-- Xac minh ky tu cuoi la e co dau sac Unicode U+00E9 (233).
SELECT id,title,UNICODE(RIGHT(title,1)) AS final_character FROM dbo.speaking_scenarios
WHERE id='48ca0000-0000-4000-8000-000000000001';
GO
-- ROLLBACK: Khong khoi phuc chuoi mojibake; neu can bo mau, chay rollback day du cua 048.
-- Neu chi can ten ASCII de tuong thich he thong cu, dung khoi sau khi mau van la DRAFT:
-- BEGIN TRAN;
-- UPDATE dbo.speaking_scenarios SET title=N'Ordering at a cafe',updated_at=SYSUTCDATETIME()
-- WHERE id='48ca0000-0000-4000-8000-000000000001' AND status=N'DRAFT';
-- COMMIT TRAN;
