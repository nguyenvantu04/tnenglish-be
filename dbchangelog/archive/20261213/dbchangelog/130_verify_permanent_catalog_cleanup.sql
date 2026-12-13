/* Xác minh CHỈ ĐỌC sau dọn danh mục được chủ dự án cho phép ngày2026-11-29.
 Kết quả thực thi129: Dictation4bài/64câu/8kết quả, Shadowing7bài/143câu/5lượt đã xóa;
 registry6liên kết/3phiên bản đã xóa;4review Dictation gồm2orphan bài50 đã xóa.
 Lần127 rollback toàn bộ vì review orphan;128 xác minh dữ liệu nguyên vẹn,129 mới COMMIT.
 File: đã unlink đúng21file/12.762.037byte theo manifesthash;14file ngoài phạm vi giữ nguyênhash.
 Không tạo backup mới, không reset identity, không sửa schema/FK/cấu hình/tài khoản/chủ đề/cá nhân.
 GIỮ snapshot/bootstrap/backup lịch sử cũ và file ngoài phạm vi (không tuyên bố xóa an toàn pháp y).
 Rollback: script này chỉ SELECT. Dữ liệu đã COMMIT ở129 không thể phục hồi bằng script này;
 không có pre-image mới theo yêu cầu chủ dự án. Backup độc lập cũ nếu có nằm ngoài thao tác này.
 Trình duyệt đã mở danh mục Admin hai module và thấy empty-state, không tạo bài mới.
 Không chạy test/lint/build/restart trong đợt dọn này.
*/
SET NOCOUNT ON;
-- Xác minh bài/câu/lịch sử đã xóa; không dùng script này để xóa bài nhập mới sau đó.
SELECT 'dictation' module,(SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_lessons) lessons,(SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_sentences) sentences,(SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_results) history,(SELECT COUNT(*) FROM tnenglish_dictation.dbo.audio_quality_reviews) reviews;
SELECT 'shadowing' module,(SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_lessons) lessons,(SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_sentences) sentences,(SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_attempts) history,(SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_catalog_audit) catalog_audits;
-- Xác minh registry, phân loại/mục tiêu gắn bài và liên kết bài/chủ đề đều trống; định nghĩa chủ đề vẫn giữ.
SELECT 'shared_registry' kind,(SELECT COUNT(*) FROM tnenglish_dictation.dbo.practice_content_links) links,(SELECT COUNT(*) FROM tnenglish_dictation.dbo.practice_content_versions) versions;
SELECT 'dictation_metadata' kind,(SELECT COUNT(*) FROM tnenglish_dictation.dbo.content_classifications) classifications,(SELECT COUNT(*) FROM tnenglish_dictation.dbo.content_learning_goals) goals,(SELECT COUNT(*) FROM tnenglish_dictation.dbo.content_classification_audit) audits,(SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_lesson_topics) topic_links;
SELECT 'shadowing_metadata' kind,(SELECT COUNT(*) FROM tnenglish_shadowing.dbo.content_classifications) classifications,(SELECT COUNT(*) FROM tnenglish_shadowing.dbo.content_learning_goals) goals,(SELECT COUNT(*) FROM tnenglish_shadowing.dbo.content_classification_audit) audits,(SELECT COUNT(*) FROM tnenglish_shadowing.dbo.audio_quality_reviews) reviews;
-- Xác minh các dữ liệu cần giữ với checksum đã quan sát trước/sau; không xuất dữ liệu riêng tư/bí mật.
SELECT 'personal_media' preserve_table,COUNT_BIG(*) n,CHECKSUM_AGG(BINARY_CHECKSUM(*)) checksum_value FROM tnenglish_shadowing.dbo.personal_media;
SELECT 'personal_media_operations' preserve_table,COUNT_BIG(*) n,CHECKSUM_AGG(BINARY_CHECKSUM(*)) checksum_value FROM tnenglish_shadowing.dbo.personal_media_operations;
SELECT 'personal_media_usage' preserve_table,COUNT_BIG(*) n,CHECKSUM_AGG(BINARY_CHECKSUM(*)) checksum_value FROM tnenglish_shadowing.dbo.personal_media_usage;
SELECT 'dictation_topics' preserve_table,COUNT_BIG(*) n,CHECKSUM_AGG(BINARY_CHECKSUM(*)) checksum_value FROM tnenglish_dictation.dbo.module_topics;
SELECT 'shadowing_topics' preserve_table,COUNT_BIG(*) n,CHECKSUM_AGG(BINARY_CHECKSUM(*)) checksum_value FROM tnenglish_shadowing.dbo.module_topics;
SELECT 'dictation_settings' preserve_table,COUNT_BIG(*) n,CHECKSUM_AGG(BINARY_CHECKSUM(*)) checksum_value FROM tnenglish_dictation.dbo.dictation_runtime_settings;
SELECT 'shadowing_settings' preserve_table,COUNT_BIG(*) n,CHECKSUM_AGG(BINARY_CHECKSUM(*)) checksum_value FROM tnenglish_shadowing.dbo.shadowing_runtime_settings;
