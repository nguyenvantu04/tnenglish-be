-- Kiểm kê gọn, chỉ đọc để chọn chiến lược giữ ID bài/câu và media khi tách Shadowing.
SET NOCOUNT ON;
-- Đếm danh mục và liên kết của mỗi DB, không lấy dữ liệu người dùng.
SELECT N'owner' scope, COUNT_BIG(*) topics FROM tnenglish.dbo.topics
UNION ALL SELECT N'vocabulary', COUNT_BIG(*) FROM tnenglish_vocabulary.dbo.topics
UNION ALL SELECT N'dictation', COUNT_BIG(*) FROM tnenglish_dictation.dbo.topics;
SELECT N'vocabulary' scope,COUNT_BIG(*) links FROM tnenglish_vocabulary.dbo.vocabulary_collection_topics
UNION ALL SELECT N'dictation',COUNT_BIG(*) FROM tnenglish_dictation.dbo.dictation_lesson_topics;
SELECT N'vocabulary' scope,t.id,t.name_en,t.is_active,t.topic_version FROM tnenglish_vocabulary.dbo.topics t;
SELECT N'dictation' scope,t.id,t.name_en,t.is_active,t.topic_version FROM tnenglish_dictation.dbo.topics t;
-- Schema nguồn bài nghe và lịch sử Shadowing: xác nhận không có FK chéo DB.
SELECT t.name table_name,c.name column_name,ty.name type_name,c.max_length,c.is_nullable
FROM tnenglish_dictation.sys.tables t JOIN tnenglish_dictation.sys.columns c ON c.object_id=t.object_id
JOIN tnenglish_dictation.sys.types ty ON ty.user_type_id=c.user_type_id
WHERE t.name IN (N'dictation_lessons',N'dictation_sentences') ORDER BY t.name,c.column_id;
SELECT id,title,audio_url,thumbnail_url,youtube_url,status,category_id FROM tnenglish_dictation.dbo.dictation_lessons ORDER BY id;
SELECT COUNT_BIG(*) sentence_count,MIN(id) min_id,MAX(id) max_id FROM tnenglish_dictation.dbo.dictation_sentences;
SELECT COUNT_BIG(*) attempts,COUNT(DISTINCT sentence_id) sentences,COUNT(DISTINCT lesson_id) lessons FROM tnenglish_shadowing.dbo.shadowing_attempts;
-- Chỉ thống kê ID lỗi, không đọc tài khoản hay nội dung ghi âm.
SELECT COUNT_BIG(*) missing_sentence FROM tnenglish_shadowing.dbo.shadowing_attempts a
LEFT JOIN tnenglish_dictation.dbo.dictation_sentences s ON s.id=a.sentence_id WHERE s.id IS NULL;
SELECT COUNT_BIG(*) mismatched_lesson FROM tnenglish_shadowing.dbo.shadowing_attempts a
JOIN tnenglish_dictation.dbo.dictation_sentences s ON s.id=a.sentence_id WHERE a.lesson_id<>s.lesson_id;
SELECT TOP(5) id,lesson_id,audio_url,word_timings FROM tnenglish_dictation.dbo.dictation_sentences ORDER BY id;
-- Verification chính là các kết quả trên; rollback không cần do chỉ đọc.
