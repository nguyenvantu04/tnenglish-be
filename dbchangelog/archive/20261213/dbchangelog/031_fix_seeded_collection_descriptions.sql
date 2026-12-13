/* =====================================================================================
   FILE     : 031_fix_seeded_collection_descriptions.sql
   MỤC ĐÍCH : Sửa mô tả 6 bộ từ seed 028. Câu mô tả cũ lấy tổng từ của nguồn gốc
              (ví dụ Oxford 5000 — 5309 từ) trong khi database chỉ nạp một phần.
              Trang collection hiện cả mô tả lẫn wordSetCount/totalWords, nên người học
              thấy hai con số mâu thuẫn.

   DATABASE : tnenglish_vocabulary (vocabulary-service). Không đụng tnenglish.

   BẢNG     : dbo.vocabulary_sets — chỉ cột description, lọc theo slug.
   KHÔNG BREAKING: không đổi schema, không đổi số từ thật.

   SỐ LIỆU  : lấy từ comment seed 028 (phần đã nạp), không bịa tổng 5.000.
     - senglish-oxford-5000                 9 bài / 167 từ / A1
     - senglish-destination-b1              9 bài / 167 từ / B1
     - senglish-destination-b2             10 bài / 167 từ / B2
     - senglish-toeic-600-essential-words  14 bài / 167 từ
     - senglish-ielts-cambridge-11          9 bài / 166 từ
     - senglish-ielts-cambridge-10          9 bài / 166 từ
   ===================================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;

IF DB_ID(N'tnenglish_vocabulary') IS NULL
    THROW 51031, N'Không thấy database tnenglish_vocabulary. Không sửa mô tả trên database khác.', 1;
GO

USE tnenglish_vocabulary;
GO

IF OBJECT_ID(N'dbo.vocabulary_sets', N'U') IS NULL
    THROW 51032, N'Không thấy dbo.vocabulary_sets trong tnenglish_vocabulary.', 1;

BEGIN TRAN;

UPDATE dbo.vocabulary_sets
SET description = N'Oxford 5000 — phần A1 đã mở: 9 bài, 167 từ.',
    updated_at = SYSDATETIME()
WHERE slug = N'senglish-oxford-5000'
  AND description <> N'Oxford 5000 — phần A1 đã mở: 9 bài, 167 từ.';

UPDATE dbo.vocabulary_sets
SET description = N'Destination B1 — phần đã mở: 9 bài, 167 từ.',
    updated_at = SYSDATETIME()
WHERE slug = N'senglish-destination-b1'
  AND description <> N'Destination B1 — phần đã mở: 9 bài, 167 từ.';

UPDATE dbo.vocabulary_sets
SET description = N'Destination B2 — phần đã mở: 10 bài, 167 từ.',
    updated_at = SYSDATETIME()
WHERE slug = N'senglish-destination-b2'
  AND description <> N'Destination B2 — phần đã mở: 10 bài, 167 từ.';

UPDATE dbo.vocabulary_sets
SET description = N'600 Essential Words for the TOEIC — phần đã mở: 14 bài, 167 từ.',
    updated_at = SYSDATETIME()
WHERE slug = N'senglish-toeic-600-essential-words'
  AND description <> N'600 Essential Words for the TOEIC — phần đã mở: 14 bài, 167 từ.';

UPDATE dbo.vocabulary_sets
SET description = N'IELTS Cambridge 11 — phần đã mở: 9 bài, 166 từ.',
    updated_at = SYSDATETIME()
WHERE slug = N'senglish-ielts-cambridge-11'
  AND description <> N'IELTS Cambridge 11 — phần đã mở: 9 bài, 166 từ.';

UPDATE dbo.vocabulary_sets
SET description = N'IELTS Cambridge 10 — phần đã mở: 9 bài, 166 từ.',
    updated_at = SYSDATETIME()
WHERE slug = N'senglish-ielts-cambridge-10'
  AND description <> N'IELTS Cambridge 10 — phần đã mở: 9 bài, 166 từ.';

COMMIT TRAN;

SELECT slug, description
FROM dbo.vocabulary_sets
WHERE slug IN (
    N'senglish-oxford-5000',
    N'senglish-destination-b1',
    N'senglish-destination-b2',
    N'senglish-toeic-600-essential-words',
    N'senglish-ielts-cambridge-11',
    N'senglish-ielts-cambridge-10'
)
ORDER BY slug;

/*
ROLLBACK (chạy tay trên tnenglish_vocabulary nếu cần hoàn tác đúng 6 câu này):

UPDATE dbo.vocabulary_sets SET description = N'Oxford 5000 — 5309 từ, các mức CEFR: A1.' WHERE slug = N'senglish-oxford-5000';
UPDATE dbo.vocabulary_sets SET description = N'Destination B1 — 527 từ, các mức CEFR: B1.' WHERE slug = N'senglish-destination-b1';
UPDATE dbo.vocabulary_sets SET description = N'Destination B2 — 592 từ, các mức CEFR: B2.' WHERE slug = N'senglish-destination-b2';
UPDATE dbo.vocabulary_sets SET description = N'600 Essential Words for the TOEIC — 622 từ, các mức CEFR: không rõ.' WHERE slug = N'senglish-toeic-600-essential-words';
UPDATE dbo.vocabulary_sets SET description = N'IELTS Cambridge 11 — 416 từ, các mức CEFR: không rõ.' WHERE slug = N'senglish-ielts-cambridge-11';
UPDATE dbo.vocabulary_sets SET description = N'IELTS Cambridge 10 — 343 từ, các mức CEFR: không rõ.' WHERE slug = N'senglish-ielts-cambridge-10';
*/
