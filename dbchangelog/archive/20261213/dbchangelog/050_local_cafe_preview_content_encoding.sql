-- 050: Sửa các trường còn lại của mẫu do lần chạy 048 dùng code page Windows.
-- Không sửa migration đã áp dụng; biểu thức NCHAR đảm bảo Unicode độc lập console.
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
IF CONVERT(nvarchar(128), SERVERPROPERTY('ServerName')) <> N'MyPC_Tu'
    THROW 51053, N'Chỉ cho phép trên MyPC_Tu.', 1;
GO
USE tnenglish_speaking;
GO
BEGIN TRAN;
-- Chỉ sửa bản nháp mẫu, trước khi publish UI; không đổi summary đã được admin sửa.
UPDATE dbo.speaking_scenarios SET
 partner_role=N'A caf'+NCHAR(233)+N' server',
 background=N'You are visiting a small caf'+NCHAR(233)+N'. Order a drink and a snack, ask the price, and say thank you.',
 goals_json=N'["Order a drink politely","Ask the price","Thank the caf'+NCHAR(233)+N' server"]',
 updated_at=SYSUTCDATETIME()
WHERE id='48ca0000-0000-4000-8000-000000000001' AND status=N'DRAFT' AND published_version IS NULL;
COMMIT TRAN;
GO
-- Xác minh không còn chuỗi mojibake ở các trường vừa sửa và summary UI được giữ nguyên.
SELECT id,status,summary,partner_role,background,goals_json FROM dbo.speaking_scenarios
WHERE id='48ca0000-0000-4000-8000-000000000001';
GO
-- ROLLBACK: Không tái tạo dữ liệu lỗi mã hóa. Dùng rollback đầy đủ của 048 để gỡ mẫu.
-- Nếu cần quay về nội dung ASCII trước publish, dùng khối sau:
-- BEGIN TRAN;
-- UPDATE dbo.speaking_scenarios SET partner_role=N'A cafe server',
-- background=N'You are visiting a small cafe. Order a drink and a snack, ask the price, and say thank you.',
-- goals_json=N'["Order a drink politely","Ask the price","Thank the cafe server"]',updated_at=SYSUTCDATETIME()
-- WHERE id='48ca0000-0000-4000-8000-000000000001' AND status=N'DRAFT';
-- COMMIT TRAN;
