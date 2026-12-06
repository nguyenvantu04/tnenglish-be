/* 227 - Probe sẵn sàng của SQL container TEST; không chạy trên instance phục vụ.
SELECT1 có thể thành công khi SQL vẫn đang phục hồi tempdb/model, chưa đủ để bootstrap.
Chỉ kiểm tra system DB ONLINE và bảng tạm trong session, không ghi dữ liệu nghiệp vụ.
Rollback: bảng tạm tự xóa khi đóng session; không có thay đổi bền vững. */
:on error exit
SET NOCOUNT ON;
SET XACT_ABORT ON;
USE [master];
GO
-- Guard cứng để runner không nhận nhầm SQL đang phục vụ qua cổng test.
IF CONVERT(nvarchar(128),SERVERPROPERTY('ServerName'))<>N'premium-policy-test'
 THROW 51227,N'Không phải SQL instance test.',1;
IF (SELECT COUNT(*) FROM sys.databases WHERE name IN(N'master',N'tempdb',N'model',N'msdb') AND state=0)<>4
 THROW 51227,N'System DB chưa ONLINE.',1;
-- Truy cập thực tế tempdb/model/msdb, không chỉ kiểm tra listener/login hoặc DB_ID cache.
SELECT COUNT_BIG(*) AS tempdb_system_tables FROM tempdb.sys.tables;
SELECT COUNT_BIG(*) AS model_system_tables FROM model.sys.tables;
SELECT COUNT_BIG(*) AS msdb_system_tables FROM msdb.sys.tables;
-- Xác minh tempdb đã ghi/đọc được trong session bootstrap sắp mở, rồi xóa ngay bảng tạm.
BEGIN TRANSACTION;
CREATE TABLE #premium_ready(id int NOT NULL);
INSERT #premium_ready(id) VALUES(1);
IF (SELECT COUNT(*) FROM #premium_ready)<>1 THROW 51227,N'tempdb chưa sẵn sàng.',1;
DROP TABLE #premium_ready;
COMMIT TRANSACTION;
SELECT N'PREMIUM_TEST_SQL_READY' AS readiness;
GO
