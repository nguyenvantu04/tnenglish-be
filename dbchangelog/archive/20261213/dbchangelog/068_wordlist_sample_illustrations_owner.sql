-- 068: Khắc phục bộ lọc tên ở 067 (067 cập nhật 0 dòng); dùng UUID được xác nhận từ phiên local.
-- 068: Bổ sung sáu minh họa do TN English sở hữu cho dữ liệu mẫu của tài khoản ADMIN local.
-- Phạm vi: CHỈ dbo.user_saved_words thuộc user_id UUID của ADMIN local, source MANUAL, đúng từ + nghĩa mẫu
-- và chưa có ảnh. Không sửa từ, nghĩa, bộ, liên kết, ghi chú, updated_at hoặc tiến độ ôn tập.
-- Triển khai kèm fe-tnenglish/public/wordlist/examples/*.webp. Không dùng hotlink bên thứ ba.
-- Không BREAKING; chạy lại an toàn. Đặt @Rollback=1 để hoàn tác các ảnh còn đúng giá trị đã áp dụng.
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @Rollback bit = 0;

-- Chặn thực thi nhầm CSDL hoặc thiếu migration tạo cột ảnh.
IF DB_NAME() <> N'tnenglish_vocabulary' OR COL_LENGTH(N'dbo.user_saved_words', N'image_url') IS NULL
    THROW 51680, N'Chạy trên tnenglish_vocabulary sau migration061.', 1;

BEGIN TRY
    BEGIN TRAN;
    -- Bản sao trước thay đổi: chỉ lưu ảnh của các dòng thực sự cập nhật để rollback chính xác NULL/rỗng.
    IF OBJECT_ID(N'dbo.wordlist_image_backup_068', N'U') IS NULL
        CREATE TABLE dbo.wordlist_image_backup_068 (
            word_id BIGINT NOT NULL PRIMARY KEY,
            previous_image NVARCHAR(500) NULL,
            applied_image NVARCHAR(500) NOT NULL
        );

    IF @Rollback = 0
    BEGIN
        -- Danh sách khóa đúng sáu từ mẫu; không áp dụng theo từ tiếng Anh trên toàn bộ người học.
        DECLARE @Samples TABLE (word NVARCHAR(100), meaning NVARCHAR(500));
        INSERT INTO @Samples VALUES
            (N'serendipity', N'sự tình cờ may mắn'),
            (N'resilient', N'kiên cường, phục hồi nhanh'),
            (N'eloquent', N'lưu loát, hùng hồn'),
            (N'ephemeral', N'phù du, chóng tàn'),
            (N'meticulous', N'tỉ mỉ, kỹ lưỡng'),
            (N'ubiquitous', N'có mặt khắp nơi, phổ biến');
        -- Khóa các dòng đích trong transaction; không ghi đè bất kỳ ảnh hiện có nào.
        INSERT INTO dbo.wordlist_image_backup_068 (word_id, previous_image, applied_image)
        SELECT w.id, w.image_url, N'/wordlist/examples/' + s.word + N'.webp'
        FROM dbo.user_saved_words w WITH (UPDLOCK, HOLDLOCK)
        JOIN @Samples s ON s.word = w.word_normalized AND s.meaning = w.meaning
        WHERE w.user_id = N'af8fdfca-1a3e-4130-ab9e-e31c5ab6f34c' AND w.source = N'MANUAL'
          AND NULLIF(LTRIM(RTRIM(w.image_url)), N'') IS NULL
          AND NOT EXISTS (SELECT 1 FROM dbo.wordlist_image_backup_068 b WHERE b.word_id = w.id);
        -- Chỉ ảnh còn nguyên pre-image mới được cập nhật; không ảnh hưởng các trường học tập.
        UPDATE w SET image_url = b.applied_image
        FROM dbo.user_saved_words w JOIN dbo.wordlist_image_backup_068 b ON b.word_id = w.id
        WHERE w.user_id = N'af8fdfca-1a3e-4130-ab9e-e31c5ab6f34c'
          AND (w.image_url = b.previous_image OR (w.image_url IS NULL AND b.previous_image IS NULL));
        SELECT @@ROWCOUNT AS sample_images_updated;
    END
    ELSE
    BEGIN
        -- Rollback bảo thủ: bỏ qua ảnh mà người học đã thay sau lần áp dụng.
        UPDATE w SET image_url = b.previous_image
        FROM dbo.user_saved_words w JOIN dbo.wordlist_image_backup_068 b ON b.word_id = w.id
        WHERE w.user_id = N'af8fdfca-1a3e-4130-ab9e-e31c5ab6f34c' AND w.image_url = b.applied_image;
        SELECT @@ROWCOUNT AS sample_images_rolled_back;
    END;
    COMMIT TRAN;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    THROW;
END CATCH;

-- Xác minh số bản sao và số ảnh đúng giá trị mới; không xuất token/ghi chú/nội dung riêng.
SELECT COUNT(*) AS backed_up_rows FROM dbo.wordlist_image_backup_068;
SELECT COUNT(*) AS illustrated_sample_rows
FROM dbo.user_saved_words w JOIN dbo.wordlist_image_backup_068 b ON b.word_id = w.id
WHERE w.user_id = N'af8fdfca-1a3e-4130-ab9e-e31c5ab6f34c' AND w.image_url = b.applied_image;
-- Sau rollback giữ bảng backup để kiểm toán; chỉ DROP thủ công khi đã xác minh không cần phục hồi.
