/* Chỉ đọc xác minh rollback lần chạy127 và nhận dạng review/audit mồ côi.
 Không sao lưu mới, không xóa; rollback không cần vì chỉ SELECT.
*/
SET NOCOUNT ON;
-- Xác minh mọi bài/câu/lịch sử/registry còn nguyên sau rollback.
SELECT 'dictation' module,(SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_lessons) lessons,(SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_sentences) sentences,(SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_results) history;
SELECT 'shadowing' module,(SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_lessons) lessons,(SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_sentences) sentences,(SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_attempts) history;
SELECT 'registry' kind,(SELECT COUNT(*) FROM tnenglish_dictation.dbo.practice_content_links) links,(SELECT COUNT(*) FROM tnenglish_dictation.dbo.practice_content_versions) versions;
-- Chỉ xuất ID review, lesson và hash, không đọc ghi chú/người duyệt; phân biệt orphan lịch sử cũ.
SELECT 'dictation_reviews' kind,r.id,r.lesson_id,CASE WHEN l.id IS NULL THEN 1 ELSE 0 END orphan,CONVERT(varchar(64),HASHBYTES('SHA2_256',(SELECT r.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER)),2) row_hash FROM tnenglish_dictation.dbo.audio_quality_reviews r LEFT JOIN tnenglish_dictation.dbo.dictation_lessons l ON l.id=r.lesson_id;
SELECT 'shadowing_reviews' kind,r.id,r.lesson_id,CASE WHEN l.id IS NULL THEN 1 ELSE 0 END orphan FROM tnenglish_shadowing.dbo.audio_quality_reviews r LEFT JOIN tnenglish_shadowing.dbo.shadowing_lessons l ON l.id=r.lesson_id;
-- Kiểm tra audit/chủ đề mồ côi để không lặp lại xóa một phần phạm vi.
SELECT 'dictation_topic_orphans' kind,COUNT(*) n FROM tnenglish_dictation.dbo.dictation_lesson_topics t LEFT JOIN tnenglish_dictation.dbo.dictation_lessons l ON t.lesson_id=l.id WHERE l.id IS NULL;
SELECT 'shadowing_audit_orphans' kind,a.id,a.lesson_id FROM tnenglish_shadowing.dbo.shadowing_catalog_audit a LEFT JOIN tnenglish_shadowing.dbo.shadowing_lessons l ON a.lesson_id=l.id WHERE l.id IS NULL;
