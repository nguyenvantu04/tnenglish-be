-- 099: Kiểm tra chỉ đọc trước khi kích hoạt Bài đọc ngữ cảnh AI.
-- Không thay đổi schema/dữ liệu; không xuất API key hoặc URL có thể chứa bí mật.
-- Rollback: không cần vì chỉ SELECT. Chỉ chạy trên SQL Server local đã xác minh.
SET NOCOUNT ON;
USE tnenglish_speaking;
GO
-- Kiểm tra cấu hình text-model hiện có, chỉ trả tên model và cờ có endpoint/key.
IF OBJECT_ID(N'dbo.speaking_runtime_settings',N'U') IS NOT NULL
   AND COL_LENGTH(N'dbo.speaking_runtime_settings',N'text_model') IS NOT NULL
SELECT id, text_model,
       CASE WHEN NULLIF(LTRIM(RTRIM(text_base_url)),N'') IS NOT NULL THEN 1 ELSE 0 END AS has_endpoint,
       CASE WHEN NULLIF(LTRIM(RTRIM(text_api_key)),N'') IS NOT NULL THEN 1 ELSE 0 END AS has_key,
       row_version, updated_at
FROM dbo.speaking_runtime_settings WHERE id=1;
GO
USE tnenglish_vocabulary;
GO
-- Kiểm tra bảng mới và số bài AI; tuyệt đối không đọc đáp án hoặc hồ sơ người học.
SELECT name FROM sys.tables WHERE name LIKE N'%context_reading%';
IF OBJECT_ID(N'dbo.vocabulary_context_reading',N'U') IS NOT NULL
    SELECT status,COUNT_BIG(*) AS job_count FROM dbo.vocabulary_context_reading GROUP BY status;
-- Xác nhận quy mô học liệu, không sửa bài học hoặc lịch SRS.
SELECT name FROM sys.tables WHERE name LIKE N'%word_set%' OR name LIKE N'%vocabulary%';
GO
