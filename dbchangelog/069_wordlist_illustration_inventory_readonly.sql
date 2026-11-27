-- 069: Chẩn đoán chỉ đọc vì 067/068 không tìm thấy dòng đích. Không đổi schema/dữ liệu.
-- Chỉ xem khóa chủ sở hữu và thuộc tính công khai của đúng sáu từ mẫu để xác định phạm vi.
-- Xác minh: kết quả SELECT bên dưới. Rollback: không cần vì không ghi dữ liệu.
IF DB_NAME() <> N'tnenglish_vocabulary' THROW 51690, N'Sai CSDL.', 1;
SELECT id, user_id, word_normalized, meaning, source, image_url
FROM dbo.user_saved_words
WHERE word_normalized IN (N'serendipity', N'resilient', N'eloquent', N'ephemeral', N'meticulous', N'ubiquitous')
ORDER BY user_id, id;
