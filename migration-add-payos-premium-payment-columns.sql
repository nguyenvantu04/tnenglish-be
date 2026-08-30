-- Migration script to add PayOS columns for Premium payments
-- Root cause fixed: existing SQL Server table premium_payments was created before PayOS refactor
-- and does not have order_code / provider_* columns required by the current entity.
--
-- Run this script manually in SQL Server Management Studio or Azure Data Studio
-- against the same database used by DB_URL. Change USE database name if needed.

USE tnenglish;
GO

IF OBJECT_ID('dbo.premium_payments', 'U') IS NULL
BEGIN
    PRINT 'Table dbo.premium_payments does not exist. Let Hibernate create it or create the table first.';
    RETURN;
END
GO

-- 1. Ensure user Premium entitlement columns exist.
IF COL_LENGTH('dbo.users', 'premium_started_at') IS NULL
    ALTER TABLE dbo.users ADD premium_started_at DATETIME2 NULL;
GO

IF COL_LENGTH('dbo.users', 'premium_expires_at') IS NULL
    ALTER TABLE dbo.users ADD premium_expires_at DATETIME2 NULL;
GO

-- 2. Inspect current schema before migration
SELECT
    COLUMN_NAME,
    DATA_TYPE,
    CHARACTER_MAXIMUM_LENGTH,
    IS_NULLABLE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'dbo'
  AND TABLE_NAME = 'premium_payments'
ORDER BY ORDINAL_POSITION;
GO

-- 3. Add PayOS order_code as nullable first so existing rows can be backfilled safely.
IF COL_LENGTH('dbo.premium_payments', 'order_code') IS NULL
BEGIN
    ALTER TABLE dbo.premium_payments ADD order_code BIGINT NULL;
END
GO

-- 4. Backfill existing rows with unique deterministic values.
-- Existing paid VNPay rows stay valid; order_code only becomes a unique technical key for PayOS lookup.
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

-- 5. Enforce NOT NULL after backfill.
IF EXISTS (
    SELECT 1
    FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = 'dbo'
      AND TABLE_NAME = 'premium_payments'
      AND COLUMN_NAME = 'order_code'
      AND IS_NULLABLE = 'YES'
)
BEGIN
    ALTER TABLE dbo.premium_payments ALTER COLUMN order_code BIGINT NOT NULL;
END
GO

-- 6. Add provider metadata columns used by PayOS webhook/checkout flow.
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

-- 7. Add unique constraint/indexes if missing.
IF NOT EXISTS (
    SELECT 1
    FROM sys.key_constraints
    WHERE name = 'uk_premium_payments_order_code'
      AND parent_object_id = OBJECT_ID('dbo.premium_payments')
)
BEGIN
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
    CREATE INDEX idx_premium_payments_order_code
    ON dbo.premium_payments(order_code);
END
GO

-- 8. Verify final schema and uniqueness.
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

SELECT order_code, COUNT(*) AS count_rows
FROM dbo.premium_payments
GROUP BY order_code
HAVING COUNT(*) > 1;
GO
