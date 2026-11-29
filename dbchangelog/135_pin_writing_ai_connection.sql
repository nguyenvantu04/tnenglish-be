-- 135: Lưu ID kết nối bất biến theo lượt chấm Writing để đổi kết nối không làm hỏng job đang chờ/chạy.
-- Không lưu API key; chỉ lưu ID tham chiếu logic tới dịch vụ sở hữu registry, không tạo FK chéo DB.
USE [tnenglish_writing];
GO
SET XACT_ABORT ON;
BEGIN TRY
    BEGIN TRAN;
    -- Kiểm tra bảng trước khi bổ sung cột nullable để giữ tương thích với job và ứng dụng cũ.
    IF OBJECT_ID(N'dbo.writing_evaluations',N'U') IS NULL
        THROW 50135,N'Chưa có bảng writing_evaluations.',1;
    IF COL_LENGTH(N'dbo.writing_evaluations',N'ai_connection_id') IS NULL
        ALTER TABLE dbo.writing_evaluations ADD ai_connection_id uniqueidentifier NULL;
    COMMIT TRAN;
END TRY
BEGIN CATCH
    -- Hoàn tác toàn bộ nếu thay đổi cấu trúc không thành công.
    IF XACT_STATE()<>0 ROLLBACK TRAN;
    THROW;
END CATCH;
GO
-- Xác minh cột; chỉ xuất metadata và số lượng, không lấy nội dung bài viết hoặc khóa bí mật.
SELECT name,TYPE_NAME(user_type_id) AS data_type,is_nullable FROM sys.columns
WHERE object_id=OBJECT_ID(N'dbo.writing_evaluations') AND name=N'ai_connection_id';
SELECT state,COUNT_BIG(*) AS total FROM dbo.writing_evaluations GROUP BY state;
GO
-- Rollback: ưu tiên rollback mã nguồn và GIỮ cột nullable (ứng dụng cũ bỏ qua cột này).
-- BREAKING nếu xóa cột: chỉ được thực hiện sau khi sao lưu, dừng/drain worker và xử lý hết job QUEUED/RUNNING.
-- Khi thật sự cần xóa: tạo changelog mới, xác minh không còn job dùng ai_connection_id,
-- dùng transaction và IF COL_LENGTH trước ALTER TABLE dbo.writing_evaluations DROP COLUMN ai_connection_id.
-- Không tự xóa dữ liệu job hoặc registry khi rollback.
