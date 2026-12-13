/* =====================================================================================
   FILE     : 030_fix_user_daily_activities_user_id_length.sql
   MỤC ĐÍCH : Đồng bộ dbo.user_daily_activities.user_id từ NVARCHAR(255) về NVARCHAR(36)
              theo entity UserDailyActivity và tạo lại unique constraint uk_user_day.

   NGUYÊN NHÂN:
     - Hibernate ddl-auto=update cố ALTER COLUMN user_id NVARCHAR(36).
     - SQL Server từ chối vì unique constraint uk_user_day phụ thuộc user_id.

   TÁC ĐỘNG:
     - BREAKING nếu có user_id dài hơn 36 ký tự: script sẽ DỪNG, không cắt dữ liệu.
     - Không đổi dữ liệu hợp lệ; chỉ thu nhỏ metadata cột và tạo lại constraint.
     - Transaction + XACT_ABORT đảm bảo lỗi sẽ rollback toàn bộ.
   ===================================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;

IF DB_NAME() <> N'tnenglish'
    THROW 51030, N'Sai database: script 030 chỉ được chạy trên tnenglish.', 1;

IF OBJECT_ID(N'dbo.user_daily_activities', N'U') IS NULL
    THROW 51031, N'Không tìm thấy bảng dbo.user_daily_activities.', 1;

-- Không cho phép thu nhỏ cột nếu dữ liệu hiện tại vượt giới hạn UUID 36 ký tự.
IF EXISTS (SELECT 1 FROM dbo.user_daily_activities WHERE LEN(user_id) > 36)
    THROW 51032, N'Có user_id dài hơn 36 ký tự; cần làm sạch dữ liệu trước khi migration.', 1;

-- Xác minh không có dữ liệu trùng trước khi tạo lại unique constraint.
IF EXISTS (
    SELECT 1
    FROM dbo.user_daily_activities
    GROUP BY user_id, activity_date
    HAVING COUNT_BIG(*) > 1
)
    THROW 51033, N'Có bản ghi trùng (user_id, activity_date); không thể tạo lại uk_user_day.', 1;

BEGIN TRAN;

-- Drop đúng unique constraint đang phụ thuộc cột user_id.
IF EXISTS (
    SELECT 1
    FROM sys.key_constraints
    WHERE parent_object_id = OBJECT_ID(N'dbo.user_daily_activities')
      AND name = N'uk_user_day'
      AND type = N'UQ'
)
    ALTER TABLE dbo.user_daily_activities DROP CONSTRAINT uk_user_day;

-- Chỉ ALTER khi metadata chưa đúng NVARCHAR(36) NOT NULL (max_length=72 byte).
IF EXISTS (
    SELECT 1
    FROM sys.columns c
    JOIN sys.types t ON t.user_type_id = c.user_type_id
    WHERE c.object_id = OBJECT_ID(N'dbo.user_daily_activities')
      AND c.name = N'user_id'
      AND (t.name <> N'nvarchar' OR c.max_length <> 72 OR c.is_nullable <> 0)
)
    ALTER TABLE dbo.user_daily_activities ALTER COLUMN user_id NVARCHAR(36) NOT NULL;

-- Tạo lại invariant một user chỉ có một row mỗi ngày.
IF NOT EXISTS (
    SELECT 1
    FROM sys.key_constraints
    WHERE parent_object_id = OBJECT_ID(N'dbo.user_daily_activities')
      AND name = N'uk_user_day'
      AND type = N'UQ'
)
    ALTER TABLE dbo.user_daily_activities
        ADD CONSTRAINT uk_user_day UNIQUE (user_id, activity_date);

COMMIT TRAN;

/* -------------------------------- VERIFICATION -------------------------------- */
SELECT c.name AS column_name,
       t.name AS data_type,
       c.max_length,
       c.is_nullable
FROM sys.columns c
JOIN sys.types t ON t.user_type_id = c.user_type_id
WHERE c.object_id = OBJECT_ID(N'dbo.user_daily_activities')
  AND c.name = N'user_id';

SELECT kc.name AS constraint_name,
       kc.type_desc
FROM sys.key_constraints kc
WHERE kc.parent_object_id = OBJECT_ID(N'dbo.user_daily_activities')
  AND kc.name = N'uk_user_day';

/* =====================================================================================
   ROLLBACK (chỉ dùng khi cần khôi phục metadata cũ NVARCHAR(255)):

   SET XACT_ABORT ON;
   BEGIN TRAN;
     IF EXISTS (SELECT 1 FROM sys.key_constraints
                WHERE parent_object_id=OBJECT_ID(N'dbo.user_daily_activities')
                  AND name=N'uk_user_day')
       ALTER TABLE dbo.user_daily_activities DROP CONSTRAINT uk_user_day;

     ALTER TABLE dbo.user_daily_activities ALTER COLUMN user_id NVARCHAR(255) NOT NULL;

     ALTER TABLE dbo.user_daily_activities
       ADD CONSTRAINT uk_user_day UNIQUE (user_id, activity_date);
   COMMIT TRAN;
   ===================================================================================== */
