/* =====================================================================================
   FILE     : 029_drop_legacy_vocabulary_from_tnenglish.sql
   MỤC ĐÍCH : BREAKING — xóa domain vocabulary legacy khỏi database tnenglish sau khi
               đã cutover hoàn toàn sang microservice và database tnenglish_vocabulary.

   BẢNG BỊ XÓA (theo thứ tự phụ thuộc FK):
     1. user_vocabulary_progress
     2. vocabularies
     3. word_sets
     4. vocabulary_set_categories
     5. vocabulary_sets

   BẢNG GIỮ LẠI:
     - categories: vẫn thuộc API chính và còn được dictation/backup tham chiếu.

   ĐIỀU KIỆN AN TOÀN:
     - Database đích bắt buộc phải là tnenglish.
     - Từ chối chạy nếu các bảng legacy còn dữ liệu.
     - Mọi thao tác nằm trong transaction và dùng XACT_ABORT.
   ===================================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;

IF DB_NAME() <> N'tnenglish'
    THROW 51000, N'Sai database: script 029 chỉ được chạy trên tnenglish.', 1;

/* Xác minh trước khi drop: các bảng legacy phải trống sau cutover. */
IF OBJECT_ID(N'dbo.user_vocabulary_progress', N'U') IS NOT NULL
   AND EXISTS (SELECT 1 FROM dbo.user_vocabulary_progress)
    THROW 51001, N'Không thể drop: user_vocabulary_progress vẫn còn dữ liệu.', 1;

IF OBJECT_ID(N'dbo.vocabularies', N'U') IS NOT NULL
   AND EXISTS (SELECT 1 FROM dbo.vocabularies)
    THROW 51002, N'Không thể drop: vocabularies vẫn còn dữ liệu.', 1;

IF OBJECT_ID(N'dbo.word_sets', N'U') IS NOT NULL
   AND EXISTS (SELECT 1 FROM dbo.word_sets)
    THROW 51003, N'Không thể drop: word_sets vẫn còn dữ liệu.', 1;

IF OBJECT_ID(N'dbo.vocabulary_set_categories', N'U') IS NOT NULL
   AND EXISTS (SELECT 1 FROM dbo.vocabulary_set_categories)
    THROW 51004, N'Không thể drop: vocabulary_set_categories vẫn còn dữ liệu.', 1;

IF OBJECT_ID(N'dbo.vocabulary_sets', N'U') IS NOT NULL
   AND EXISTS (SELECT 1 FROM dbo.vocabulary_sets)
    THROW 51005, N'Không thể drop: vocabulary_sets vẫn còn dữ liệu.', 1;

BEGIN TRAN;

-- Xóa bảng tiến độ trước vì có FK tới vocabularies.
IF OBJECT_ID(N'dbo.user_vocabulary_progress', N'U') IS NOT NULL
    DROP TABLE dbo.user_vocabulary_progress;

-- Xóa từ vựng trước vì có FK tới word_sets.
IF OBJECT_ID(N'dbo.vocabularies', N'U') IS NOT NULL
    DROP TABLE dbo.vocabularies;

-- Xóa unit/chapter trước vocabulary_sets.
IF OBJECT_ID(N'dbo.word_sets', N'U') IS NOT NULL
    DROP TABLE dbo.word_sets;

-- Xóa bảng nối category-vocabulary set; bảng categories được giữ nguyên.
IF OBJECT_ID(N'dbo.vocabulary_set_categories', N'U') IS NOT NULL
    DROP TABLE dbo.vocabulary_set_categories;

-- Xóa bảng gốc cuối cùng sau khi mọi FK con đã được loại bỏ.
IF OBJECT_ID(N'dbo.vocabulary_sets', N'U') IS NOT NULL
    DROP TABLE dbo.vocabulary_sets;

COMMIT TRAN;

/* -------------------------------- VERIFICATION --------------------------------
   Truy vấn phải trả 5 dòng với object_id = NULL.
   -------------------------------------------------------------------------------- */
SELECT expected.table_name, OBJECT_ID(N'dbo.' + expected.table_name, N'U') AS object_id
FROM (VALUES
    (N'user_vocabulary_progress'),
    (N'vocabularies'),
    (N'word_sets'),
    (N'vocabulary_set_categories'),
    (N'vocabulary_sets')
) expected(table_name);

SELECT OBJECT_ID(N'dbo.categories', N'U') AS categories_object_id,
       COUNT_BIG(*) AS category_count
FROM dbo.categories;

/* =====================================================================================
   ROLLBACK / KHÔI PHỤC:
   - Đây là thay đổi BREAKING và DROP TABLE nên không thể ROLLBACK sau COMMIT bằng dữ liệu
     trong script này.
   - Khôi phục schema bằng bản sao lưu database trước migration hoặc chạy lại migration
     tạo schema legacy tương ứng.
   - Không copy dữ liệu ngược từ tnenglish_vocabulary nếu chưa có kế hoạch chuyển đổi ID,
     progress revision và ownership rõ ràng.
   ===================================================================================== */
