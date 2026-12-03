/* 169 - Bổ sung phiên bản bảo mật tài khoản cho thu hồi quyền access JWT.
   Tác động: tnenglish_auth.dbo.users.security_version, mặc định 0 cho tài khoản hiện hữu.
   Không xóa tài khoản, mật khẩu, refresh token hoặc lịch sử. Không thay marker bootstrap.
   BREAKING vận hành: triển khai migration trước ứng dụng mới; mọi service xác thực cần
   cùng cơ chế kiểm tra trạng thái Identity. Sau đổi quyền/khóa, token cũ phải đăng nhập lại.
   Rollback: dừng bản ứng dụng mới trước, triển khai đồng bộ bản cũ rồi thực hiện khối
   rollback ở cuối file nếu thật sự cần. Rollback mất bảo đảm thu hồi quyền tức thì.
*/
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
-- Chỉ áp dụng đúng DB tài khoản canonical, không tự tạo DB hoặc ghi sang DB khác.
USE [tnenglish_auth];
GO
IF DB_NAME() <> N'tnenglish_auth' OR OBJECT_ID(N'dbo.users', N'U') IS NULL
    THROW 51169, N'Không đúng DB/bảng tài khoản; dừng migration.', 1;
GO
BEGIN TRY
    BEGIN TRANSACTION;
    -- Thêm cột và default cùng transaction, giữ nguyên mọi dữ liệu tài khoản hiện hữu.
    IF COL_LENGTH(N'dbo.users', N'security_version') IS NULL
        ALTER TABLE dbo.users ADD security_version bigint NOT NULL
            CONSTRAINT DF_users_security_version DEFAULT (0) WITH VALUES;
    -- Rerun chỉ chấp nhận cấu trúc đúng, không âm thầm sửa cột không tương thích.
    IF NOT EXISTS (SELECT 1 FROM sys.columns
                   WHERE object_id = OBJECT_ID(N'dbo.users') AND name = N'security_version'
                     AND system_type_id = TYPE_ID(N'bigint') AND is_nullable = 0)
        THROW 51169, N'Kiểu cột security_version không tương thích.', 1;
    -- CHECK chống phiên bản âm, kiểm tra toàn bộ dữ liệu trước khi bật trusted constraint.
    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints
                   WHERE parent_object_id = OBJECT_ID(N'dbo.users') AND name = N'CK_users_security_version')
        EXEC(N'ALTER TABLE dbo.users WITH CHECK ADD CONSTRAINT CK_users_security_version CHECK (security_version >= 0)');
    ALTER TABLE dbo.users WITH CHECK CHECK CONSTRAINT CK_users_security_version;
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
-- Xác minh chỉ metadata/tổng số vi phạm, không xuất tài khoản hoặc thông tin xác thực.
SELECT c.name, TYPE_NAME(c.system_type_id) AS data_type, c.is_nullable,
       dc.name AS default_constraint, dc.definition AS default_definition
FROM sys.columns c LEFT JOIN sys.default_constraints dc ON dc.object_id = c.default_object_id
WHERE c.object_id = OBJECT_ID(N'dbo.users') AND c.name = N'security_version';
SELECT COUNT_BIG(*) AS invalid_security_versions FROM dbo.users WHERE security_version < 0;
SELECT name, is_disabled, is_not_trusted FROM sys.check_constraints
WHERE parent_object_id = OBJECT_ID(N'dbo.users') AND name = N'CK_users_security_version';
GO
/* Rollback có kiểm soát, KHÔNG tự chạy:
   1. Sao lưu DB, dừng bản ứng dụng mới và triển khai đồng bộ bản cũ.
   2. Kiểm tra đúng tnenglish_auth, rồi chạy khối sau theo phê duyệt operator.
   3. Xác minh COL_LENGTH('dbo.users','security_version') là NULL.
USE [tnenglish_auth];
SET XACT_ABORT ON;
BEGIN TRANSACTION;
IF OBJECT_ID(N'dbo.users', N'U') IS NOT NULL AND COL_LENGTH(N'dbo.users', N'security_version') IS NOT NULL
BEGIN
    IF OBJECT_ID(N'dbo.CK_users_security_version', N'C') IS NOT NULL
        ALTER TABLE dbo.users DROP CONSTRAINT CK_users_security_version;
    DECLARE @default sysname;
    SELECT @default = dc.name FROM sys.default_constraints dc JOIN sys.columns c
      ON c.object_id = dc.parent_object_id AND c.column_id = dc.parent_column_id
      WHERE c.object_id = OBJECT_ID(N'dbo.users') AND c.name = N'security_version';
    IF @default IS NOT NULL EXEC(N'ALTER TABLE dbo.users DROP CONSTRAINT ' + QUOTENAME(@default));
    ALTER TABLE dbo.users DROP COLUMN security_version;
END;
COMMIT TRANSACTION;
SELECT COL_LENGTH(N'dbo.users', N'security_version') AS security_version_length_after_rollback;
*/
