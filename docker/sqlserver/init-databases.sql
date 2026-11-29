-- =============================================================================
-- TNEnglish - Khởi tạo tự động các Database cho toàn bộ hệ sinh thái Microservices
-- Chạy tự động 1 lần bởi container sqlserver-init khi khởi động hạ tầng Docker
-- =============================================================================

USE master;
GO

-- 1. Database Core/API & Shared topics
IF DB_ID('tnenglish') IS NULL
BEGIN
    PRINT 'Đang tạo database: tnenglish...';
    CREATE DATABASE tnenglish COLLATE Latin1_General_100_CI_AS_SC_UTF8;
    PRINT 'Đã tạo database: tnenglish';
END
ELSE
    PRINT 'Database tnenglish đã tồn tại.';
GO

-- 2. Database Auth / Identity Service
IF DB_ID('tnenglish_auth') IS NULL
BEGIN
    PRINT 'Đang tạo database: tnenglish_auth...';
    CREATE DATABASE tnenglish_auth COLLATE Latin1_General_100_CI_AS_SC_UTF8;
    PRINT 'Đã tạo database: tnenglish_auth';
END
ELSE
    PRINT 'Database tnenglish_auth đã tồn tại.';
GO

-- 3. Database Dictation Service
IF DB_ID('tnenglish_dictation') IS NULL
BEGIN
    PRINT 'Đang tạo database: tnenglish_dictation...';
    CREATE DATABASE tnenglish_dictation COLLATE Latin1_General_100_CI_AS_SC_UTF8;
    PRINT 'Đã tạo database: tnenglish_dictation';
END
ELSE
    PRINT 'Database tnenglish_dictation đã tồn tại.';
GO

-- 4. Database Shadowing Service
IF DB_ID('tnenglish_shadowing') IS NULL
BEGIN
    PRINT 'Đang tạo database: tnenglish_shadowing...';
    CREATE DATABASE tnenglish_shadowing COLLATE Latin1_General_100_CI_AS_SC_UTF8;
    PRINT 'Đã tạo database: tnenglish_shadowing';
END
ELSE
    PRINT 'Database tnenglish_shadowing đã tồn tại.';
GO

-- 5. Database Vocabulary Service
IF DB_ID('tnenglish_vocabulary') IS NULL
BEGIN
    PRINT 'Đang tạo database: tnenglish_vocabulary...';
    CREATE DATABASE tnenglish_vocabulary COLLATE Latin1_General_100_CI_AS_SC_UTF8;
    PRINT 'Đã tạo database: tnenglish_vocabulary';
END
ELSE
    PRINT 'Database tnenglish_vocabulary đã tồn tại.';
GO

-- 6. Database Speaking Service
IF DB_ID('tnenglish_speaking') IS NULL
BEGIN
    PRINT 'Đang tạo database: tnenglish_speaking...';
    CREATE DATABASE tnenglish_speaking COLLATE Latin1_General_100_CI_AS_SC_UTF8;
    PRINT 'Đã tạo database: tnenglish_speaking';
END
ELSE
    PRINT 'Database tnenglish_speaking đã tồn tại.';
GO

-- 7. Database Reading Service
IF DB_ID('tnenglish_reading') IS NULL
BEGIN
    PRINT 'Đang tạo database: tnenglish_reading...';
    CREATE DATABASE tnenglish_reading COLLATE Latin1_General_100_CI_AS_SC_UTF8;
    PRINT 'Đã tạo database: tnenglish_reading';
END
ELSE
    PRINT 'Database tnenglish_reading đã tồn tại.';
GO

-- 8. Database Writing Service
IF DB_ID('tnenglish_writing') IS NULL
BEGIN
    PRINT 'Đang tạo database: tnenglish_writing...';
    CREATE DATABASE tnenglish_writing COLLATE Latin1_General_100_CI_AS_SC_UTF8;
    PRINT 'Đã tạo database: tnenglish_writing';
END
ELSE
    PRINT 'Database tnenglish_writing đã tồn tại.';
GO

PRINT '=============================================================';
PRINT 'Hoàn tất khởi tạo toàn bộ 8 database cho TNEnglish!';
PRINT '=============================================================';
GO
