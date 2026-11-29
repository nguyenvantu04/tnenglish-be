/*
  114 — Tách tên hiển thị khỏi định danh JWT và lưu trạng thái chào mừng.
  Không đổi users.user_name, email hoặc token hiện có. Chạy trước auth-service mới.
  Tài khoản cũ được xem là đã qua lời chào; chỉ tài khoản mới được hỏi tên.
*/
SET XACT_ABORT ON;
BEGIN TRY
    BEGIN TRAN;
    /* Dừng nếu sai database hoặc bảng users chưa được tạo; không tự tạo bảng identity. */
    IF OBJECT_ID(N'dbo.users', N'U') IS NULL
        THROW 50114, N'Không tìm thấy dbo.users; kiểm tra database trước khi chạy.', 1;

    /* Unicode 60 đơn vị UTF-16 chứa tối đa 30 codepoint; NULL nghĩa chưa đặt tên. */
    IF COL_LENGTH(N'dbo.users', N'display_name') IS NULL
    BEGIN
        ALTER TABLE dbo.users ADD display_name NVARCHAR(60) NULL;
        /* Chỉ giữ tên cũ ngắn, không giống email; không sao chép email sang tên công khai.
           Dynamic SQL tránh compile tham chiếu cột vừa tạo trong cùng batch. */
        EXEC sys.sp_executesql N'
            UPDATE dbo.users
            SET display_name = LTRIM(RTRIM(user_name))
            WHERE LEN(LTRIM(RTRIM(user_name))) BETWEEN 2 AND 30
              AND user_name NOT LIKE ''%@%''
              AND user_name NOT LIKE ''%<%'' AND user_name NOT LIKE ''%>%'';';
    END;

    /* WITH VALUES chỉ hoàn tất cho tài khoản có sẵn, tránh bật modal hàng loạt. */
    IF COL_LENGTH(N'dbo.users', N'welcome_completed') IS NULL
    BEGIN
        ALTER TABLE dbo.users ADD welcome_completed BIT NOT NULL
            CONSTRAINT DF_users_welcome_completed DEFAULT (1) WITH VALUES;
        /* Sau backfill, tài khoản mới mặc định chưa hoàn tất, kể cả tạo ngoài ORM. */
        ALTER TABLE dbo.users DROP CONSTRAINT DF_users_welcome_completed;
        ALTER TABLE dbo.users ADD CONSTRAINT DF_users_welcome_completed
            DEFAULT (0) FOR welcome_completed;
    END;
    COMMIT TRAN;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    THROW;
END CATCH;

/* Xác minh cấu trúc và tổng hợp trạng thái, không xuất email/tên cá nhân. */
SELECT c.name, TYPE_NAME(c.user_type_id) AS data_type, c.max_length, c.is_nullable,
       dc.definition AS default_definition
FROM sys.columns c
LEFT JOIN sys.default_constraints dc ON dc.object_id = c.default_object_id
WHERE c.object_id = OBJECT_ID(N'dbo.users')
  AND c.name IN (N'display_name', N'welcome_completed');
EXEC sys.sp_executesql N'SELECT welcome_completed, COUNT_BIG(*) AS account_count
    FROM dbo.users GROUP BY welcome_completed;';

/*
  ROLLBACK — BREAKING với auth-service mới: hạ backend/frontend về phiên bản cũ trước.
  Sao lưu hai cột mới bằng quy trình backup được duyệt trước khi xóa nếu đã có người dùng đặt tên.
  Không khôi phục tên hiển thị vào user_name vì sẽ làm sai JWT subject.
  Chỉ chạy khối dưới sau khi đã duyệt mất dữ liệu tên/trạng thái chào mừng:

  SET XACT_ABORT ON;
  BEGIN TRAN;
  IF OBJECT_ID(N'dbo.DF_users_welcome_completed', N'D') IS NOT NULL
      ALTER TABLE dbo.users DROP CONSTRAINT DF_users_welcome_completed;
  IF COL_LENGTH(N'dbo.users', N'welcome_completed') IS NOT NULL
      ALTER TABLE dbo.users DROP COLUMN welcome_completed;
  IF COL_LENGTH(N'dbo.users', N'display_name') IS NOT NULL
      ALTER TABLE dbo.users DROP COLUMN display_name;
  COMMIT TRAN;
  SELECT name FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.users')
      AND name IN (N'display_name', N'welcome_completed');
*/
