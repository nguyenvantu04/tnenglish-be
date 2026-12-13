/*
  100 — Cấu hình AI riêng cho Vocabulary, khởi tạo từ cấu hình text-model Speaking đã có.
  Chỉ chạy thủ công trên local đã được chủ dự án cho phép. Không đổi bất kỳ hàng Speaking nào.
  Không BREAKING; thêm một bảng. Không sửa từ vựng, tiến độ hoặc lịch SRS.
  Yêu cầu migration 096. Runner truyền @fallbackBase/@fallbackModel/@fallbackKey bằng tham số SQL,
  không chèn literal bí mật vào script/argv/log. Không bao giờ SELECT api_key ra kết quả.
*/
USE [tnenglish_vocabulary];
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF OBJECT_ID(N'dbo.vocabulary_context_reading',N'U') IS NULL
    THROW 51000, N'Cần áp dụng migration 096 trước.', 1;

BEGIN TRAN;
-- Bảng cấu hình thuộc Vocabulary; worker không phụ thuộc service/DB Speaking khi đang chạy.
IF OBJECT_ID(N'dbo.vocabulary_context_reading_settings',N'U') IS NULL
BEGIN
    CREATE TABLE dbo.vocabulary_context_reading_settings (
        id INT NOT NULL CONSTRAINT PK_vocabulary_context_reading_settings PRIMARY KEY,
        enabled BIT NOT NULL CONSTRAINT DF_context_reading_enabled DEFAULT 0,
        base_url NVARCHAR(300) NOT NULL,
        model NVARCHAR(120) NOT NULL,
        api_key NVARCHAR(500) NOT NULL,
        source NVARCHAR(80) NOT NULL,
        credential_source VARCHAR(16) NOT NULL,
        updated_at DATETIME2(3) NOT NULL CONSTRAINT DF_context_reading_settings_updated DEFAULT SYSUTCDATETIME(),
        CONSTRAINT CK_context_reading_settings_singleton CHECK (id=1),
        CONSTRAINT CK_context_reading_settings_complete CHECK
            (enabled=0 OR (LEN(LTRIM(RTRIM(base_url)))>0 AND LEN(LTRIM(RTRIM(model)))>0 AND LEN(LTRIM(RTRIM(api_key)))>0))
    );
END;
-- Chỉ khởi tạo khi chưa có cấu hình Vocabulary; chạy lại không ghi đè model/key đã chỉnh riêng.
IF NOT EXISTS (SELECT 1 FROM dbo.vocabulary_context_reading_settings WITH(UPDLOCK,HOLDLOCK) WHERE id=1)
BEGIN
    DECLARE @base NVARCHAR(300), @model NVARCHAR(120), @key NVARCHAR(500), @keySource VARCHAR(16);
    -- Ưu tiên nguyên giá trị runtime DB Speaking; chỉ đọc hàng singleton, không cập nhật nguồn.
    IF OBJECT_ID(N'tnenglish_speaking.dbo.speaking_runtime_settings',N'U') IS NOT NULL
        SELECT @base=NULLIF(LTRIM(RTRIM(text_base_url)),N''),
               @model=NULLIF(LTRIM(RTRIM(text_model)),N''),
               @key=NULLIF(LTRIM(RTRIM(text_api_key)),N'')
        FROM tnenglish_speaking.dbo.speaking_runtime_settings WHERE id=1;
    SET @keySource=CASE WHEN @key IS NOT NULL THEN 'DB' ELSE 'SERVER_CONFIG' END;
    -- Fallback đồng nhất với server Speaking, truyền trong phiên kết nối bảo mật từ runner local.
    SET @base=COALESCE(@base,@fallbackBase);
    SET @model=COALESCE(@model,@fallbackModel);
    SET @key=COALESCE(@key,@fallbackKey);
    IF NULLIF(@base,N'') IS NULL OR NULLIF(@model,N'') IS NULL OR NULLIF(@key,N'') IS NULL
        THROW 51001, N'Cấu hình AI nguồn chưa đầy đủ; không bật tính năng.',1;
    INSERT INTO dbo.vocabulary_context_reading_settings(id,enabled,base_url,model,api_key,source,credential_source)
    VALUES(1,1,@base,@model,@key,N'speaking-runtime-snapshot',@keySource);
END;
COMMIT TRAN;

-- Xác minh chỉ metadata/cờ; không xuất URL/key. Model snapshot độc lập, không tự đồng bộ Speaking.
SELECT id,enabled,model,source,credential_source,
       CASE WHEN LEN(api_key)>0 THEN 1 ELSE 0 END AS has_key,updated_at
FROM dbo.vocabulary_context_reading_settings;
SELECT name FROM sys.check_constraints WHERE parent_object_id=OBJECT_ID(N'dbo.vocabulary_context_reading_settings');
/*
  Rollback không mất bài làm: đặt VOCABULARY_CONTEXT_READING_ENABLED=false để khoá ngay ở ứng dụng,
  sau đó khi đã xác nhận môi trường cần hoàn tác cấu hình, chạy riêng khối SQL dưới.
  Không DROP bảng bài làm 096; không thay đổi Speaking hoặc tiến độ học.

  USE [tnenglish_vocabulary];
  SET XACT_ABORT ON;
  BEGIN TRAN;
  IF OBJECT_ID(N'dbo.vocabulary_context_reading_settings',N'U') IS NOT NULL
      UPDATE dbo.vocabulary_context_reading_settings SET enabled=0,updated_at=SYSUTCDATETIME() WHERE id=1;
  COMMIT TRAN;
*/
