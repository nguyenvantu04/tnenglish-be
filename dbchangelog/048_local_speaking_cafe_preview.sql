-- ====================================================================================================
-- 048_local_speaking_cafe_preview.sql
-- Mục đích: Một tình huống A2 local đã được chủ dự án cho phép để xem UI catalog/admin.
-- Chỉ dành cho MyPC_Tu; không tạo phiên, reservation, job báo cáo hoặc gọi provider.
-- Bước UI tương ứng được lưu dưới dạng SQL tùy chọn bên dưới, mặc định KHÔNG chạy lại.
-- ====================================================================================================
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
GO
-- Xác nhận đúng local trước mọi thay đổi dữ liệu; không chạy lên server triển khai.
IF CONVERT(nvarchar(128), SERVERPROPERTY('ServerName')) <> N'MyPC_Tu'
    THROW 51048, N'Chỉ cho phép mẫu preview này trên MyPC_Tu.', 1;
IF DB_ID(N'tnenglish_speaking') IS NULL
    THROW 51049, N'Chưa có database Speaking.', 1;
GO
USE tnenglish_speaking;
GO
BEGIN TRAN;
-- Chèn đúng một bản nháp với ID cố định; chạy lại không ghi đè nội dung admin đã sửa.
IF OBJECT_ID(N'dbo.speaking_scenarios', N'U') IS NULL
    THROW 51050, N'Chưa có bảng speaking_scenarios.', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.speaking_scenarios WHERE id='48ca0000-0000-4000-8000-000000000001')
BEGIN
    INSERT dbo.speaking_scenarios
        (id,slug,status,level,title,summary,learner_role,partner_role,background,opening,
         goals_json,topic_ids_json,published_version,created_at,updated_at)
    VALUES
        ('48ca0000-0000-4000-8000-000000000001',N'local-preview-ordering-at-a-cafe',N'DRAFT',N'A2',
         N'Ordering at a café',N'Practise ordering a drink and a snack politely.',
         N'A customer',N'A café server',N'You are visiting a small café. Order a drink and a snack, ask the price, and say thank you.',
         N'Hello! What would you like to order?',
         N'["Order a drink politely","Ask the price","Thank the café server"]',N'[]',NULL,SYSUTCDATETIME(),SYSUTCDATETIME());
END;
COMMIT TRAN;
GO
-- Xác minh sau khi seed: chỉ một bản nháp, chưa có session hoặc phiên bản xuất bản do script tạo.
SELECT id,slug,status,level,title,summary,published_version
FROM dbo.speaking_scenarios WHERE id='48ca0000-0000-4000-8000-000000000001';
GO
-- Tái hiện thay đổi sẽ thực hiện thủ công trên UI: sửa summary rồi xuất bản phiên bản 1.
-- Mặc định 0 vì browser sẽ gọi đúng API admin (có nhật ký actor thực). Không bật nếu UI đã hoàn tất.
DECLARE @ReplayBrowserActions bit = 0;
IF @ReplayBrowserActions=1
BEGIN
    BEGIN TRAN;
    -- Sửa summary của đúng bản nháp mẫu, không đụng tình huống khác.
    UPDATE dbo.speaking_scenarios
    SET summary=N'Order a drink and a snack, ask the price, and practise polite English.',updated_at=SYSUTCDATETIME()
    WHERE id='48ca0000-0000-4000-8000-000000000001' AND status=N'DRAFT';
    -- Chụp snapshot bất biến giống publish API, không ghi đè version đã có.
    IF NOT EXISTS (SELECT 1 FROM dbo.speaking_scenario_versions WHERE scenario_id='48ca0000-0000-4000-8000-000000000001' AND version_no=1)
    BEGIN
        INSERT dbo.speaking_scenario_versions
            (scenario_id,version_no,level,title,summary,learner_role,partner_role,background,opening,
             goals_json,topic_ids_json,prompt_version,published_at)
        SELECT id,1,level,title,summary,learner_role,partner_role,background,opening,
               goals_json,topic_ids_json,N'speaking-conversation-v1',SYSUTCDATETIME()
        FROM dbo.speaking_scenarios WHERE id='48ca0000-0000-4000-8000-000000000001' AND status=N'DRAFT';
        UPDATE dbo.speaking_scenarios SET status=N'PUBLISHED',published_version=1,updated_at=SYSUTCDATETIME()
        WHERE id='48ca0000-0000-4000-8000-000000000001' AND status=N'DRAFT';
    END;
    COMMIT TRAN;
END;
-- Xác minh có thể chạy lại sau thao tác UI, không tự sửa dữ liệu.
SELECT s.id,s.status,s.summary,s.published_version,v.version_no,v.summary AS published_summary
FROM dbo.speaking_scenarios s LEFT JOIN dbo.speaking_scenario_versions v
  ON v.scenario_id=s.id AND v.version_no=s.published_version
WHERE s.id='48ca0000-0000-4000-8000-000000000001';
GO
-- ROLLBACK: chỉ xóa mẫu nếu chưa từng được dùng cho session; giữ audit admin làm bằng chứng thao tác.
-- USE tnenglish_speaking;
-- SET XACT_ABORT ON;
-- BEGIN TRAN;
-- IF EXISTS (SELECT 1 FROM dbo.speaking_sessions WHERE scenario_id='48ca0000-0000-4000-8000-000000000001')
--     THROW 51051, N'Mẫu đã có session; cần lưu dữ liệu trước khi rollback.', 1;
-- DELETE dbo.speaking_scenario_versions WHERE scenario_id='48ca0000-0000-4000-8000-000000000001';
-- DELETE dbo.speaking_scenarios WHERE id='48ca0000-0000-4000-8000-000000000001' AND slug=N'local-preview-ordering-at-a-cafe';
-- COMMIT TRAN;
-- SELECT id FROM dbo.speaking_scenarios WHERE id='48ca0000-0000-4000-8000-000000000001';
