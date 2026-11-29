-- 119: Ảnh bìa riêng tư cho thư viện cá nhân; không thay transcript/version/tiến độ.
SET XACT_ABORT ON;
BEGIN TRAN;
-- Chỉ bổ sung metadata khi bảng cá nhân đã tồn tại; đường dẫn là tên file JPEG nội bộ, không URL tùy ý.
IF OBJECT_ID(N'dbo.personal_media', N'U') IS NULL
    THROW 50001, N'Cần áp dụng 112_personal_media_library.sql trước.', 1;
IF COL_LENGTH(N'dbo.personal_media', N'cover_name') IS NULL
    ALTER TABLE dbo.personal_media ADD cover_name VARCHAR(64) NULL;
-- Cờ ngăn tự tải thumbnail/lấy khung hình lặp vô hạn khi nguồn không có ảnh; ảnh riêng không bị job ghi đè.
IF COL_LENGTH(N'dbo.personal_media', N'cover_auto_attempted') IS NULL
    ALTER TABLE dbo.personal_media ADD cover_auto_attempted BIT NOT NULL
        CONSTRAINT DF_personal_media_cover_auto_attempted DEFAULT (0) WITH VALUES;
COMMIT TRAN;
-- Xác minh hai cột mới và số nội dung còn cần lấy bìa tự động (không xuất thông tin chủ sở hữu).
SELECT name, TYPE_NAME(user_type_id) AS data_type, max_length, is_nullable
FROM sys.columns WHERE object_id=OBJECT_ID(N'dbo.personal_media')
    AND name IN ('cover_name','cover_auto_attempted');
GO
SELECT source_kind, COUNT_BIG(*) AS pending_auto_covers FROM dbo.personal_media
WHERE state IN ('READY','REVIEW') AND cover_name IS NULL AND cover_auto_attempted=0
GROUP BY source_kind;
GO
-- Rollback (chỉ chạy khi đã trả code về phiên bản không dùng ảnh bìa):
-- 1. Dừng worker/API cá nhân, sao lưu personal_media cùng private-media/personal.
-- 2. File cover-*.jpg chỉ là ảnh bìa; không xóa source/audio/transcript. Có thể giữ nguyên để phục hồi.
-- 3. Bỏ comment khối dưới để xóa metadata. Không tự thực thi rollback trong script nâng cấp.
-- BEGIN TRAN;
-- IF OBJECT_ID(N'dbo.DF_personal_media_cover_auto_attempted', N'D') IS NOT NULL
--     ALTER TABLE dbo.personal_media DROP CONSTRAINT DF_personal_media_cover_auto_attempted;
-- IF COL_LENGTH(N'dbo.personal_media', N'cover_auto_attempted') IS NOT NULL
--     ALTER TABLE dbo.personal_media DROP COLUMN cover_auto_attempted;
-- IF COL_LENGTH(N'dbo.personal_media', N'cover_name') IS NOT NULL
--     ALTER TABLE dbo.personal_media DROP COLUMN cover_name;
-- COMMIT TRAN;
