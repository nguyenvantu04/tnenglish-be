/* 105 — Sao lưu pre-image local trước áp dụng 104.
   Runner chỉ kết nối tnenglish_reading trên localhost. File này chạy TRƯỚC 104,
   số 105 do được bổ sung sau khi đã hoàn thiện migration 104.
   Không thay schema/dữ liệu; không chạy trên production qua runner local.
*/
SET NOCOUNT ON;
-- Không cho backup nhầm DB, không tự tạo DB mới.
IF DB_NAME() <> N'tnenglish_reading'
    THROW 51001, N'Chỉ dùng backup này cho tnenglish_reading local.', 1;
-- Dùng thư mục backup do SQL Server cấu hình, không ghi file vào thư mục project.
DECLARE @directory nvarchar(4000)=CONVERT(nvarchar(4000),SERVERPROPERTY('InstanceDefaultBackupPath'));
IF @directory IS NULL THROW 51002, N'Không tìm được thư mục backup mặc định.', 1;
DECLARE @file nvarchar(4000)=@directory+CASE WHEN RIGHT(@directory,1) IN(N'\',N'/') THEN N'' ELSE N'\' END
    +N'tnenglish_reading_pre_ai_'+REPLACE(REPLACE(REPLACE(CONVERT(nvarchar(30),SYSUTCDATETIME(),126),N':',N''),N'-',N''),N'.',N'')+N'.bak';
-- COPY_ONLY tránh ảnh hưởng chuỗi backup vận hành; checksum phát hiện lỗi media.
BACKUP DATABASE [tnenglish_reading] TO DISK=@file WITH COPY_ONLY,CHECKSUM,INIT;
-- Xác minh file backup có thể đọc được ngay, không tự restore hoặc ghi đè dữ liệu.
RESTORE VERIFYONLY FROM DISK=@file WITH CHECKSUM;
SELECT N'tnenglish_reading' AS database_name,@file AS pre_image_backup,N'verified' AS status;
/* Rollback: backup không thay dữ liệu nên không cần rollback.
   Nếu phải hoàn tác migration 104, ưu tiên rollback additive trong 104.
   Chỉ restore toàn DB từ @file sau quyết định của chủ dự án và dừng dịch vụ;
   restore toàn DB sẽ làm mất thay đổi phát sinh sau thời điểm backup.
*/
