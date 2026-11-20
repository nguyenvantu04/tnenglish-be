/*
  035_add_existing_collection_covers.sql
  Mục đích: bổ sung ảnh bìa cho đúng 6 bộ hiện có, theo coverImageUrl do chủ dự án cung cấp.
  TNEnglish dùng vocabulary_sets.thumbnail_url cho cả admin và người học; không đổi API/schema nội dung.
  KHÔNG BREAKING. Không thêm bộ, bài, từ; không sửa ID, tiến độ, tên hoặc số lượng.
  Chỉ điền khi thumbnail_url NULL/rỗng; không ghi đè ảnh do biên tập viên đã chọn.
  URL ngoài thuộc assets.silaflow.com; khả dụng lâu dài phụ thuộc máy chủ nguồn.
  Chạy trên môi trường đã sao lưu; đóng bản nháp admin cũ trước khi chạy vì content_version tăng.
  Bảng collection_cover_035_backup giữ pre-image cho rollback có điều kiện ở cuối file.
*/
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
USE tnenglish_vocabulary;
GO

-- Kiểm tra bảng/cột đích trước khi mở transaction; không thay đổi nhầm database.
IF DB_NAME() <> N'tnenglish_vocabulary'
    THROW 51035, N'Sai database đích cho migration ảnh bộ từ.', 1;
IF OBJECT_ID(N'dbo.vocabulary_sets', N'U') IS NULL
    OR COL_LENGTH(N'dbo.vocabulary_sets', N'thumbnail_url') IS NULL
    OR COL_LENGTH(N'dbo.vocabulary_sets', N'content_version') IS NULL
    THROW 51035, N'Thiếu bảng/cột vocabulary_sets cần thiết.', 1;

BEGIN TRY
    BEGIN TRAN;

    -- Lưu ảnh cũ và phiên bản trước/sau, chỉ cho các hàng thực sự được cập nhật.
    IF OBJECT_ID(N'dbo.collection_cover_035_backup', N'U') IS NULL
        CREATE TABLE dbo.collection_cover_035_backup (
            collection_id BIGINT NOT NULL PRIMARY KEY,
            slug NVARCHAR(200) NOT NULL,
            old_thumbnail_url NVARCHAR(500) NULL,
            new_thumbnail_url NVARCHAR(500) NOT NULL,
            old_content_version INT NOT NULL,
            applied_content_version INT NOT NULL,
            old_updated_at DATETIMEOFFSET NULL,
            applied_at DATETIMEOFFSET NOT NULL
        );

    -- Ánh xạ tường minh slug TNEnglish sang coverImageUrl nguồn, không lấy số lượng/quyền Premium nguồn.
    DECLARE @covers TABLE (slug NVARCHAR(200) PRIMARY KEY, url NVARCHAR(500) NOT NULL);
    INSERT INTO @covers (slug, url) VALUES
      (N'senglish-oxford-5000', N'https://assets.silaflow.com/collection_cover/cover_OXF-5000_1600x900.png'),
      (N'senglish-destination-b1', N'https://assets.silaflow.com/collection_cover/cover_CAM-B1_1600x900.png'),
      (N'senglish-destination-b2', N'https://assets.silaflow.com/collection_cover/cover_CAM-B2_1600x900.png'),
      (N'senglish-toeic-600-essential-words', N'https://assets.silaflow.com/collection_cover/cover_TOEIC-600_1600x900.png'),
      (N'senglish-ielts-cambridge-11', N'https://assets.silaflow.com/collection_cover/cover_IELTS-11_1600x900.png'),
      (N'senglish-ielts-cambridge-10', N'https://assets.silaflow.com/collection_cover/cover_IELTS-10_1600x900.png');

    -- Cập nhật nguyên tử với pre-image OUTPUT; khóa hàng và tăng version để bản nháp cũ không ghi đè.
    UPDATE s WITH (UPDLOCK, HOLDLOCK)
       SET thumbnail_url = c.url,
           content_version = s.content_version + 1,
           updated_at = SYSDATETIMEOFFSET()
    OUTPUT deleted.id, deleted.slug, deleted.thumbnail_url, inserted.thumbnail_url,
           deleted.content_version, inserted.content_version, deleted.updated_at, inserted.updated_at
      INTO dbo.collection_cover_035_backup
           (collection_id, slug, old_thumbnail_url, new_thumbnail_url,
            old_content_version, applied_content_version, old_updated_at, applied_at)
      FROM dbo.vocabulary_sets s
      JOIN @covers c ON c.slug = s.slug
     WHERE NULLIF(LTRIM(RTRIM(s.thumbnail_url)), N'') IS NULL
       AND NOT EXISTS (SELECT 1 FROM dbo.collection_cover_035_backup b WHERE b.collection_id = s.id);

    COMMIT TRAN;
END TRY
BEGIN CATCH
    -- Hoàn tác toàn bộ nếu có lỗi, kể cả việc tạo bảng backup trong lần đầu.
    IF XACT_STATE() <> 0 ROLLBACK TRAN;
    THROW;
END CATCH;

-- Xác minh ảnh, số bài/số từ hiện có; không dùng số lượng từ nguồn ngoài.
SELECT s.id, s.slug, s.thumbnail_url, s.content_version,
       (SELECT COUNT_BIG(*) FROM dbo.word_sets w WHERE w.vocabulary_set_id = s.id) AS lesson_count,
       (SELECT COUNT_BIG(*) FROM dbo.vocabularies v JOIN dbo.word_sets w ON w.id = v.word_set_id
         WHERE w.vocabulary_set_id = s.id) AS word_count
FROM dbo.vocabulary_sets s
WHERE s.slug IN (N'senglish-oxford-5000', N'senglish-destination-b1', N'senglish-destination-b2',
                 N'senglish-toeic-600-essential-words', N'senglish-ielts-cambridge-11', N'senglish-ielts-cambridge-10')
ORDER BY s.id;

/*
ROLLBACK THỦ CÔNG — chạy riêng, KHÔNG chạy tự động cùng migration:
USE tnenglish_vocabulary;
SET XACT_ABORT ON;
BEGIN TRAN;
-- Chỉ hoàn tác hàng vẫn đúng version/URL/thời điểm migration; không ghi đè chỉnh sửa mới.
-- Tăng version tiếp thay vì giảm để tránh bản nháp cũ được chấp nhận (ABA).
IF OBJECT_ID(N'dbo.collection_cover_035_backup', N'U') IS NOT NULL
BEGIN
    UPDATE s WITH (UPDLOCK, HOLDLOCK)
       SET thumbnail_url = b.old_thumbnail_url,
           content_version = s.content_version + 1,
           updated_at = SYSDATETIMEOFFSET()
      FROM dbo.vocabulary_sets s
      JOIN dbo.collection_cover_035_backup b ON b.collection_id = s.id AND b.slug = s.slug
     WHERE s.content_version = b.applied_content_version
       AND s.thumbnail_url = b.new_thumbnail_url
       AND s.updated_at = b.applied_at;
    -- Hàng có version hoặc URL mới hơn phải được người vận hành xem lại, không ép rollback.
    SELECT s.id, s.slug, s.thumbnail_url, s.content_version
      FROM dbo.vocabulary_sets s JOIN dbo.collection_cover_035_backup b ON b.collection_id = s.id;
END;
COMMIT TRAN;
-- Giữ bảng backup để đối chiếu; không xóa tự động. Sau rollback, áp dụng lại bằng migration mới.
*/
