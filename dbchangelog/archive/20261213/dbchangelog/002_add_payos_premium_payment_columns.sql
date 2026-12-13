-- ====================================================================================================
-- DATABASE CHANGELOG: 002_add_payos_premium_payment_columns.sql
-- Dự án: TnEnglish (English Learning Platform)
-- Database: Microsoft SQL Server (tnenglish)
-- Mục đích: Bổ sung các cột tích hợp cổng thanh toán PayOS và quản lý thời hạn gói Premium.
-- Bối cảnh: Bảng premium_payments được khởi tạo trước đợt nâng cấp PayOS nên thiếu order_code
--          và các trường metadata của provider (provider_payment_link_id, provider_status,...).
-- Ngày thực hiện: 2026-10-17
-- ====================================================================================================

USE tnenglish;
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 1: KIỂM TRA BẢNG TỒN TẠI
-- ----------------------------------------------------------------------------------------------------
IF OBJECT_ID('dbo.premium_payments', 'U') IS NULL
BEGIN
    PRINT N'[LỖI] Bảng dbo.premium_payments không tồn tại. Vui lòng chạy ứng dụng để Hibernate sinh bảng trước.';
    RETURN;
END
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 2: BỔ SUNG CỘT QUẢN LÝ THỜI HẠN GÓI PREMIUM CHO BẢNG USERS
-- Cho phép lưu trữ thời điểm bắt đầu và thời điểm hết hạn của gói Premium cho từng người dùng.
-- ----------------------------------------------------------------------------------------------------
IF COL_LENGTH('dbo.users', 'premium_started_at') IS NULL
BEGIN
    PRINT N'[THÊM CỘT] Thêm cột premium_started_at vào bảng dbo.users';
    ALTER TABLE dbo.users ADD premium_started_at DATETIME2 NULL;
END
GO

IF COL_LENGTH('dbo.users', 'premium_expires_at') IS NULL
BEGIN
    PRINT N'[THÊM CỘT] Thêm cột premium_expires_at vào bảng dbo.users';
    ALTER TABLE dbo.users ADD premium_expires_at DATETIME2 NULL;
END
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 3: BỔ SUNG CỘT ORDER_CODE (MÃ ĐƠN HÀNG DUY NHẤT CỦA PAYOS)
-- Thêm dạng NULL trước để có thể điền dữ liệu (backfill) cho các bản ghi cũ mà không lỗi ràng buộc.
-- ----------------------------------------------------------------------------------------------------
IF COL_LENGTH('dbo.premium_payments', 'order_code') IS NULL
BEGIN
    PRINT N'[THÊM CỘT] Thêm cột order_code (BIGINT) vào bảng dbo.premium_payments';
    ALTER TABLE dbo.premium_payments ADD order_code BIGINT NULL;
END
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 4: BACKFILL DỮ LIỆU ORDER_CODE CHO CÁC BẢN GHI ĐÃ TỒN TẠI
-- Tạo mã order_code đơn điệu tăng dựa trên epoch timestamp và số thứ tự dòng để đảm bảo tính duy nhất.
-- ----------------------------------------------------------------------------------------------------
;WITH numbered AS (
    SELECT
        id,
        ROW_NUMBER() OVER (ORDER BY created_at, id) AS rn
    FROM dbo.premium_payments
    WHERE order_code IS NULL
)
UPDATE payment
SET order_code = DATEDIFF_BIG(SECOND, '1970-01-01', SYSUTCDATETIME()) * 100000 + numbered.rn
FROM dbo.premium_payments payment
JOIN numbered ON numbered.id = payment.id;
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 5: ĐẶT RÀNG BUỘC NOT NULL CHO CỘT ORDER_CODE SAU KHI ĐÃ ĐIỀN DỮ LIỆU
-- ----------------------------------------------------------------------------------------------------
IF EXISTS (
    SELECT 1
    FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = 'dbo'
      AND TABLE_NAME = 'premium_payments'
      AND COLUMN_NAME = 'order_code'
      AND IS_NULLABLE = 'YES'
)
BEGIN
    PRINT N'[CẬP NHẬT RÀNG BUỘC] Đổi cột order_code sang NOT NULL';
    ALTER TABLE dbo.premium_payments ALTER COLUMN order_code BIGINT NOT NULL;
END
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 6: BỔ SUNG CÁC CỘT THÔNG TIN METADATA PHỤC VỤ WEBHOOK VÀ TRA CỨU PAYOS
-- ----------------------------------------------------------------------------------------------------
IF COL_LENGTH('dbo.premium_payments', 'provider') IS NULL
    ALTER TABLE dbo.premium_payments ADD provider NVARCHAR(30) NULL;
GO

IF COL_LENGTH('dbo.premium_payments', 'provider_payment_link_id') IS NULL
    ALTER TABLE dbo.premium_payments ADD provider_payment_link_id NVARCHAR(100) NULL;
GO

IF COL_LENGTH('dbo.premium_payments', 'provider_reference') IS NULL
    ALTER TABLE dbo.premium_payments ADD provider_reference NVARCHAR(100) NULL;
GO

IF COL_LENGTH('dbo.premium_payments', 'provider_status') IS NULL
    ALTER TABLE dbo.premium_payments ADD provider_status NVARCHAR(30) NULL;
GO

IF COL_LENGTH('dbo.premium_payments', 'provider_code') IS NULL
    ALTER TABLE dbo.premium_payments ADD provider_code NVARCHAR(20) NULL;
GO

IF COL_LENGTH('dbo.premium_payments', 'provider_description') IS NULL
    ALTER TABLE dbo.premium_payments ADD provider_description NVARCHAR(255) NULL;
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 7: TẠO RÀNG BUỘC UNIQUE VÀ INDEX CHO ORDER_CODE ĐỂ TĂNG TỐC TRA CỨU WEBHOOK
-- ----------------------------------------------------------------------------------------------------
IF NOT EXISTS (
    SELECT 1
    FROM sys.key_constraints
    WHERE name = 'uk_premium_payments_order_code'
      AND parent_object_id = OBJECT_ID('dbo.premium_payments')
)
BEGIN
    PRINT N'[TẠO CONSTRAINT] Tạo unique constraint uk_premium_payments_order_code';
    ALTER TABLE dbo.premium_payments
    ADD CONSTRAINT uk_premium_payments_order_code UNIQUE (order_code);
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'idx_premium_payments_order_code'
      AND object_id = OBJECT_ID('dbo.premium_payments')
)
BEGIN
    PRINT N'[TẠO INDEX] Tạo chỉ mục idx_premium_payments_order_code';
    CREATE INDEX idx_premium_payments_order_code
    ON dbo.premium_payments(order_code);
END
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 8: XÁC MINH CẤU TRÚC VÀ TÍNH TOÀN VẸN
-- ----------------------------------------------------------------------------------------------------
PRINT N'[THÔNG BÁO] Kiểm tra các cột đã thêm thành công:';
SELECT
    COLUMN_NAME,
    DATA_TYPE,
    CHARACTER_MAXIMUM_LENGTH,
    IS_NULLABLE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'dbo'
  AND TABLE_NAME = 'premium_payments'
  AND COLUMN_NAME IN (
      'order_code',
      'provider',
      'provider_payment_link_id',
      'provider_reference',
      'provider_status',
      'provider_code',
      'provider_description'
  )
ORDER BY COLUMN_NAME;
GO
