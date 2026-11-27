-- 070: Xác minh chỉ đọc kết quả bổ sung ảnh ở 067/068, đúng chủ sở hữu ADMIN local.
-- Không thay đổi schema/dữ liệu. Dùng sau 068 để xác nhận UTF-8 và sáu đường dẫn ảnh.
-- Rollback: không cần vì tất cả câu lệnh bên dưới chỉ SELECT.
SET NOCOUNT ON;
-- Chặn chạy nhầm CSDL; không dò dữ liệu tài khoản khác.
IF DB_NAME() <> N'tnenglish_vocabulary' THROW 51700, N'Sai CSDL.', 1;
-- Đếm bản sao pre-image và số bản ghi còn giữ ảnh đã áp dụng, không xuất nội dung riêng tư.
SELECT COUNT(*) AS backed_up_rows,
       SUM(CASE WHEN w.image_url = b.applied_image THEN 1 ELSE 0 END) AS applied_images
FROM dbo.wordlist_image_backup_068 b
JOIN dbo.user_saved_words w ON w.id = b.word_id
WHERE w.user_id = N'af8fdfca-1a3e-4130-ab9e-e31c5ab6f34c';
-- Xác minh ảnh và tiến độ hiện tại của đúng sáu từ mẫu; không sửa từ/nghĩa/bộ/tiến độ.
SELECT word_normalized, image_url, mastered
FROM dbo.user_saved_words
WHERE user_id = N'af8fdfca-1a3e-4130-ab9e-e31c5ab6f34c'
  AND word_normalized IN (N'serendipity', N'resilient', N'eloquent', N'ephemeral', N'meticulous', N'ubiquitous')
ORDER BY word_normalized;
