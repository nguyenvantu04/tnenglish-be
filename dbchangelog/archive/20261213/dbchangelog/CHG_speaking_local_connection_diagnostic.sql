-- Chẩn đoán chỉ đọc: phân biệt schema trùng tên và migration053 trên local MyPC_Tu.
SET NOCOUNT ON;
GO
USE tnenglish_speaking;
GO
-- Xác minh đúng server phát triển; không kết nối hay thay đổi database khác.
IF CAST(SERVERPROPERTY(N'ServerName') AS nvarchar(128)) <> N'MyPC_Tu'
    THROW 51058,N'Chỉ chẩn đoán local MyPC_Tu.',1;
SELECT CAST(SERVERPROPERTY(N'ServerName') AS nvarchar(128)) AS server_name,DB_NAME() AS database_name;
-- Liệt kê mọi schema chứa bảng connections cùng tên để phát hiện bảng che khuất dbo.
SELECT s.name AS schema_name,t.name AS table_name,c.name AS worker_column,TYPE_NAME(c.user_type_id) AS worker_type
FROM sys.tables t JOIN sys.schemas s ON s.schema_id=t.schema_id
LEFT JOIN sys.columns c ON c.object_id=t.object_id AND c.name=N'worker_id'
WHERE t.name=N'speaking_connections';
-- Chỉ hiển thị default schema của principal local; không đọc password/hash/token.
SELECT name,default_schema_name FROM sys.database_principals WHERE name IN (N'dbo',N'sa');
GO
-- ROLLBACK: chỉ SELECT metadata, không thay dữ liệu hay schema, không cần hoàn tác.
