/* Phiên bản129 thay cho127 đã rollback toàn bộ; giữ127 nguyên vẹn.
Hai review mồ côi id1/id4 của Dictation50 cũng là lịch sử danh mục cũ thuộc yêu cầu dọn toàn bộ.
BREAKING — XÓA VĨNH VIỄN toàn bộ bài DANH MỤC Dictation/Shadowing và lịch sử liên quan.
Chủ dự án xác nhận: tất cả bài và lịch sử, xóa file riêng, KHÔNG tạo backup mới (2026-11-29).
Phạm vi cố định: Dictation 41,43,44,51; Shadowing 41,43,46,47,48,49,50; registry 3 phiên bản/6 liên kết.
GIỮ: tài khoản, chủ đề/cấp độ/mục tiêu, cấu hình, thư viện cá nhân, snapshot/bootstrap/backup cũ.
Không TRUNCATE, không reset IDENTITY, không vô hiệu FK. Bất kỳ sai số phạm vi/số hàng/hash sẽ dừng.
Rollback TRƯỚC COMMIT: XACT_ABORT + CATCH tự ROLLBACK toàn transaction nếu lỗi.
Rollback SAU COMMIT: KHÔNG có pre-image mới theo yêu cầu chủ dự án; không thể hoàn tác bằng script này.
Nếu cần phục hồi chỉ có thể dùng backup độc lập có sẵn do chủ dự án quản lý; không bảo đảm backup đó tồn tại.
Xóa file sau COMMIT bằng manifest đường dẫn/hash đã kiểm kê; filesystem không cùng transaction SQL.
Không được chạy lại sau khi thêm bài mới. Hãy đóng editor cũ; không nhập/thực hành trong lúc dọn.
*/
SET NOCOUNT ON; SET XACT_ABORT ON;
SET LOCK_TIMEOUT 15000;
BEGIN TRY
BEGIN TRAN;
-- Khóa mutex registry để không tạo bản chia sẻ mới trong lúc dọn nội dung hai module.
IF OBJECT_ID(N'tnenglish_dictation.dbo.practice_content_mutex',N'U') IS NULL THROW 51129,N'Thiếu mutex registry',1;
DECLARE @mutex int;
SELECT @mutex=id FROM tnenglish_dictation.dbo.practice_content_mutex WITH(UPDLOCK,HOLDLOCK) WHERE id=1;
IF @mutex IS NULL THROW 51129,N'Mutex registry không hợp lệ',1;
-- Khóa độc quyền tnenglish_dictation.dbo.dictation_lessons; dừng nếu số hàng đã đổi so với kiểm kê, không mở rộng phạm vi.
IF OBJECT_ID(N'tnenglish_dictation.dbo.dictation_lessons',N'U') IS NULL THROW 51129,N'Thiếu bảng dictation_lessons',1;
IF (SELECT COUNT_BIG(*) FROM tnenglish_dictation.dbo.dictation_lessons WITH(TABLOCKX,HOLDLOCK))<>4 THROW 51129,N'Số hàng dictation.dictation_lessons đã đổi',1;
-- Khóa độc quyền tnenglish_dictation.dbo.dictation_sentences; dừng nếu số hàng đã đổi so với kiểm kê, không mở rộng phạm vi.
IF OBJECT_ID(N'tnenglish_dictation.dbo.dictation_sentences',N'U') IS NULL THROW 51129,N'Thiếu bảng dictation_sentences',1;
IF (SELECT COUNT_BIG(*) FROM tnenglish_dictation.dbo.dictation_sentences WITH(TABLOCKX,HOLDLOCK))<>64 THROW 51129,N'Số hàng dictation.dictation_sentences đã đổi',1;
-- Khóa độc quyền tnenglish_dictation.dbo.dictation_results; dừng nếu số hàng đã đổi so với kiểm kê, không mở rộng phạm vi.
IF OBJECT_ID(N'tnenglish_dictation.dbo.dictation_results',N'U') IS NULL THROW 51129,N'Thiếu bảng dictation_results',1;
IF (SELECT COUNT_BIG(*) FROM tnenglish_dictation.dbo.dictation_results WITH(TABLOCKX,HOLDLOCK))<>8 THROW 51129,N'Số hàng dictation.dictation_results đã đổi',1;
-- Khóa độc quyền tnenglish_dictation.dbo.dictation_lesson_topics; dừng nếu số hàng đã đổi so với kiểm kê, không mở rộng phạm vi.
IF OBJECT_ID(N'tnenglish_dictation.dbo.dictation_lesson_topics',N'U') IS NULL THROW 51129,N'Thiếu bảng dictation_lesson_topics',1;
IF (SELECT COUNT_BIG(*) FROM tnenglish_dictation.dbo.dictation_lesson_topics WITH(TABLOCKX,HOLDLOCK))<>3 THROW 51129,N'Số hàng dictation.dictation_lesson_topics đã đổi',1;
-- Khóa độc quyền tnenglish_dictation.dbo.audio_quality_reviews; dừng nếu số hàng đã đổi so với kiểm kê, không mở rộng phạm vi.
IF OBJECT_ID(N'tnenglish_dictation.dbo.audio_quality_reviews',N'U') IS NULL THROW 51129,N'Thiếu bảng audio_quality_reviews',1;
IF (SELECT COUNT_BIG(*) FROM tnenglish_dictation.dbo.audio_quality_reviews WITH(TABLOCKX,HOLDLOCK))<>4 THROW 51129,N'Số hàng dictation.audio_quality_reviews đã đổi',1;
-- Khóa độc quyền tnenglish_dictation.dbo.content_classifications; dừng nếu số hàng đã đổi so với kiểm kê, không mở rộng phạm vi.
IF OBJECT_ID(N'tnenglish_dictation.dbo.content_classifications',N'U') IS NULL THROW 51129,N'Thiếu bảng content_classifications',1;
IF (SELECT COUNT_BIG(*) FROM tnenglish_dictation.dbo.content_classifications WITH(TABLOCKX,HOLDLOCK))<>4 THROW 51129,N'Số hàng dictation.content_classifications đã đổi',1;
-- Khóa độc quyền tnenglish_dictation.dbo.content_learning_goals; dừng nếu số hàng đã đổi so với kiểm kê, không mở rộng phạm vi.
IF OBJECT_ID(N'tnenglish_dictation.dbo.content_learning_goals',N'U') IS NULL THROW 51129,N'Thiếu bảng content_learning_goals',1;
IF (SELECT COUNT_BIG(*) FROM tnenglish_dictation.dbo.content_learning_goals WITH(TABLOCKX,HOLDLOCK))<>3 THROW 51129,N'Số hàng dictation.content_learning_goals đã đổi',1;
-- Khóa độc quyền tnenglish_dictation.dbo.content_classification_audit; dừng nếu số hàng đã đổi so với kiểm kê, không mở rộng phạm vi.
IF OBJECT_ID(N'tnenglish_dictation.dbo.content_classification_audit',N'U') IS NULL THROW 51129,N'Thiếu bảng content_classification_audit',1;
IF (SELECT COUNT_BIG(*) FROM tnenglish_dictation.dbo.content_classification_audit WITH(TABLOCKX,HOLDLOCK))<>1 THROW 51129,N'Số hàng dictation.content_classification_audit đã đổi',1;
-- Khóa độc quyền tnenglish_dictation.dbo.practice_content_links; dừng nếu số hàng đã đổi so với kiểm kê, không mở rộng phạm vi.
IF OBJECT_ID(N'tnenglish_dictation.dbo.practice_content_links',N'U') IS NULL THROW 51129,N'Thiếu bảng practice_content_links',1;
IF (SELECT COUNT_BIG(*) FROM tnenglish_dictation.dbo.practice_content_links WITH(TABLOCKX,HOLDLOCK))<>6 THROW 51129,N'Số hàng dictation.practice_content_links đã đổi',1;
-- Khóa độc quyền tnenglish_dictation.dbo.practice_content_versions; dừng nếu số hàng đã đổi so với kiểm kê, không mở rộng phạm vi.
IF OBJECT_ID(N'tnenglish_dictation.dbo.practice_content_versions',N'U') IS NULL THROW 51129,N'Thiếu bảng practice_content_versions',1;
IF (SELECT COUNT_BIG(*) FROM tnenglish_dictation.dbo.practice_content_versions WITH(TABLOCKX,HOLDLOCK))<>3 THROW 51129,N'Số hàng dictation.practice_content_versions đã đổi',1;
-- Khóa độc quyền tnenglish_shadowing.dbo.shadowing_lessons; dừng nếu số hàng đã đổi so với kiểm kê, không mở rộng phạm vi.
IF OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_lessons',N'U') IS NULL THROW 51129,N'Thiếu bảng shadowing_lessons',1;
IF (SELECT COUNT_BIG(*) FROM tnenglish_shadowing.dbo.shadowing_lessons WITH(TABLOCKX,HOLDLOCK))<>7 THROW 51129,N'Số hàng shadowing.shadowing_lessons đã đổi',1;
-- Khóa độc quyền tnenglish_shadowing.dbo.shadowing_sentences; dừng nếu số hàng đã đổi so với kiểm kê, không mở rộng phạm vi.
IF OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_sentences',N'U') IS NULL THROW 51129,N'Thiếu bảng shadowing_sentences',1;
IF (SELECT COUNT_BIG(*) FROM tnenglish_shadowing.dbo.shadowing_sentences WITH(TABLOCKX,HOLDLOCK))<>143 THROW 51129,N'Số hàng shadowing.shadowing_sentences đã đổi',1;
-- Khóa độc quyền tnenglish_shadowing.dbo.shadowing_attempts; dừng nếu số hàng đã đổi so với kiểm kê, không mở rộng phạm vi.
IF OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_attempts',N'U') IS NULL THROW 51129,N'Thiếu bảng shadowing_attempts',1;
IF (SELECT COUNT_BIG(*) FROM tnenglish_shadowing.dbo.shadowing_attempts WITH(TABLOCKX,HOLDLOCK))<>5 THROW 51129,N'Số hàng shadowing.shadowing_attempts đã đổi',1;
-- Khóa độc quyền tnenglish_shadowing.dbo.shadowing_catalog_audit; dừng nếu số hàng đã đổi so với kiểm kê, không mở rộng phạm vi.
IF OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_catalog_audit',N'U') IS NULL THROW 51129,N'Thiếu bảng shadowing_catalog_audit',1;
IF (SELECT COUNT_BIG(*) FROM tnenglish_shadowing.dbo.shadowing_catalog_audit WITH(TABLOCKX,HOLDLOCK))<>14 THROW 51129,N'Số hàng shadowing.shadowing_catalog_audit đã đổi',1;
-- Khóa độc quyền tnenglish_shadowing.dbo.audio_quality_reviews; dừng nếu số hàng đã đổi so với kiểm kê, không mở rộng phạm vi.
IF OBJECT_ID(N'tnenglish_shadowing.dbo.audio_quality_reviews',N'U') IS NULL THROW 51129,N'Thiếu bảng audio_quality_reviews',1;
IF (SELECT COUNT_BIG(*) FROM tnenglish_shadowing.dbo.audio_quality_reviews WITH(TABLOCKX,HOLDLOCK))<>0 THROW 51129,N'Số hàng shadowing.audio_quality_reviews đã đổi',1;
-- Khóa độc quyền tnenglish_shadowing.dbo.content_classifications; dừng nếu số hàng đã đổi so với kiểm kê, không mở rộng phạm vi.
IF OBJECT_ID(N'tnenglish_shadowing.dbo.content_classifications',N'U') IS NULL THROW 51129,N'Thiếu bảng content_classifications',1;
IF (SELECT COUNT_BIG(*) FROM tnenglish_shadowing.dbo.content_classifications WITH(TABLOCKX,HOLDLOCK))<>4 THROW 51129,N'Số hàng shadowing.content_classifications đã đổi',1;
-- Khóa độc quyền tnenglish_shadowing.dbo.content_learning_goals; dừng nếu số hàng đã đổi so với kiểm kê, không mở rộng phạm vi.
IF OBJECT_ID(N'tnenglish_shadowing.dbo.content_learning_goals',N'U') IS NULL THROW 51129,N'Thiếu bảng content_learning_goals',1;
IF (SELECT COUNT_BIG(*) FROM tnenglish_shadowing.dbo.content_learning_goals WITH(TABLOCKX,HOLDLOCK))<>4 THROW 51129,N'Số hàng shadowing.content_learning_goals đã đổi',1;
-- Khóa độc quyền tnenglish_shadowing.dbo.content_classification_audit; dừng nếu số hàng đã đổi so với kiểm kê, không mở rộng phạm vi.
IF OBJECT_ID(N'tnenglish_shadowing.dbo.content_classification_audit',N'U') IS NULL THROW 51129,N'Thiếu bảng content_classification_audit',1;
IF (SELECT COUNT_BIG(*) FROM tnenglish_shadowing.dbo.content_classification_audit WITH(TABLOCKX,HOLDLOCK))<>2 THROW 51129,N'Số hàng shadowing.content_classification_audit đã đổi',1;
-- Kiểm tra chính xác ID bài dictation, không nhận thêm bài mới ngoài phạm vi chốt.
IF EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.dictation_lessons WHERE id NOT IN(41,43,44,51)) THROW 51129,N'ID dictation ngoài phạm vi',1;
-- Băm toàn hàng bài dictation 41; dừng nếu đã sửa sau kiểm kê.
IF NOT EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.dictation_lessons l WHERE id=41 AND CONVERT(varchar(64),HASHBYTES('SHA2_256',(SELECT l.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER)),2)='61CDC382EAD615153C5D4781D19510944986B04486559CB79FBF582D16377FB0') THROW 51129,N'Bài dictation 41 đã đổi',1;
-- Băm toàn hàng bài dictation 43; dừng nếu đã sửa sau kiểm kê.
IF NOT EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.dictation_lessons l WHERE id=43 AND CONVERT(varchar(64),HASHBYTES('SHA2_256',(SELECT l.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER)),2)='30E426069098828594FE9E9490C6C0028AF43A50F6DC76D6F9089D80678AA7D2') THROW 51129,N'Bài dictation 43 đã đổi',1;
-- Băm toàn hàng bài dictation 44; dừng nếu đã sửa sau kiểm kê.
IF NOT EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.dictation_lessons l WHERE id=44 AND CONVERT(varchar(64),HASHBYTES('SHA2_256',(SELECT l.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER)),2)='A5E441077B914A1448D9932AD462B69438EAFBAA367E39E7083AF730359684E6') THROW 51129,N'Bài dictation 44 đã đổi',1;
-- Băm toàn hàng bài dictation 51; dừng nếu đã sửa sau kiểm kê.
IF NOT EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.dictation_lessons l WHERE id=51 AND CONVERT(varchar(64),HASHBYTES('SHA2_256',(SELECT l.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER)),2)='F26CCA4F97E9F99F8444F67FBA454AEF076B98D9005761460A7896FEB457219A') THROW 51129,N'Bài dictation 51 đã đổi',1;
-- Chặn phân loại ngoài loại/ID danh mục được cho phép; giữ dữ liệu loại khác.
IF EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.content_classifications WHERE UPPER(content_kind)<>'DICTATION' OR TRY_CONVERT(bigint,content_id) NOT IN(41,43,44,51) OR TRY_CONVERT(bigint,content_id) IS NULL) THROW 51129,N'Phân loại dictation ngoài phạm vi',1;
-- Kiểm tra chính xác ID bài shadowing, không nhận thêm bài mới ngoài phạm vi chốt.
IF EXISTS(SELECT 1 FROM tnenglish_shadowing.dbo.shadowing_lessons WHERE id NOT IN(41,43,46,47,48,49,50)) THROW 51129,N'ID shadowing ngoài phạm vi',1;
-- Băm toàn hàng bài shadowing 41; dừng nếu đã sửa sau kiểm kê.
IF NOT EXISTS(SELECT 1 FROM tnenglish_shadowing.dbo.shadowing_lessons l WHERE id=41 AND CONVERT(varchar(64),HASHBYTES('SHA2_256',(SELECT l.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER)),2)='7CB946C188AB134323FC61370EDDE14B35D2A16E5A0AD9281DE5A359F2572203') THROW 51129,N'Bài shadowing 41 đã đổi',1;
-- Băm toàn hàng bài shadowing 43; dừng nếu đã sửa sau kiểm kê.
IF NOT EXISTS(SELECT 1 FROM tnenglish_shadowing.dbo.shadowing_lessons l WHERE id=43 AND CONVERT(varchar(64),HASHBYTES('SHA2_256',(SELECT l.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER)),2)='30E0A07CFC7E152F89B065BB7A7F39968568CE2CD7B8F93F76478477DCDBE7CF') THROW 51129,N'Bài shadowing 43 đã đổi',1;
-- Băm toàn hàng bài shadowing 46; dừng nếu đã sửa sau kiểm kê.
IF NOT EXISTS(SELECT 1 FROM tnenglish_shadowing.dbo.shadowing_lessons l WHERE id=46 AND CONVERT(varchar(64),HASHBYTES('SHA2_256',(SELECT l.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER)),2)='EA49E5BA7B6E441386DFCFD169F3454F9CA6F8B208E89F6307507EA7966C7420') THROW 51129,N'Bài shadowing 46 đã đổi',1;
-- Băm toàn hàng bài shadowing 47; dừng nếu đã sửa sau kiểm kê.
IF NOT EXISTS(SELECT 1 FROM tnenglish_shadowing.dbo.shadowing_lessons l WHERE id=47 AND CONVERT(varchar(64),HASHBYTES('SHA2_256',(SELECT l.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER)),2)='EE9DD9CB971B9B42756FB6517FD7F1AD5AD3AA4A031A8A1C70DE511373A61871') THROW 51129,N'Bài shadowing 47 đã đổi',1;
-- Băm toàn hàng bài shadowing 48; dừng nếu đã sửa sau kiểm kê.
IF NOT EXISTS(SELECT 1 FROM tnenglish_shadowing.dbo.shadowing_lessons l WHERE id=48 AND CONVERT(varchar(64),HASHBYTES('SHA2_256',(SELECT l.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER)),2)='52D48DE1D84F8505C574FA460F36B64BD8743166B2A263D83FA13A444E3AD182') THROW 51129,N'Bài shadowing 48 đã đổi',1;
-- Băm toàn hàng bài shadowing 49; dừng nếu đã sửa sau kiểm kê.
IF NOT EXISTS(SELECT 1 FROM tnenglish_shadowing.dbo.shadowing_lessons l WHERE id=49 AND CONVERT(varchar(64),HASHBYTES('SHA2_256',(SELECT l.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER)),2)='C6AE5112B06EFA080EFF3987D4B18DA467065C1BDBD8B3497C24B925D5155803') THROW 51129,N'Bài shadowing 49 đã đổi',1;
-- Băm toàn hàng bài shadowing 50; dừng nếu đã sửa sau kiểm kê.
IF NOT EXISTS(SELECT 1 FROM tnenglish_shadowing.dbo.shadowing_lessons l WHERE id=50 AND CONVERT(varchar(64),HASHBYTES('SHA2_256',(SELECT l.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER)),2)='DE988B81CAB69F0499E10462C8DB2212615E36BA2E157400C417C4BEF7ED3066') THROW 51129,N'Bài shadowing 50 đã đổi',1;
-- Chặn phân loại ngoài loại/ID danh mục được cho phép; giữ dữ liệu loại khác.
IF EXISTS(SELECT 1 FROM tnenglish_shadowing.dbo.content_classifications WHERE UPPER(content_kind)<>'SHADOWING' OR TRY_CONVERT(bigint,content_id) NOT IN(41,43,46,47,48,49,50) OR TRY_CONVERT(bigint,content_id) IS NULL) THROW 51129,N'Phân loại shadowing ngoài phạm vi',1;
-- Kiểm tra số câu bài dictation 41 để không xóa sai cấu trúc sau kiểm kê.
IF (SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_sentences WHERE lesson_id=41)<>16 THROW 51129,N'Số câu dictation 41 đã đổi',1;
-- Kiểm tra số câu bài dictation 43 để không xóa sai cấu trúc sau kiểm kê.
IF (SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_sentences WHERE lesson_id=43)<>16 THROW 51129,N'Số câu dictation 43 đã đổi',1;
-- Kiểm tra số câu bài dictation 44 để không xóa sai cấu trúc sau kiểm kê.
IF (SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_sentences WHERE lesson_id=44)<>13 THROW 51129,N'Số câu dictation 44 đã đổi',1;
-- Kiểm tra số câu bài dictation 51 để không xóa sai cấu trúc sau kiểm kê.
IF (SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_sentences WHERE lesson_id=51)<>19 THROW 51129,N'Số câu dictation 51 đã đổi',1;
-- Kiểm tra số câu bài shadowing 41 để không xóa sai cấu trúc sau kiểm kê.
IF (SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_sentences WHERE lesson_id=41)<>16 THROW 51129,N'Số câu shadowing 41 đã đổi',1;
-- Kiểm tra số câu bài shadowing 43 để không xóa sai cấu trúc sau kiểm kê.
IF (SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_sentences WHERE lesson_id=43)<>16 THROW 51129,N'Số câu shadowing 43 đã đổi',1;
-- Kiểm tra số câu bài shadowing 46 để không xóa sai cấu trúc sau kiểm kê.
IF (SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_sentences WHERE lesson_id=46)<>32 THROW 51129,N'Số câu shadowing 46 đã đổi',1;
-- Kiểm tra số câu bài shadowing 47 để không xóa sai cấu trúc sau kiểm kê.
IF (SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_sentences WHERE lesson_id=47)<>30 THROW 51129,N'Số câu shadowing 47 đã đổi',1;
-- Kiểm tra số câu bài shadowing 48 để không xóa sai cấu trúc sau kiểm kê.
IF (SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_sentences WHERE lesson_id=48)<>13 THROW 51129,N'Số câu shadowing 48 đã đổi',1;
-- Kiểm tra số câu bài shadowing 49 để không xóa sai cấu trúc sau kiểm kê.
IF (SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_sentences WHERE lesson_id=49)<>19 THROW 51129,N'Số câu shadowing 49 đã đổi',1;
-- Kiểm tra số câu bài shadowing 50 để không xóa sai cấu trúc sau kiểm kê.
IF (SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_sentences WHERE lesson_id=50)<>17 THROW 51129,N'Số câu shadowing 50 đã đổi',1;
-- Chặn lịch sử/câu mồ côi hoặc trỏ chéo; không dùng xóa toàn bảng để che dữ liệu không xác định.
IF EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.dictation_sentences s LEFT JOIN tnenglish_dictation.dbo.dictation_lessons l ON l.id=s.lesson_id WHERE l.id IS NULL) THROW 51129,N'Câu Dictation mồ côi',1;
IF EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.dictation_results r LEFT JOIN tnenglish_dictation.dbo.dictation_sentences s ON s.id=r.sentence_id WHERE s.id IS NULL) THROW 51129,N'Kết quả Dictation mồ côi',1;
IF EXISTS(SELECT 1 FROM tnenglish_shadowing.dbo.shadowing_sentences s LEFT JOIN tnenglish_shadowing.dbo.shadowing_lessons l ON l.id=s.lesson_id WHERE l.id IS NULL) THROW 51129,N'Câu Shadowing mồ côi',1;
IF EXISTS(SELECT 1 FROM tnenglish_shadowing.dbo.shadowing_attempts a LEFT JOIN tnenglish_shadowing.dbo.shadowing_sentences s ON s.id=a.sentence_id LEFT JOIN tnenglish_shadowing.dbo.shadowing_lessons l ON l.id=a.lesson_id WHERE l.id IS NULL OR s.id IS NULL OR s.lesson_id<>a.lesson_id) THROW 51129,N'Lượt Shadowing trỏ chéo/mồ côi',1;
-- Xác nhận bản immutable e180a67a-d6cc-4fbc-ae30-04e455f194c1 và hash; không xóa nội dung phiên bản đã thay đổi.
IF NOT EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.practice_content_versions WHERE id='e180a67a-d6cc-4fbc-ae30-04e455f194c1' AND origin_module='dictation' AND origin_lesson_id=51 AND CONVERT(varchar(64),HASHBYTES('SHA2_256',CONVERT(varbinary(max),payload)),2)='55AE8D5E35442A122242A6BD7294A60EE692DE4AEDD923E8F31880ADC01F6A18') THROW 51129,N'Phiên bản chia sẻ đã đổi',1;
-- Xác nhận bản immutable 2fdd090a-146d-4725-a478-05dbf954ca96 và hash; không xóa nội dung phiên bản đã thay đổi.
IF NOT EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.practice_content_versions WHERE id='2fdd090a-146d-4725-a478-05dbf954ca96' AND origin_module='dictation' AND origin_lesson_id=41 AND CONVERT(varchar(64),HASHBYTES('SHA2_256',CONVERT(varbinary(max),payload)),2)='DDADBA38C3C9E715693DDECAC623BD83F26F8237C03AF343C3766CE9DBF4B643') THROW 51129,N'Phiên bản chia sẻ đã đổi',1;
-- Xác nhận bản immutable 7cfce348-8bfe-4eaa-8d3c-9983f849d6fd và hash; không xóa nội dung phiên bản đã thay đổi.
IF NOT EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.practice_content_versions WHERE id='7cfce348-8bfe-4eaa-8d3c-9983f849d6fd' AND origin_module='dictation' AND origin_lesson_id=44 AND CONVERT(varchar(64),HASHBYTES('SHA2_256',CONVERT(varbinary(max),payload)),2)='1F5F1C72F4FAC5C0C0269532D22264E0051B82E245309CF7288005BC6CF84D66') THROW 51129,N'Phiên bản chia sẻ đã đổi',1;
-- Registry chỉ được chứa các liên kết đúng bài đang xóa; không đụng liên kết ngoài hai danh mục.
IF EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.practice_content_links WHERE NOT ((module='dictation' AND lesson_id IN(41,43,44,51)) OR (module='shadowing' AND lesson_id IN(41,43,46,47,48,49,50)))) THROW 51129,N'Registry ngoài phạm vi',1;
-- Chốt số lượng/checksum các dữ liệu phải bảo toàn ngay trước thao tác, không sao lưu nội dung.
DECLARE @personal_n bigint,@personal_c int,@ops_n bigint,@ops_c int,@usage_n bigint,@usage_c int,@dt_n bigint,@dt_c int,@st_n bigint,@st_c int;
SELECT @personal_n=COUNT_BIG(*),@personal_c=CHECKSUM_AGG(BINARY_CHECKSUM(*)) FROM tnenglish_shadowing.dbo.personal_media WITH(HOLDLOCK);
SELECT @ops_n=COUNT_BIG(*),@ops_c=CHECKSUM_AGG(BINARY_CHECKSUM(*)) FROM tnenglish_shadowing.dbo.personal_media_operations WITH(HOLDLOCK);
SELECT @usage_n=COUNT_BIG(*),@usage_c=CHECKSUM_AGG(BINARY_CHECKSUM(*)) FROM tnenglish_shadowing.dbo.personal_media_usage WITH(HOLDLOCK);
SELECT @dt_n=COUNT_BIG(*),@dt_c=CHECKSUM_AGG(BINARY_CHECKSUM(*)) FROM tnenglish_dictation.dbo.module_topics WITH(HOLDLOCK);
SELECT @st_n=COUNT_BIG(*),@st_c=CHECKSUM_AGG(BINARY_CHECKSUM(*)) FROM tnenglish_shadowing.dbo.module_topics WITH(HOLDLOCK);
IF @personal_n<>4 THROW 51129,N'Số bài cá nhân đã đổi: dừng kiểm tra',1;
-- Xóa phân loại/mục tiêu/audit gắn đúng loại và ID bài danh mục dictation; giữ định nghĩa mục tiêu/chủ đề.
DELETE FROM tnenglish_dictation.dbo.content_classification_audit WHERE UPPER(content_kind)='DICTATION' AND TRY_CONVERT(bigint,content_id) IN(41,43,44,51);
-- Xóa phân loại/mục tiêu/audit gắn đúng loại và ID bài danh mục dictation; giữ định nghĩa mục tiêu/chủ đề.
DELETE FROM tnenglish_dictation.dbo.content_learning_goals WHERE UPPER(content_kind)='DICTATION' AND TRY_CONVERT(bigint,content_id) IN(41,43,44,51);
-- Xóa phân loại/mục tiêu/audit gắn đúng loại và ID bài danh mục dictation; giữ định nghĩa mục tiêu/chủ đề.
DELETE FROM tnenglish_dictation.dbo.content_classifications WHERE UPPER(content_kind)='DICTATION' AND TRY_CONVERT(bigint,content_id) IN(41,43,44,51);
-- Khóa chính xác4review, gồm2review mồ côi bài Dictation50; hash phải khớp, không nhận review mới.
IF EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.dictation_lessons WHERE id=50) THROW 51129,N'Dictation50 xuất hiện lại: dừng',1;
-- Nhận dạng review1 của bài50 bằng hash, không xuất hoặc sao lưu nội dung.
IF NOT EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.audio_quality_reviews r WHERE id=1 AND lesson_id=50 AND CONVERT(varchar(64),HASHBYTES('SHA2_256',(SELECT r.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER)),2)='7CFC2536AED23FFE17C40CCCA8AF5C670C1EDD24F5D0FED92F071EEFC2A3ACAD') THROW 51129,N'Review đã thay đổi',1;
-- Nhận dạng review2 của bài51 bằng hash, không xuất hoặc sao lưu nội dung.
IF NOT EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.audio_quality_reviews r WHERE id=2 AND lesson_id=51 AND CONVERT(varchar(64),HASHBYTES('SHA2_256',(SELECT r.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER)),2)='FD843A6B8103BF9DF98FD07007730A4BD3F13D8E1F37D3BB18FB40A616CA24F0') THROW 51129,N'Review đã thay đổi',1;
-- Nhận dạng review3 của bài51 bằng hash, không xuất hoặc sao lưu nội dung.
IF NOT EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.audio_quality_reviews r WHERE id=3 AND lesson_id=51 AND CONVERT(varchar(64),HASHBYTES('SHA2_256',(SELECT r.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER)),2)='9E586626D4E2673015BDBD57051144043C35E7EB0F014A7396217257596A6ACE') THROW 51129,N'Review đã thay đổi',1;
-- Nhận dạng review4 của bài50 bằng hash, không xuất hoặc sao lưu nội dung.
IF NOT EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.audio_quality_reviews r WHERE id=4 AND lesson_id=50 AND CONVERT(varchar(64),HASHBYTES('SHA2_256',(SELECT r.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER)),2)='5CA8F1158087C0F0131C4BCEB12B6ADC5C1A5826313CC13D6EB60D5BF628FCD2') THROW 51129,N'Review đã thay đổi',1;
-- Xóa đúng4review danh mục đã nhận dạng, gồm lịch sử mồ côi; giữ mọi dữ liệu cá nhân.
DELETE FROM tnenglish_dictation.dbo.audio_quality_reviews WHERE id IN(1,2,3,4);
IF @@ROWCOUNT<>4 THROW 51129,N'Số review xóa không đúng',1;
-- Xóa dictation_lesson_topics chỉ gắn các bài dictation đã chốt; không xóa chủ đề hay cấu hình.
DELETE FROM tnenglish_dictation.dbo.dictation_lesson_topics WHERE lesson_id IN(41,43,44,51);
-- Xóa phân loại/mục tiêu/audit gắn đúng loại và ID bài danh mục shadowing; giữ định nghĩa mục tiêu/chủ đề.
DELETE FROM tnenglish_shadowing.dbo.content_classification_audit WHERE UPPER(content_kind)='SHADOWING' AND TRY_CONVERT(bigint,content_id) IN(41,43,46,47,48,49,50);
-- Xóa phân loại/mục tiêu/audit gắn đúng loại và ID bài danh mục shadowing; giữ định nghĩa mục tiêu/chủ đề.
DELETE FROM tnenglish_shadowing.dbo.content_learning_goals WHERE UPPER(content_kind)='SHADOWING' AND TRY_CONVERT(bigint,content_id) IN(41,43,46,47,48,49,50);
-- Xóa phân loại/mục tiêu/audit gắn đúng loại và ID bài danh mục shadowing; giữ định nghĩa mục tiêu/chủ đề.
DELETE FROM tnenglish_shadowing.dbo.content_classifications WHERE UPPER(content_kind)='SHADOWING' AND TRY_CONVERT(bigint,content_id) IN(41,43,46,47,48,49,50);
-- Xóa audio_quality_reviews chỉ gắn các bài shadowing đã chốt; không xóa chủ đề hay cấu hình.
DELETE FROM tnenglish_shadowing.dbo.audio_quality_reviews WHERE lesson_id IN(41,43,46,47,48,49,50);
-- Xóa shadowing_catalog_audit chỉ gắn các bài shadowing đã chốt; không xóa chủ đề hay cấu hình.
DELETE FROM tnenglish_shadowing.dbo.shadowing_catalog_audit WHERE lesson_id IN(41,43,46,47,48,49,50);
-- Xóa kết quả Dictation của đúng câu/bài trước khi xóa câu; số lượng kiểm kê là 8.
DELETE r FROM tnenglish_dictation.dbo.dictation_results r JOIN tnenglish_dictation.dbo.dictation_sentences s ON s.id=r.sentence_id WHERE s.lesson_id IN(41,43,44,51);
IF @@ROWCOUNT<>8 THROW 51129,N'Số kết quả Dictation xóa không đúng',1;
-- Xóa 5 lượt Shadowing của đúng bài; lỗi chéo/mồ côi đã bị chặn ở trên.
DELETE FROM tnenglish_shadowing.dbo.shadowing_attempts WHERE lesson_id IN(41,43,46,47,48,49,50);
IF @@ROWCOUNT<>5 THROW 51129,N'Số lượt Shadowing xóa không đúng',1;
-- Xóa 6 liên kết immutable trước 3 phiên bản; không chạm mutex hoặc file vault trong transaction SQL.
DELETE FROM tnenglish_dictation.dbo.practice_content_links WHERE (module='dictation' AND lesson_id IN(41,43,44,51)) OR (module='shadowing' AND lesson_id IN(41,43,46,47,48,49,50));
IF @@ROWCOUNT<>6 THROW 51129,N'Số liên kết chia sẻ không đúng',1;
DELETE FROM tnenglish_dictation.dbo.practice_content_versions WHERE id IN('e180a67a-d6cc-4fbc-ae30-04e455f194c1','2fdd090a-146d-4725-a478-05dbf954ca96','7cfce348-8bfe-4eaa-8d3c-9983f849d6fd');
IF @@ROWCOUNT<>3 THROW 51129,N'Số phiên bản chia sẻ không đúng',1;
-- Xóa câu con rồi bài cha theo ID đã chốt, giữ nguyên identity để không tái sử dụng ID cũ.
DELETE FROM tnenglish_dictation.dbo.dictation_sentences WHERE lesson_id IN(41,43,44,51);
IF @@ROWCOUNT<>64 THROW 51129,N'Số câu Dictation xóa không đúng',1;
DELETE FROM tnenglish_shadowing.dbo.shadowing_sentences WHERE lesson_id IN(41,43,46,47,48,49,50);
IF @@ROWCOUNT<>143 THROW 51129,N'Số câu Shadowing xóa không đúng',1;
DELETE FROM tnenglish_dictation.dbo.dictation_lessons WHERE id IN(41,43,44,51);
IF @@ROWCOUNT<>4 THROW 51129,N'Số bài Dictation xóa không đúng',1;
DELETE FROM tnenglish_shadowing.dbo.shadowing_lessons WHERE id IN(41,43,46,47,48,49,50);
IF @@ROWCOUNT<>7 THROW 51129,N'Số bài Shadowing xóa không đúng',1;
-- Xác minh bảng phạm vi dictation.dictation_lessons trống ngay trong transaction trước COMMIT.
IF EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.dictation_lessons) THROW 51129,N'Còn dữ liệu dictation.dictation_lessons: rollback',1;
-- Xác minh bảng phạm vi dictation.dictation_sentences trống ngay trong transaction trước COMMIT.
IF EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.dictation_sentences) THROW 51129,N'Còn dữ liệu dictation.dictation_sentences: rollback',1;
-- Xác minh bảng phạm vi dictation.dictation_results trống ngay trong transaction trước COMMIT.
IF EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.dictation_results) THROW 51129,N'Còn dữ liệu dictation.dictation_results: rollback',1;
-- Xác minh bảng phạm vi dictation.dictation_lesson_topics trống ngay trong transaction trước COMMIT.
IF EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.dictation_lesson_topics) THROW 51129,N'Còn dữ liệu dictation.dictation_lesson_topics: rollback',1;
-- Xác minh bảng phạm vi dictation.audio_quality_reviews trống ngay trong transaction trước COMMIT.
IF EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.audio_quality_reviews) THROW 51129,N'Còn dữ liệu dictation.audio_quality_reviews: rollback',1;
-- Xác minh bảng phạm vi dictation.content_classifications trống ngay trong transaction trước COMMIT.
IF EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.content_classifications) THROW 51129,N'Còn dữ liệu dictation.content_classifications: rollback',1;
-- Xác minh bảng phạm vi dictation.content_learning_goals trống ngay trong transaction trước COMMIT.
IF EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.content_learning_goals) THROW 51129,N'Còn dữ liệu dictation.content_learning_goals: rollback',1;
-- Xác minh bảng phạm vi dictation.content_classification_audit trống ngay trong transaction trước COMMIT.
IF EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.content_classification_audit) THROW 51129,N'Còn dữ liệu dictation.content_classification_audit: rollback',1;
-- Xác minh bảng phạm vi dictation.practice_content_links trống ngay trong transaction trước COMMIT.
IF EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.practice_content_links) THROW 51129,N'Còn dữ liệu dictation.practice_content_links: rollback',1;
-- Xác minh bảng phạm vi dictation.practice_content_versions trống ngay trong transaction trước COMMIT.
IF EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.practice_content_versions) THROW 51129,N'Còn dữ liệu dictation.practice_content_versions: rollback',1;
-- Xác minh bảng phạm vi shadowing.shadowing_lessons trống ngay trong transaction trước COMMIT.
IF EXISTS(SELECT 1 FROM tnenglish_shadowing.dbo.shadowing_lessons) THROW 51129,N'Còn dữ liệu shadowing.shadowing_lessons: rollback',1;
-- Xác minh bảng phạm vi shadowing.shadowing_sentences trống ngay trong transaction trước COMMIT.
IF EXISTS(SELECT 1 FROM tnenglish_shadowing.dbo.shadowing_sentences) THROW 51129,N'Còn dữ liệu shadowing.shadowing_sentences: rollback',1;
-- Xác minh bảng phạm vi shadowing.shadowing_attempts trống ngay trong transaction trước COMMIT.
IF EXISTS(SELECT 1 FROM tnenglish_shadowing.dbo.shadowing_attempts) THROW 51129,N'Còn dữ liệu shadowing.shadowing_attempts: rollback',1;
-- Xác minh bảng phạm vi shadowing.shadowing_catalog_audit trống ngay trong transaction trước COMMIT.
IF EXISTS(SELECT 1 FROM tnenglish_shadowing.dbo.shadowing_catalog_audit) THROW 51129,N'Còn dữ liệu shadowing.shadowing_catalog_audit: rollback',1;
-- Xác minh bảng phạm vi shadowing.audio_quality_reviews trống ngay trong transaction trước COMMIT.
IF EXISTS(SELECT 1 FROM tnenglish_shadowing.dbo.audio_quality_reviews) THROW 51129,N'Còn dữ liệu shadowing.audio_quality_reviews: rollback',1;
-- Xác minh bảng phạm vi shadowing.content_classifications trống ngay trong transaction trước COMMIT.
IF EXISTS(SELECT 1 FROM tnenglish_shadowing.dbo.content_classifications) THROW 51129,N'Còn dữ liệu shadowing.content_classifications: rollback',1;
-- Xác minh bảng phạm vi shadowing.content_learning_goals trống ngay trong transaction trước COMMIT.
IF EXISTS(SELECT 1 FROM tnenglish_shadowing.dbo.content_learning_goals) THROW 51129,N'Còn dữ liệu shadowing.content_learning_goals: rollback',1;
-- Xác minh bảng phạm vi shadowing.content_classification_audit trống ngay trong transaction trước COMMIT.
IF EXISTS(SELECT 1 FROM tnenglish_shadowing.dbo.content_classification_audit) THROW 51129,N'Còn dữ liệu shadowing.content_classification_audit: rollback',1;
-- Xác minh shadowing.personal_media được bảo toàn; bất kỳ thay đổi trong transaction đều rollback.
IF (SELECT COUNT_BIG(*) FROM tnenglish_shadowing.dbo.personal_media)<>@personal_n OR ISNULL((SELECT CHECKSUM_AGG(BINARY_CHECKSUM(*)) FROM tnenglish_shadowing.dbo.personal_media),0)<>ISNULL(@personal_c,0) THROW 51129,N'Dữ liệu cần giữ đã đổi: shadowing.personal_media',1;
-- Xác minh shadowing.personal_media_operations được bảo toàn; bất kỳ thay đổi trong transaction đều rollback.
IF (SELECT COUNT_BIG(*) FROM tnenglish_shadowing.dbo.personal_media_operations)<>@ops_n OR ISNULL((SELECT CHECKSUM_AGG(BINARY_CHECKSUM(*)) FROM tnenglish_shadowing.dbo.personal_media_operations),0)<>ISNULL(@ops_c,0) THROW 51129,N'Dữ liệu cần giữ đã đổi: shadowing.personal_media_operations',1;
-- Xác minh shadowing.personal_media_usage được bảo toàn; bất kỳ thay đổi trong transaction đều rollback.
IF (SELECT COUNT_BIG(*) FROM tnenglish_shadowing.dbo.personal_media_usage)<>@usage_n OR ISNULL((SELECT CHECKSUM_AGG(BINARY_CHECKSUM(*)) FROM tnenglish_shadowing.dbo.personal_media_usage),0)<>ISNULL(@usage_c,0) THROW 51129,N'Dữ liệu cần giữ đã đổi: shadowing.personal_media_usage',1;
-- Xác minh dictation.module_topics được bảo toàn; bất kỳ thay đổi trong transaction đều rollback.
IF (SELECT COUNT_BIG(*) FROM tnenglish_dictation.dbo.module_topics)<>@dt_n OR ISNULL((SELECT CHECKSUM_AGG(BINARY_CHECKSUM(*)) FROM tnenglish_dictation.dbo.module_topics),0)<>ISNULL(@dt_c,0) THROW 51129,N'Dữ liệu cần giữ đã đổi: dictation.module_topics',1;
-- Xác minh shadowing.module_topics được bảo toàn; bất kỳ thay đổi trong transaction đều rollback.
IF (SELECT COUNT_BIG(*) FROM tnenglish_shadowing.dbo.module_topics)<>@st_n OR ISNULL((SELECT CHECKSUM_AGG(BINARY_CHECKSUM(*)) FROM tnenglish_shadowing.dbo.module_topics),0)<>ISNULL(@st_c,0) THROW 51129,N'Dữ liệu cần giữ đã đổi: shadowing.module_topics',1;
-- Chỉ COMMIT khi mọi chốt xóa/bảo toàn đều đúng; không tạo pre-image mới.
COMMIT TRAN;
END TRY
BEGIN CATCH
 IF @@TRANCOUNT>0 ROLLBACK TRAN;
 THROW;
END CATCH;
-- Kết quả xác minh sau commit; danh mục và lịch sử đều phải 0, thư viện cá nhân phải còn 4.
SELECT 'dictation' module,(SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_lessons) lessons,(SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_sentences) sentences,(SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_results) history;
SELECT 'shadowing' module,(SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_lessons) lessons,(SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_sentences) sentences,(SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_attempts) history;
SELECT 'shared_registry' kind,(SELECT COUNT(*) FROM tnenglish_dictation.dbo.practice_content_links) links,(SELECT COUNT(*) FROM tnenglish_dictation.dbo.practice_content_versions) versions;
SELECT 'preserved_personal' kind,COUNT(*) media FROM tnenglish_shadowing.dbo.personal_media;
