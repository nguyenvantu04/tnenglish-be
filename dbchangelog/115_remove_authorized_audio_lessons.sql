/* Xóa theo xác nhận chủ dự án: Dictation 46, Shadowing 44, đúng 1 kết quả và 9 lượt thu.
BREAKING: xóa vĩnh viễn hai bài và lịch sử được chỉ định. KHÔNG xóa Dictation 44.
Pre-image nằm trong bảng zz_audio115_* của từng DB; giữ file media vật lý để có thể khôi phục.
Không sửa snapshot migration cũ, người dùng, chủ đề hay số liệu thời gian học tổng hợp.
Khôi phục: chạy file này trên cùng connection sau EXEC sys.sp_set_session_context @key=N'audio115_restore',@value=1;
Trước khôi phục dừng ghi hai service; từ chối nếu ID bài đã tồn tại; chèn cha trước con, giữ identity.
*/
SET NOCOUNT ON; SET XACT_ABORT ON;
BEGIN TRY
BEGIN TRAN;
DECLARE @restore bit=COALESCE(TRY_CONVERT(bit,SESSION_CONTEXT(N'audio115_restore')),0);
IF @restore=0
BEGIN
-- Khóa các bài và lịch sử; dừng nếu số lượng hoặc trạng thái đã đổi sau khi chủ dự án xác nhận.
IF NOT EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.dictation_lessons WITH(UPDLOCK,HOLDLOCK) WHERE id=46 AND status='DRAFT' AND title LIKE N'Job Interview in English%' AND audio_url='dictation/46/full.mp3') THROW 51115,N'Sai nhận dạng Dictation 46',1;
IF NOT EXISTS(SELECT 1 FROM tnenglish_shadowing.dbo.shadowing_lessons WITH(UPDLOCK,HOLDLOCK) WHERE id=44 AND status='DRAFT' AND source_dictation_id=44 AND title LIKE N'Daily Dictation 3%') THROW 51115,N'Sai nhận dạng Shadowing 44',1;
IF (SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_results WITH(UPDLOCK,HOLDLOCK) WHERE sentence_id IN(SELECT id FROM tnenglish_dictation.dbo.dictation_sentences WITH(UPDLOCK,HOLDLOCK) WHERE lesson_id=46))<>1 THROW 51115,N'Số kết quả Dictation thay đổi',1;
IF (SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_attempts WITH(UPDLOCK,HOLDLOCK) WHERE lesson_id=44 OR sentence_id IN(SELECT id FROM tnenglish_shadowing.dbo.shadowing_sentences WITH(UPDLOCK,HOLDLOCK) WHERE lesson_id=44))<>9 THROW 51115,N'Số lượt Shadowing thay đổi',1;
-- Không mở rộng phạm vi nếu có lịch sử trỏ chéo hoặc số câu thay đổi.
IF EXISTS(SELECT 1 FROM tnenglish_shadowing.dbo.shadowing_attempts WHERE (lesson_id<>44 AND sentence_id IN(SELECT id FROM tnenglish_shadowing.dbo.shadowing_sentences WHERE lesson_id=44)) OR (lesson_id=44 AND sentence_id NOT IN(SELECT id FROM tnenglish_shadowing.dbo.shadowing_sentences WHERE lesson_id=44))) THROW 51115,N'Lịch sử trỏ chéo ngoài phạm vi',1;
IF (SELECT COUNT(*) FROM tnenglish_dictation.dbo.dictation_sentences WHERE lesson_id=46)<>47 OR (SELECT COUNT(*) FROM tnenglish_shadowing.dbo.shadowing_sentences WHERE lesson_id=44)<>13 THROW 51115,N'Số câu đã thay đổi',1;
-- Sao lưu đầy đủ cột của dictation_lessons, chỉ hàng thuộc phạm vi được phép; không ghi đè pre-image.
IF OBJECT_ID(N'tnenglish_dictation.dbo.zz_audio115_dictation_lessons',N'U') IS NOT NULL THROW 51115,N'Pre-image đã tồn tại: dừng để không ghi đè',1;
SELECT s.* INTO tnenglish_dictation.dbo.zz_audio115_dictation_lessons FROM tnenglish_dictation.dbo.dictation_lessons s CROSS JOIN (SELECT 1 n) q WHERE id=46;
-- Sao lưu đầy đủ cột của dictation_sentences, chỉ hàng thuộc phạm vi được phép; không ghi đè pre-image.
IF OBJECT_ID(N'tnenglish_dictation.dbo.zz_audio115_dictation_sentences',N'U') IS NOT NULL THROW 51115,N'Pre-image đã tồn tại: dừng để không ghi đè',1;
SELECT s.* INTO tnenglish_dictation.dbo.zz_audio115_dictation_sentences FROM tnenglish_dictation.dbo.dictation_sentences s CROSS JOIN (SELECT 1 n) q WHERE lesson_id=46;
-- Sao lưu đầy đủ cột của dictation_results, chỉ hàng thuộc phạm vi được phép; không ghi đè pre-image.
IF OBJECT_ID(N'tnenglish_dictation.dbo.zz_audio115_dictation_results',N'U') IS NOT NULL THROW 51115,N'Pre-image đã tồn tại: dừng để không ghi đè',1;
SELECT s.* INTO tnenglish_dictation.dbo.zz_audio115_dictation_results FROM tnenglish_dictation.dbo.dictation_results s CROSS JOIN (SELECT 1 n) q WHERE sentence_id IN (SELECT id FROM tnenglish_dictation.dbo.dictation_sentences WHERE lesson_id=46);
-- Sao lưu đầy đủ cột của dictation_lesson_topics, chỉ hàng thuộc phạm vi được phép; không ghi đè pre-image.
IF OBJECT_ID(N'tnenglish_dictation.dbo.zz_audio115_dictation_lesson_topics',N'U') IS NOT NULL THROW 51115,N'Pre-image đã tồn tại: dừng để không ghi đè',1;
SELECT s.* INTO tnenglish_dictation.dbo.zz_audio115_dictation_lesson_topics FROM tnenglish_dictation.dbo.dictation_lesson_topics s CROSS JOIN (SELECT 1 n) q WHERE lesson_id=46;
-- Sao lưu đầy đủ cột của audio_quality_reviews, chỉ hàng thuộc phạm vi được phép; không ghi đè pre-image.
IF OBJECT_ID(N'tnenglish_dictation.dbo.zz_audio115_audio_quality_reviews',N'U') IS NOT NULL THROW 51115,N'Pre-image đã tồn tại: dừng để không ghi đè',1;
SELECT s.* INTO tnenglish_dictation.dbo.zz_audio115_audio_quality_reviews FROM tnenglish_dictation.dbo.audio_quality_reviews s CROSS JOIN (SELECT 1 n) q WHERE lesson_id=46;
-- Sao lưu đầy đủ cột của content_classifications, chỉ hàng thuộc phạm vi được phép; không ghi đè pre-image.
IF OBJECT_ID(N'tnenglish_dictation.dbo.zz_audio115_content_classifications',N'U') IS NOT NULL THROW 51115,N'Pre-image đã tồn tại: dừng để không ghi đè',1;
SELECT s.* INTO tnenglish_dictation.dbo.zz_audio115_content_classifications FROM tnenglish_dictation.dbo.content_classifications s CROSS JOIN (SELECT 1 n) q WHERE content_kind='dictation' AND content_id='46';
-- Sao lưu đầy đủ cột của content_learning_goals, chỉ hàng thuộc phạm vi được phép; không ghi đè pre-image.
IF OBJECT_ID(N'tnenglish_dictation.dbo.zz_audio115_content_learning_goals',N'U') IS NOT NULL THROW 51115,N'Pre-image đã tồn tại: dừng để không ghi đè',1;
SELECT s.* INTO tnenglish_dictation.dbo.zz_audio115_content_learning_goals FROM tnenglish_dictation.dbo.content_learning_goals s CROSS JOIN (SELECT 1 n) q WHERE content_kind='dictation' AND content_id='46';
-- Sao lưu đầy đủ cột của content_classification_audit, chỉ hàng thuộc phạm vi được phép; không ghi đè pre-image.
IF OBJECT_ID(N'tnenglish_dictation.dbo.zz_audio115_content_classification_audit',N'U') IS NOT NULL THROW 51115,N'Pre-image đã tồn tại: dừng để không ghi đè',1;
SELECT s.* INTO tnenglish_dictation.dbo.zz_audio115_content_classification_audit FROM tnenglish_dictation.dbo.content_classification_audit s CROSS JOIN (SELECT 1 n) q WHERE content_kind='dictation' AND content_id='46';
-- Sao lưu đầy đủ cột của shadowing_lessons, chỉ hàng thuộc phạm vi được phép; không ghi đè pre-image.
IF OBJECT_ID(N'tnenglish_shadowing.dbo.zz_audio115_shadowing_lessons',N'U') IS NOT NULL THROW 51115,N'Pre-image đã tồn tại: dừng để không ghi đè',1;
SELECT s.* INTO tnenglish_shadowing.dbo.zz_audio115_shadowing_lessons FROM tnenglish_shadowing.dbo.shadowing_lessons s CROSS JOIN (SELECT 1 n) q WHERE id=44;
-- Sao lưu đầy đủ cột của shadowing_sentences, chỉ hàng thuộc phạm vi được phép; không ghi đè pre-image.
IF OBJECT_ID(N'tnenglish_shadowing.dbo.zz_audio115_shadowing_sentences',N'U') IS NOT NULL THROW 51115,N'Pre-image đã tồn tại: dừng để không ghi đè',1;
SELECT s.* INTO tnenglish_shadowing.dbo.zz_audio115_shadowing_sentences FROM tnenglish_shadowing.dbo.shadowing_sentences s CROSS JOIN (SELECT 1 n) q WHERE lesson_id=44;
-- Sao lưu đầy đủ cột của shadowing_attempts, chỉ hàng thuộc phạm vi được phép; không ghi đè pre-image.
IF OBJECT_ID(N'tnenglish_shadowing.dbo.zz_audio115_shadowing_attempts',N'U') IS NOT NULL THROW 51115,N'Pre-image đã tồn tại: dừng để không ghi đè',1;
SELECT s.* INTO tnenglish_shadowing.dbo.zz_audio115_shadowing_attempts FROM tnenglish_shadowing.dbo.shadowing_attempts s CROSS JOIN (SELECT 1 n) q WHERE lesson_id=44 OR sentence_id IN (SELECT id FROM tnenglish_shadowing.dbo.shadowing_sentences WHERE lesson_id=44);
-- Sao lưu đầy đủ cột của shadowing_catalog_audit, chỉ hàng thuộc phạm vi được phép; không ghi đè pre-image.
IF OBJECT_ID(N'tnenglish_shadowing.dbo.zz_audio115_shadowing_catalog_audit',N'U') IS NOT NULL THROW 51115,N'Pre-image đã tồn tại: dừng để không ghi đè',1;
SELECT s.* INTO tnenglish_shadowing.dbo.zz_audio115_shadowing_catalog_audit FROM tnenglish_shadowing.dbo.shadowing_catalog_audit s CROSS JOIN (SELECT 1 n) q WHERE lesson_id=44;
-- Sao lưu đầy đủ cột của audio_quality_reviews, chỉ hàng thuộc phạm vi được phép; không ghi đè pre-image.
IF OBJECT_ID(N'tnenglish_shadowing.dbo.zz_audio115_audio_quality_reviews',N'U') IS NOT NULL THROW 51115,N'Pre-image đã tồn tại: dừng để không ghi đè',1;
SELECT s.* INTO tnenglish_shadowing.dbo.zz_audio115_audio_quality_reviews FROM tnenglish_shadowing.dbo.audio_quality_reviews s CROSS JOIN (SELECT 1 n) q WHERE lesson_id=44;
-- Sao lưu đầy đủ cột của content_classifications, chỉ hàng thuộc phạm vi được phép; không ghi đè pre-image.
IF OBJECT_ID(N'tnenglish_shadowing.dbo.zz_audio115_content_classifications',N'U') IS NOT NULL THROW 51115,N'Pre-image đã tồn tại: dừng để không ghi đè',1;
SELECT s.* INTO tnenglish_shadowing.dbo.zz_audio115_content_classifications FROM tnenglish_shadowing.dbo.content_classifications s CROSS JOIN (SELECT 1 n) q WHERE content_kind='shadowing' AND content_id='44';
-- Sao lưu đầy đủ cột của content_learning_goals, chỉ hàng thuộc phạm vi được phép; không ghi đè pre-image.
IF OBJECT_ID(N'tnenglish_shadowing.dbo.zz_audio115_content_learning_goals',N'U') IS NOT NULL THROW 51115,N'Pre-image đã tồn tại: dừng để không ghi đè',1;
SELECT s.* INTO tnenglish_shadowing.dbo.zz_audio115_content_learning_goals FROM tnenglish_shadowing.dbo.content_learning_goals s CROSS JOIN (SELECT 1 n) q WHERE content_kind='shadowing' AND content_id='44';
-- Sao lưu đầy đủ cột của content_classification_audit, chỉ hàng thuộc phạm vi được phép; không ghi đè pre-image.
IF OBJECT_ID(N'tnenglish_shadowing.dbo.zz_audio115_content_classification_audit',N'U') IS NOT NULL THROW 51115,N'Pre-image đã tồn tại: dừng để không ghi đè',1;
SELECT s.* INTO tnenglish_shadowing.dbo.zz_audio115_content_classification_audit FROM tnenglish_shadowing.dbo.content_classification_audit s CROSS JOIN (SELECT 1 n) q WHERE content_kind='shadowing' AND content_id='44';
-- Xóa dữ liệu phụ thuộc content_classification_audit trước bản ghi cha, trong cùng transaction.
DELETE FROM tnenglish_shadowing.dbo.content_classification_audit WHERE content_kind='shadowing' AND content_id='44';
-- Xóa dữ liệu phụ thuộc content_learning_goals trước bản ghi cha, trong cùng transaction.
DELETE FROM tnenglish_shadowing.dbo.content_learning_goals WHERE content_kind='shadowing' AND content_id='44';
-- Xóa dữ liệu phụ thuộc content_classifications trước bản ghi cha, trong cùng transaction.
DELETE FROM tnenglish_shadowing.dbo.content_classifications WHERE content_kind='shadowing' AND content_id='44';
-- Xóa dữ liệu phụ thuộc audio_quality_reviews trước bản ghi cha, trong cùng transaction.
DELETE FROM tnenglish_shadowing.dbo.audio_quality_reviews WHERE lesson_id=44;
-- Xóa dữ liệu phụ thuộc shadowing_catalog_audit trước bản ghi cha, trong cùng transaction.
DELETE FROM tnenglish_shadowing.dbo.shadowing_catalog_audit WHERE lesson_id=44;
-- Xóa dữ liệu phụ thuộc shadowing_attempts trước bản ghi cha, trong cùng transaction.
DELETE FROM tnenglish_shadowing.dbo.shadowing_attempts WHERE lesson_id=44 OR sentence_id IN (SELECT id FROM tnenglish_shadowing.dbo.shadowing_sentences WHERE lesson_id=44);
-- Xóa dữ liệu phụ thuộc shadowing_sentences trước bản ghi cha, trong cùng transaction.
DELETE FROM tnenglish_shadowing.dbo.shadowing_sentences WHERE lesson_id=44;
-- Xóa dữ liệu phụ thuộc shadowing_lessons trước bản ghi cha, trong cùng transaction.
DELETE FROM tnenglish_shadowing.dbo.shadowing_lessons WHERE id=44;
-- Xóa dữ liệu phụ thuộc content_classification_audit trước bản ghi cha, trong cùng transaction.
DELETE FROM tnenglish_dictation.dbo.content_classification_audit WHERE content_kind='dictation' AND content_id='46';
-- Xóa dữ liệu phụ thuộc content_learning_goals trước bản ghi cha, trong cùng transaction.
DELETE FROM tnenglish_dictation.dbo.content_learning_goals WHERE content_kind='dictation' AND content_id='46';
-- Xóa dữ liệu phụ thuộc content_classifications trước bản ghi cha, trong cùng transaction.
DELETE FROM tnenglish_dictation.dbo.content_classifications WHERE content_kind='dictation' AND content_id='46';
-- Xóa dữ liệu phụ thuộc audio_quality_reviews trước bản ghi cha, trong cùng transaction.
DELETE FROM tnenglish_dictation.dbo.audio_quality_reviews WHERE lesson_id=46;
-- Xóa dữ liệu phụ thuộc dictation_lesson_topics trước bản ghi cha, trong cùng transaction.
DELETE FROM tnenglish_dictation.dbo.dictation_lesson_topics WHERE lesson_id=46;
-- Xóa dữ liệu phụ thuộc dictation_results trước bản ghi cha, trong cùng transaction.
DELETE FROM tnenglish_dictation.dbo.dictation_results WHERE sentence_id IN (SELECT id FROM tnenglish_dictation.dbo.dictation_sentences WHERE lesson_id=46);
-- Xóa dữ liệu phụ thuộc dictation_sentences trước bản ghi cha, trong cùng transaction.
DELETE FROM tnenglish_dictation.dbo.dictation_sentences WHERE lesson_id=46;
-- Xóa dữ liệu phụ thuộc dictation_lessons trước bản ghi cha, trong cùng transaction.
DELETE FROM tnenglish_dictation.dbo.dictation_lessons WHERE id=46;
END
ELSE
BEGIN
IF EXISTS(SELECT 1 FROM tnenglish_dictation.dbo.dictation_lessons WHERE id=46) OR EXISTS(SELECT 1 FROM tnenglish_shadowing.dbo.shadowing_lessons WHERE id=44) THROW 51115,N'ID bài đã tồn tại, không được ghi đè',1;
-- Khôi phục nguyên cột và ID của dictation_lessons; giữ pre-image để đối chiếu sau khôi phục.
DECLARE @c0 nvarchar(max)=(SELECT STRING_AGG(CONVERT(nvarchar(max),QUOTENAME(name)),N',') WITHIN GROUP(ORDER BY column_id) FROM tnenglish_dictation.sys.columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.dictation_lessons') AND is_computed=0);
EXEC(N'SET IDENTITY_INSERT tnenglish_dictation.dbo.dictation_lessons ON; INSERT tnenglish_dictation.dbo.dictation_lessons ('+@c0+N') SELECT '+@c0+N' FROM tnenglish_dictation.dbo.zz_audio115_dictation_lessons; SET IDENTITY_INSERT tnenglish_dictation.dbo.dictation_lessons OFF;');
-- Khôi phục nguyên cột và ID của dictation_sentences; giữ pre-image để đối chiếu sau khôi phục.
DECLARE @c1 nvarchar(max)=(SELECT STRING_AGG(CONVERT(nvarchar(max),QUOTENAME(name)),N',') WITHIN GROUP(ORDER BY column_id) FROM tnenglish_dictation.sys.columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.dictation_sentences') AND is_computed=0);
EXEC(N'SET IDENTITY_INSERT tnenglish_dictation.dbo.dictation_sentences ON; INSERT tnenglish_dictation.dbo.dictation_sentences ('+@c1+N') SELECT '+@c1+N' FROM tnenglish_dictation.dbo.zz_audio115_dictation_sentences; SET IDENTITY_INSERT tnenglish_dictation.dbo.dictation_sentences OFF;');
-- Khôi phục nguyên cột và ID của dictation_results; giữ pre-image để đối chiếu sau khôi phục.
DECLARE @c2 nvarchar(max)=(SELECT STRING_AGG(CONVERT(nvarchar(max),QUOTENAME(name)),N',') WITHIN GROUP(ORDER BY column_id) FROM tnenglish_dictation.sys.columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.dictation_results') AND is_computed=0);
EXEC(N'SET IDENTITY_INSERT tnenglish_dictation.dbo.dictation_results ON; INSERT tnenglish_dictation.dbo.dictation_results ('+@c2+N') SELECT '+@c2+N' FROM tnenglish_dictation.dbo.zz_audio115_dictation_results; SET IDENTITY_INSERT tnenglish_dictation.dbo.dictation_results OFF;');
-- Khôi phục nguyên cột và ID của dictation_lesson_topics; giữ pre-image để đối chiếu sau khôi phục.
DECLARE @c3 nvarchar(max)=(SELECT STRING_AGG(CONVERT(nvarchar(max),QUOTENAME(name)),N',') WITHIN GROUP(ORDER BY column_id) FROM tnenglish_dictation.sys.columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.dictation_lesson_topics') AND is_computed=0);
EXEC(N'INSERT tnenglish_dictation.dbo.dictation_lesson_topics ('+@c3+N') SELECT '+@c3+N' FROM tnenglish_dictation.dbo.zz_audio115_dictation_lesson_topics;');
-- Khôi phục nguyên cột và ID của audio_quality_reviews; giữ pre-image để đối chiếu sau khôi phục.
DECLARE @c4 nvarchar(max)=(SELECT STRING_AGG(CONVERT(nvarchar(max),QUOTENAME(name)),N',') WITHIN GROUP(ORDER BY column_id) FROM tnenglish_dictation.sys.columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.audio_quality_reviews') AND is_computed=0);
EXEC(N'SET IDENTITY_INSERT tnenglish_dictation.dbo.audio_quality_reviews ON; INSERT tnenglish_dictation.dbo.audio_quality_reviews ('+@c4+N') SELECT '+@c4+N' FROM tnenglish_dictation.dbo.zz_audio115_audio_quality_reviews; SET IDENTITY_INSERT tnenglish_dictation.dbo.audio_quality_reviews OFF;');
-- Khôi phục nguyên cột và ID của content_classifications; giữ pre-image để đối chiếu sau khôi phục.
DECLARE @c5 nvarchar(max)=(SELECT STRING_AGG(CONVERT(nvarchar(max),QUOTENAME(name)),N',') WITHIN GROUP(ORDER BY column_id) FROM tnenglish_dictation.sys.columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.content_classifications') AND is_computed=0);
EXEC(N'INSERT tnenglish_dictation.dbo.content_classifications ('+@c5+N') SELECT '+@c5+N' FROM tnenglish_dictation.dbo.zz_audio115_content_classifications;');
-- Khôi phục nguyên cột và ID của content_learning_goals; giữ pre-image để đối chiếu sau khôi phục.
DECLARE @c6 nvarchar(max)=(SELECT STRING_AGG(CONVERT(nvarchar(max),QUOTENAME(name)),N',') WITHIN GROUP(ORDER BY column_id) FROM tnenglish_dictation.sys.columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.content_learning_goals') AND is_computed=0);
EXEC(N'INSERT tnenglish_dictation.dbo.content_learning_goals ('+@c6+N') SELECT '+@c6+N' FROM tnenglish_dictation.dbo.zz_audio115_content_learning_goals;');
-- Khôi phục nguyên cột và ID của content_classification_audit; giữ pre-image để đối chiếu sau khôi phục.
DECLARE @c7 nvarchar(max)=(SELECT STRING_AGG(CONVERT(nvarchar(max),QUOTENAME(name)),N',') WITHIN GROUP(ORDER BY column_id) FROM tnenglish_dictation.sys.columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.content_classification_audit') AND is_computed=0);
EXEC(N'SET IDENTITY_INSERT tnenglish_dictation.dbo.content_classification_audit ON; INSERT tnenglish_dictation.dbo.content_classification_audit ('+@c7+N') SELECT '+@c7+N' FROM tnenglish_dictation.dbo.zz_audio115_content_classification_audit; SET IDENTITY_INSERT tnenglish_dictation.dbo.content_classification_audit OFF;');
-- Khôi phục nguyên cột và ID của shadowing_lessons; giữ pre-image để đối chiếu sau khôi phục.
DECLARE @c8 nvarchar(max)=(SELECT STRING_AGG(CONVERT(nvarchar(max),QUOTENAME(name)),N',') WITHIN GROUP(ORDER BY column_id) FROM tnenglish_shadowing.sys.columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_lessons') AND is_computed=0);
EXEC(N'SET IDENTITY_INSERT tnenglish_shadowing.dbo.shadowing_lessons ON; INSERT tnenglish_shadowing.dbo.shadowing_lessons ('+@c8+N') SELECT '+@c8+N' FROM tnenglish_shadowing.dbo.zz_audio115_shadowing_lessons; SET IDENTITY_INSERT tnenglish_shadowing.dbo.shadowing_lessons OFF;');
-- Khôi phục nguyên cột và ID của shadowing_sentences; giữ pre-image để đối chiếu sau khôi phục.
DECLARE @c9 nvarchar(max)=(SELECT STRING_AGG(CONVERT(nvarchar(max),QUOTENAME(name)),N',') WITHIN GROUP(ORDER BY column_id) FROM tnenglish_shadowing.sys.columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_sentences') AND is_computed=0);
EXEC(N'SET IDENTITY_INSERT tnenglish_shadowing.dbo.shadowing_sentences ON; INSERT tnenglish_shadowing.dbo.shadowing_sentences ('+@c9+N') SELECT '+@c9+N' FROM tnenglish_shadowing.dbo.zz_audio115_shadowing_sentences; SET IDENTITY_INSERT tnenglish_shadowing.dbo.shadowing_sentences OFF;');
-- Khôi phục nguyên cột và ID của shadowing_attempts; giữ pre-image để đối chiếu sau khôi phục.
DECLARE @c10 nvarchar(max)=(SELECT STRING_AGG(CONVERT(nvarchar(max),QUOTENAME(name)),N',') WITHIN GROUP(ORDER BY column_id) FROM tnenglish_shadowing.sys.columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_attempts') AND is_computed=0);
EXEC(N'SET IDENTITY_INSERT tnenglish_shadowing.dbo.shadowing_attempts ON; INSERT tnenglish_shadowing.dbo.shadowing_attempts ('+@c10+N') SELECT '+@c10+N' FROM tnenglish_shadowing.dbo.zz_audio115_shadowing_attempts; SET IDENTITY_INSERT tnenglish_shadowing.dbo.shadowing_attempts OFF;');
-- Khôi phục nguyên cột và ID của shadowing_catalog_audit; giữ pre-image để đối chiếu sau khôi phục.
DECLARE @c11 nvarchar(max)=(SELECT STRING_AGG(CONVERT(nvarchar(max),QUOTENAME(name)),N',') WITHIN GROUP(ORDER BY column_id) FROM tnenglish_shadowing.sys.columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_catalog_audit') AND is_computed=0);
EXEC(N'SET IDENTITY_INSERT tnenglish_shadowing.dbo.shadowing_catalog_audit ON; INSERT tnenglish_shadowing.dbo.shadowing_catalog_audit ('+@c11+N') SELECT '+@c11+N' FROM tnenglish_shadowing.dbo.zz_audio115_shadowing_catalog_audit; SET IDENTITY_INSERT tnenglish_shadowing.dbo.shadowing_catalog_audit OFF;');
-- Khôi phục nguyên cột và ID của audio_quality_reviews; giữ pre-image để đối chiếu sau khôi phục.
DECLARE @c12 nvarchar(max)=(SELECT STRING_AGG(CONVERT(nvarchar(max),QUOTENAME(name)),N',') WITHIN GROUP(ORDER BY column_id) FROM tnenglish_shadowing.sys.columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.audio_quality_reviews') AND is_computed=0);
EXEC(N'SET IDENTITY_INSERT tnenglish_shadowing.dbo.audio_quality_reviews ON; INSERT tnenglish_shadowing.dbo.audio_quality_reviews ('+@c12+N') SELECT '+@c12+N' FROM tnenglish_shadowing.dbo.zz_audio115_audio_quality_reviews; SET IDENTITY_INSERT tnenglish_shadowing.dbo.audio_quality_reviews OFF;');
-- Khôi phục nguyên cột và ID của content_classifications; giữ pre-image để đối chiếu sau khôi phục.
DECLARE @c13 nvarchar(max)=(SELECT STRING_AGG(CONVERT(nvarchar(max),QUOTENAME(name)),N',') WITHIN GROUP(ORDER BY column_id) FROM tnenglish_shadowing.sys.columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.content_classifications') AND is_computed=0);
EXEC(N'INSERT tnenglish_shadowing.dbo.content_classifications ('+@c13+N') SELECT '+@c13+N' FROM tnenglish_shadowing.dbo.zz_audio115_content_classifications;');
-- Khôi phục nguyên cột và ID của content_learning_goals; giữ pre-image để đối chiếu sau khôi phục.
DECLARE @c14 nvarchar(max)=(SELECT STRING_AGG(CONVERT(nvarchar(max),QUOTENAME(name)),N',') WITHIN GROUP(ORDER BY column_id) FROM tnenglish_shadowing.sys.columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.content_learning_goals') AND is_computed=0);
EXEC(N'INSERT tnenglish_shadowing.dbo.content_learning_goals ('+@c14+N') SELECT '+@c14+N' FROM tnenglish_shadowing.dbo.zz_audio115_content_learning_goals;');
-- Khôi phục nguyên cột và ID của content_classification_audit; giữ pre-image để đối chiếu sau khôi phục.
DECLARE @c15 nvarchar(max)=(SELECT STRING_AGG(CONVERT(nvarchar(max),QUOTENAME(name)),N',') WITHIN GROUP(ORDER BY column_id) FROM tnenglish_shadowing.sys.columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.content_classification_audit') AND is_computed=0);
EXEC(N'SET IDENTITY_INSERT tnenglish_shadowing.dbo.content_classification_audit ON; INSERT tnenglish_shadowing.dbo.content_classification_audit ('+@c15+N') SELECT '+@c15+N' FROM tnenglish_shadowing.dbo.zz_audio115_content_classification_audit; SET IDENTITY_INSERT tnenglish_shadowing.dbo.content_classification_audit OFF;');
END
COMMIT TRAN;
END TRY
BEGIN CATCH
IF @@TRANCOUNT>0 ROLLBACK TRAN;
THROW;
END CATCH;
-- Xác minh sau commit: 0/0 khi xóa, 1/1 khi khôi phục; Dictation44 phải còn nguyên.
SELECT id,title,status FROM tnenglish_dictation.dbo.dictation_lessons WHERE id IN(44,46);
SELECT id,title,status FROM tnenglish_shadowing.dbo.shadowing_lessons WHERE id=44;
SELECT COUNT(*) dictation_results_backup FROM tnenglish_dictation.dbo.zz_audio115_dictation_results;
SELECT COUNT(*) shadowing_attempts_backup FROM tnenglish_shadowing.dbo.zz_audio115_shadowing_attempts;
