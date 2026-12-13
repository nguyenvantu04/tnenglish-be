-- ====================================================================================================
-- DATABASE CHANGELOG: 011_extract_auth_service.sql
-- Dự án: TnEnglish (English Learning Platform)
-- Database: Microsoft SQL Server (tnenglish → tnenglish_auth)
-- Mục đích: Tách bảng `users` + `refresh_token` sang DATABASE RIÊNG `tnenglish_auth`
--          cho microservice auth-service (port 8083) — service identity độc lập.
-- Bối cảnh: Theo nguyên tắc database-per-service: auth-service sở hữu toàn bộ dữ liệu
--          tài khoản (credentials + profile + premium + role). api giữ các bảng domain
--          nhưng thả FK về users (chỉ còn cột user_id tham chiếu thuần).
-- ⚠ BREAKING: DROP FK + RENAME bảng users/refresh_token trong tnenglish.
-- Ngày thực hiện: 2026-10-25
-- ====================================================================================================

USE tnenglish;
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 1: TẠO DATABASE tnenglish_auth (nếu chưa có)
-- ----------------------------------------------------------------------------------------------------
IF DB_ID('tnenglish_auth') IS NULL
BEGIN
    PRINT N'[TAO DB] Tạo database tnenglish_auth cho auth-service';
    CREATE DATABASE tnenglish_auth;
END
ELSE
BEGIN
    PRINT N'[BO QUA] Database tnenglish_auth đã tồn tại.';
END
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 2: TẠO BẢNG users + refresh_token TRONG tnenglish_auth
-- Schema mirror entity của auth-service (ddl-auto:update sẽ tự hiệu chỉnh nếu lệch nhỏ).
-- Lưu ý: cột plan trong entity User map tên cột là access_level.
-- ----------------------------------------------------------------------------------------------------
USE tnenglish_auth;
GO

IF OBJECT_ID('dbo.users', 'U') IS NULL
BEGIN
    PRINT N'[TAO BANG] Tạo bảng dbo.users trong tnenglish_auth';
    CREATE TABLE dbo.users (
        id                  NVARCHAR(36)   NOT NULL,
        email               NVARCHAR(255)  NOT NULL,
        password_hash       NVARCHAR(255)  NULL,
        user_name           NVARCHAR(100)  NOT NULL,
        avatar_url          NVARCHAR(255)  NULL,
        level               NVARCHAR(5)    NULL,
        daily_goal_minutes  INT            NULL,
        role                NVARCHAR(20)   NOT NULL,
        access_level        NVARCHAR(20)   NOT NULL,
        premium_started_at  DATETIME2      NULL,
        premium_expires_at  DATETIME2      NULL,
        created_at          DATETIME2      NOT NULL,
        updated_at          DATETIME2      NOT NULL,
        last_login_at       DATETIME2      NULL,
        deactivated_at      DATETIME2      NULL,
        oauth_provider      NVARCHAR(20)   NULL,
        oauth_id            NVARCHAR(255)  NULL,
        email_verified      BIT            NULL,

        CONSTRAINT PK_users PRIMARY KEY (id),
        CONSTRAINT UQ_users_email UNIQUE (email)
    );
END
GO

IF OBJECT_ID('dbo.refresh_token', 'U') IS NULL
BEGIN
    PRINT N'[TAO BANG] Tạo bảng dbo.refresh_token trong tnenglish_auth';
    CREATE TABLE dbo.refresh_token (
        id            NVARCHAR(36)  NOT NULL,
        user_id       NVARCHAR(36)  NOT NULL,
        token_refresh NVARCHAR(500) NOT NULL,
        revoked       BIT            NOT NULL,
        expires_at    DATETIME2      NOT NULL,
        created_at    DATETIME2      NOT NULL,
        revoked_at    DATETIME2      NULL,

        CONSTRAINT PK_refresh_token PRIMARY KEY (id),
        CONSTRAINT UQ_refresh_token_token UNIQUE (token_refresh),
        CONSTRAINT FK_refresh_token_user FOREIGN KEY (user_id) REFERENCES dbo.users (id)
    );
    CREATE INDEX IX_refresh_token_user_id ON dbo.refresh_token (user_id);
END
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 3: DI CHUYỂN DỮ LIỆU từ tnenglish sang tnenglish_auth (chạy khi bên đích còn trống)
-- ----------------------------------------------------------------------------------------------------
USE tnenglish_auth;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.users) AND OBJECT_ID('tnenglish.dbo.users', 'U') IS NOT NULL
BEGIN
    BEGIN TRANSACTION;
    INSERT INTO dbo.users (id, email, password_hash, user_name, avatar_url, level,
                           daily_goal_minutes, role, access_level, premium_started_at,
                           premium_expires_at, created_at, updated_at, last_login_at,
                           deactivated_at, oauth_provider, oauth_id, email_verified)
    SELECT id, email, password_hash, user_name, avatar_url, level,
           daily_goal_minutes, role, access_level, premium_started_at,
           premium_expires_at, created_at, updated_at, last_login_at,
           deactivated_at, oauth_provider, oauth_id, email_verified
    FROM tnenglish.dbo.users;
    COMMIT TRANSACTION;
    PRINT N'[COPY] Đã copy users sang tnenglish_auth';
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.refresh_token) AND OBJECT_ID('tnenglish.dbo.refresh_token', 'U') IS NOT NULL
BEGIN
    BEGIN TRANSACTION;
    INSERT INTO dbo.refresh_token (id, user_id, token_refresh, revoked, expires_at, created_at, revoked_at)
    SELECT id, user_id, token_refresh, revoked, expires_at, created_at, revoked_at
    FROM tnenglish.dbo.refresh_token;
    COMMIT TRANSACTION;
    PRINT N'[COPY] Đã copy refresh_token sang tnenglish_auth';
END
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 4: TRONG tnenglish — DROP mọi FK tham chiếu users (giữ nguyên cột user_id)
-- Tìm tên constraint động nên an toàn với mọi tên FK.
-- ----------------------------------------------------------------------------------------------------
USE tnenglish;
GO

DECLARE @fk_name NVARCHAR(256), @sql NVARCHAR(1000);
DECLARE fk_cursor CURSOR FOR
    SELECT fk.name
    FROM sys.foreign_keys fk
    WHERE fk.referenced_object_id = OBJECT_ID('dbo.users');
OPEN fk_cursor;
FETCH NEXT FROM fk_cursor INTO @fk_name;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @sql = N'ALTER TABLE dbo.' +
        (SELECT OBJECT_NAME(parent_object_id) FROM sys.foreign_keys WHERE name = @fk_name) +
        N' DROP CONSTRAINT ' + QUOTENAME(@fk_name);
    PRINT N'[DROP FK] ' + @sql;
    EXEC sp_executesql @sql;
    FETCH NEXT FROM fk_cursor INTO @fk_name;
END
CLOSE fk_cursor;
DEALLOCATE fk_cursor;
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 5: RENAME bảng cũ thành backup (KHÔNG drop vội — rollback an toàn)
-- Chỉ rename khi dữ liệu đã sang bên mới đủ (số dòng khớp).
-- ----------------------------------------------------------------------------------------------------
USE tnenglish;
GO

DECLARE @srcCount BIGINT, @dstCount BIGINT;
SELECT @srcCount = COUNT(*) FROM dbo.users;
SELECT @dstCount = COUNT(*) FROM tnenglish_auth.dbo.users;

IF @srcCount = @dstCount AND OBJECT_ID('dbo.users', 'U') IS NOT NULL
BEGIN
    EXEC sp_rename 'dbo.users', 'zz_migrated_users_backup';
    PRINT N'[RENAME] users → zz_migrated_users_backup';
END
ELSE
BEGIN
    PRINT N'[CANH BAO] Số dòng users khong khop (nguon=' + CAST(@srcCount AS NVARCHAR(20))
         + ', dich=' + CAST(@dstCount AS NVARCHAR(20)) + N') — CHUA rename.';
END
GO

IF OBJECT_ID('dbo.refresh_token', 'U') IS NOT NULL
BEGIN
    DECLARE @srcRt BIGINT, @dstRt BIGINT;
    SELECT @srcRt = COUNT(*) FROM dbo.refresh_token;
    SELECT @dstRt = COUNT(*) FROM tnenglish_auth.dbo.refresh_token;
    IF @srcRt = @dstRt
    BEGIN
        EXEC sp_rename 'dbo.refresh_token', 'zz_migrated_refresh_token_backup';
        PRINT N'[RENAME] refresh_token → zz_migrated_refresh_token_backup';
    END
END
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 6: SCRIPT XÁC MINH (VERIFICATION QUERIES)
-- ----------------------------------------------------------------------------------------------------
-- 6.1. Số dòng 2 bên phải khớp.
SELECT
    (SELECT COUNT(*) FROM tnenglish_auth.dbo.users) AS users_auth_db,
    (SELECT COUNT(*) FROM tnenglish.dbo.zz_migrated_users_backup) AS users_backup,
    (SELECT COUNT(*) FROM tnenglish_auth.dbo.refresh_token) AS refresh_auth_db,
    (SELECT COUNT(*) FROM tnenglish.dbo.zz_migrated_refresh_token_backup) AS refresh_backup;

-- 6.2. tnenglish KHÔNG còn FK nào tham chiếu users; bảng users/refresh_token cũ đã đổi tên.
SELECT COUNT(*) AS con_lai_fk_tham_chieu_users
FROM sys.foreign_keys
WHERE referenced_object_id = OBJECT_ID('dbo.users');

SELECT name FROM sys.tables WHERE name LIKE 'zz_migrated%';

-- 6.3. Các bảng domain vẫn giữ cột user_id.
SELECT t.name AS bang, c.name AS cot
FROM sys.columns c JOIN sys.tables t ON c.object_id = t.object_id
WHERE c.name = 'user_id' AND t.name IN
    ('dictation_results', 'user_vocabulary_progress', 'user_daily_activity', 'premium_payments');
GO

-- ----------------------------------------------------------------------------------------------------
-- BƯỚC 7: KỊCH BẢN ROLLBACK (chạy tay khi cần hoàn tác)
-- ⚠ Trước khi rollback phải chắc các service đã dừng (tránh ghi đè dữ liệu 2 chiều).
-- ----------------------------------------------------------------------------------------------------
-- USE tnenglish;
-- BEGIN TRANSACTION;
-- IF OBJECT_ID('dbo.zz_migrated_users_backup', 'U') IS NOT NULL
--     EXEC sp_rename 'dbo.zz_migrated_users_backup', 'users';
-- IF OBJECT_ID('dbo.zz_migrated_refresh_token_backup', 'U') IS NOT NULL
--     EXEC sp_rename 'dbo.zz_migrated_refresh_token_backup', 'refresh_token';
--
-- -- Tạo lại FK cho 4 bảng domain (tên constraint như cũ):
-- IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'fk_dictation_results_user')
--     ALTER TABLE dbo.dictation_results ADD CONSTRAINT fk_dictation_results_user
--         FOREIGN KEY (user_id) REFERENCES dbo.users(id);
-- IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'fk_uvp_user')
--     ALTER TABLE dbo.user_vocabulary_progress ADD CONSTRAINT fk_uvp_user
--         FOREIGN KEY (user_id) REFERENCES dbo.users(id);
-- IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'fk_user_daily_activity_user')
--     ALTER TABLE dbo.user_daily_activity ADD CONSTRAINT fk_user_daily_activity_user
--         FOREIGN KEY (user_id) REFERENCES dbo.users(id);
-- IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'fk_premium_payments_user')
--     ALTER TABLE dbo.premium_payments ADD CONSTRAINT fk_premium_payments_user
--         FOREIGN KEY (user_id) REFERENCES dbo.users(id);
-- COMMIT TRANSACTION;
--
-- -- Xóa hẳn database auth khi đã chắc chắn (tùy chọn, mất dữ liệu bên auth):
-- -- USE master; DROP DATABASE tnenglish_auth;
