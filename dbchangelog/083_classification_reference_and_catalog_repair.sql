/*
083 — Danh mục CEFR và mục tiêu học độc lập; hoàn thiện phân loại local có căn cứ.
Chỉ chạy trên SQL Server local đã được chủ dự án phê duyệt: MyPC_Tu.
Nguồn metadata hiện có (không tải/sao chép thêm học liệu): tools/vocab_harvest/harvest_2026-11-03.json
SHA256: 443a764b84b9c8edee2c2c4d967029387b5a7ef153ff00031030166813d95a5b
Không quy đổi TOEIC/IELTS thành CEFR; không sửa từ, câu, media, tài khoản, điểm hoặc tiến độ.
B1 của bài 44 mâu thuẫn nhãn A1 ở tiêu đề nguồn: GIỮ mức hiện có và ghi CONFLICT, không tự chứng nhận lại.
ROLLBACK: trên cùng connection, đặt SESSION_CONTEXT key classification_083_rollback thành 1 rồi chạy lại file.
Ví dụ SQL rollback: EXEC sys.sp_set_session_context @key=N'classification_083_rollback',@value=1;
Rollback từ chối nếu dữ liệu đích hoặc metadata có thay đổi sau migration. Không tự phục hồi backup toàn DB.
*/
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF CONVERT(nvarchar(128),SERVERPROPERTY('ServerName'))<>N'MyPC_Tu'
 THROW 51000,N'Sai SQL Server: file này chỉ được phê duyệt cho local.',1;
DECLARE @Rollback bit=COALESCE(TRY_CONVERT(bit,SESSION_CONTEXT(N'classification_083_rollback')),0);
DECLARE @Applied bit=0;
IF OBJECT_ID(N'tnenglish_vocabulary.dbo.classification_migration_083_control',N'U') IS NOT NULL
 EXEC sys.sp_executesql N'SELECT @a=CASE WHEN state=N''APPLIED'' THEN 1 ELSE 0 END FROM tnenglish_vocabulary.dbo.classification_migration_083_control;',N'@a bit OUTPUT',@a=@Applied OUTPUT;
IF @Rollback=0 AND @Applied=1
BEGIN
 PRINT N'083 đã áp dụng; không ghi lại dữ liệu.';
 RETURN;
END;
IF @Rollback=1 AND @Applied<>1 THROW 51000,N'Không có trạng thái APPLIED để rollback.',1;
IF @Rollback=0 AND OBJECT_ID(N'tnenglish_vocabulary.dbo.classification_migration_083_control',N'U') IS NOT NULL
 THROW 51000,N'083 đã có lịch sử; không tự áp dụng lại sau rollback.',1;


IF @Rollback=1
BEGIN
 EXEC sys.sp_executesql N'BEGIN TRAN;
 /* Kiểm tra post-image toàn bộ bảng đích; không ghi đè chỉnh sửa phát sinh sau migration. */

IF EXISTS(SELECT [id],[name],[slug],[description],[thumbnail_url],[level],[access_level],[display_order],[is_published],[grouping_mode],[content_version],[created_at],[updated_at] FROM [tnenglish_vocabulary].dbo.[vocabulary_sets] EXCEPT SELECT [id],[name],[slug],[description],[thumbnail_url],[level],[access_level],[display_order],[is_published],[grouping_mode],[content_version],[created_at],[updated_at] FROM [tnenglish_vocabulary].dbo.[classification_migration_083_after_vocabulary_sets]) OR EXISTS(SELECT [id],[name],[slug],[description],[thumbnail_url],[level],[access_level],[display_order],[is_published],[grouping_mode],[content_version],[created_at],[updated_at] FROM [tnenglish_vocabulary].dbo.[classification_migration_083_after_vocabulary_sets] EXCEPT SELECT [id],[name],[slug],[description],[thumbnail_url],[level],[access_level],[display_order],[is_published],[grouping_mode],[content_version],[created_at],[updated_at] FROM [tnenglish_vocabulary].dbo.[vocabulary_sets]) THROW 51000,N''Rollback từ chối: tnenglish_vocabulary.vocabulary_sets đã thay đổi.'',1;

IF EXISTS(SELECT [id],[name],[description],[vocabulary_set_id],[display_order],[group_key],[group_label],[group_sort_order],[cefr_level],[created_at],[updated_at] FROM [tnenglish_vocabulary].dbo.[word_sets] EXCEPT SELECT [id],[name],[description],[vocabulary_set_id],[display_order],[group_key],[group_label],[group_sort_order],[cefr_level],[created_at],[updated_at] FROM [tnenglish_vocabulary].dbo.[classification_migration_083_after_word_sets]) OR EXISTS(SELECT [id],[name],[description],[vocabulary_set_id],[display_order],[group_key],[group_label],[group_sort_order],[cefr_level],[created_at],[updated_at] FROM [tnenglish_vocabulary].dbo.[classification_migration_083_after_word_sets] EXCEPT SELECT [id],[name],[description],[vocabulary_set_id],[display_order],[group_key],[group_label],[group_sort_order],[cefr_level],[created_at],[updated_at] FROM [tnenglish_vocabulary].dbo.[word_sets]) THROW 51000,N''Rollback từ chối: tnenglish_vocabulary.word_sets đã thay đổi.'',1;

IF EXISTS(SELECT [id],[name],[slug],[description],[display_order],[created_at],[updated_at] FROM [tnenglish_vocabulary].dbo.[categories] EXCEPT SELECT [id],[name],[slug],[description],[display_order],[created_at],[updated_at] FROM [tnenglish_vocabulary].dbo.[classification_migration_083_after_categories]) OR EXISTS(SELECT [id],[name],[slug],[description],[display_order],[created_at],[updated_at] FROM [tnenglish_vocabulary].dbo.[classification_migration_083_after_categories] EXCEPT SELECT [id],[name],[slug],[description],[display_order],[created_at],[updated_at] FROM [tnenglish_vocabulary].dbo.[categories]) THROW 51000,N''Rollback từ chối: tnenglish_vocabulary.categories đã thay đổi.'',1;

IF EXISTS(SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at] FROM [tnenglish_vocabulary].dbo.[module_topics] EXCEPT SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at] FROM [tnenglish_vocabulary].dbo.[classification_migration_083_after_module_topics]) OR EXISTS(SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at] FROM [tnenglish_vocabulary].dbo.[classification_migration_083_after_module_topics] EXCEPT SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at] FROM [tnenglish_vocabulary].dbo.[module_topics]) THROW 51000,N''Rollback từ chối: tnenglish_vocabulary.module_topics đã thay đổi.'',1;

IF EXISTS(SELECT [id],[collection_id],[topic_id] FROM [tnenglish_vocabulary].dbo.[vocabulary_collection_topics] EXCEPT SELECT [id],[collection_id],[topic_id] FROM [tnenglish_vocabulary].dbo.[classification_migration_083_after_vocabulary_collection_topics]) OR EXISTS(SELECT [id],[collection_id],[topic_id] FROM [tnenglish_vocabulary].dbo.[classification_migration_083_after_vocabulary_collection_topics] EXCEPT SELECT [id],[collection_id],[topic_id] FROM [tnenglish_vocabulary].dbo.[vocabulary_collection_topics]) THROW 51000,N''Rollback từ chối: tnenglish_vocabulary.vocabulary_collection_topics đã thay đổi.'',1;

IF EXISTS(SELECT * FROM [tnenglish_vocabulary].dbo.[cefr_levels] EXCEPT SELECT * FROM [tnenglish_vocabulary].dbo.[classification_migration_083_after_cefr_levels]) OR EXISTS(SELECT * FROM [tnenglish_vocabulary].dbo.[classification_migration_083_after_cefr_levels] EXCEPT SELECT * FROM [tnenglish_vocabulary].dbo.[cefr_levels]) THROW 51000,N''Rollback từ chối: tnenglish_vocabulary.cefr_levels đã thay đổi.'',1;

IF EXISTS(SELECT * FROM [tnenglish_vocabulary].dbo.[learning_goals] EXCEPT SELECT * FROM [tnenglish_vocabulary].dbo.[classification_migration_083_after_learning_goals]) OR EXISTS(SELECT * FROM [tnenglish_vocabulary].dbo.[classification_migration_083_after_learning_goals] EXCEPT SELECT * FROM [tnenglish_vocabulary].dbo.[learning_goals]) THROW 51000,N''Rollback từ chối: tnenglish_vocabulary.learning_goals đã thay đổi.'',1;

IF EXISTS(SELECT * FROM [tnenglish_vocabulary].dbo.[content_classifications] EXCEPT SELECT * FROM [tnenglish_vocabulary].dbo.[classification_migration_083_after_content_classifications]) OR EXISTS(SELECT * FROM [tnenglish_vocabulary].dbo.[classification_migration_083_after_content_classifications] EXCEPT SELECT * FROM [tnenglish_vocabulary].dbo.[content_classifications]) THROW 51000,N''Rollback từ chối: tnenglish_vocabulary.content_classifications đã thay đổi.'',1;

IF EXISTS(SELECT * FROM [tnenglish_vocabulary].dbo.[content_learning_goals] EXCEPT SELECT * FROM [tnenglish_vocabulary].dbo.[classification_migration_083_after_content_learning_goals]) OR EXISTS(SELECT * FROM [tnenglish_vocabulary].dbo.[classification_migration_083_after_content_learning_goals] EXCEPT SELECT * FROM [tnenglish_vocabulary].dbo.[content_learning_goals]) THROW 51000,N''Rollback từ chối: tnenglish_vocabulary.content_learning_goals đã thay đổi.'',1;

IF EXISTS(SELECT * FROM [tnenglish_vocabulary].dbo.[content_classification_audit] EXCEPT SELECT * FROM [tnenglish_vocabulary].dbo.[classification_migration_083_after_content_classification_audit]) OR EXISTS(SELECT * FROM [tnenglish_vocabulary].dbo.[classification_migration_083_after_content_classification_audit] EXCEPT SELECT * FROM [tnenglish_vocabulary].dbo.[content_classification_audit]) THROW 51000,N''Rollback từ chối: tnenglish_vocabulary.content_classification_audit đã thay đổi.'',1;

IF EXISTS(SELECT [id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[category_id],[created_by],[created_at],[updated_at] FROM [tnenglish_dictation].dbo.[dictation_lessons] EXCEPT SELECT [id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[category_id],[created_by],[created_at],[updated_at] FROM [tnenglish_dictation].dbo.[classification_migration_083_after_dictation_lessons]) OR EXISTS(SELECT [id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[category_id],[created_by],[created_at],[updated_at] FROM [tnenglish_dictation].dbo.[classification_migration_083_after_dictation_lessons] EXCEPT SELECT [id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[category_id],[created_by],[created_at],[updated_at] FROM [tnenglish_dictation].dbo.[dictation_lessons]) THROW 51000,N''Rollback từ chối: tnenglish_dictation.dictation_lessons đã thay đổi.'',1;

IF EXISTS(SELECT [lesson_id],[topic_id],[version] FROM [tnenglish_dictation].dbo.[dictation_lesson_topics] EXCEPT SELECT [lesson_id],[topic_id],[version] FROM [tnenglish_dictation].dbo.[classification_migration_083_after_dictation_lesson_topics]) OR EXISTS(SELECT [lesson_id],[topic_id],[version] FROM [tnenglish_dictation].dbo.[classification_migration_083_after_dictation_lesson_topics] EXCEPT SELECT [lesson_id],[topic_id],[version] FROM [tnenglish_dictation].dbo.[dictation_lesson_topics]) THROW 51000,N''Rollback từ chối: tnenglish_dictation.dictation_lesson_topics đã thay đổi.'',1;

IF EXISTS(SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at] FROM [tnenglish_dictation].dbo.[module_topics] EXCEPT SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at] FROM [tnenglish_dictation].dbo.[classification_migration_083_after_module_topics]) OR EXISTS(SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at] FROM [tnenglish_dictation].dbo.[classification_migration_083_after_module_topics] EXCEPT SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at] FROM [tnenglish_dictation].dbo.[module_topics]) THROW 51000,N''Rollback từ chối: tnenglish_dictation.module_topics đã thay đổi.'',1;

IF EXISTS(SELECT * FROM [tnenglish_dictation].dbo.[cefr_levels] EXCEPT SELECT * FROM [tnenglish_dictation].dbo.[classification_migration_083_after_cefr_levels]) OR EXISTS(SELECT * FROM [tnenglish_dictation].dbo.[classification_migration_083_after_cefr_levels] EXCEPT SELECT * FROM [tnenglish_dictation].dbo.[cefr_levels]) THROW 51000,N''Rollback từ chối: tnenglish_dictation.cefr_levels đã thay đổi.'',1;

IF EXISTS(SELECT * FROM [tnenglish_dictation].dbo.[learning_goals] EXCEPT SELECT * FROM [tnenglish_dictation].dbo.[classification_migration_083_after_learning_goals]) OR EXISTS(SELECT * FROM [tnenglish_dictation].dbo.[classification_migration_083_after_learning_goals] EXCEPT SELECT * FROM [tnenglish_dictation].dbo.[learning_goals]) THROW 51000,N''Rollback từ chối: tnenglish_dictation.learning_goals đã thay đổi.'',1;

IF EXISTS(SELECT * FROM [tnenglish_dictation].dbo.[content_classifications] EXCEPT SELECT * FROM [tnenglish_dictation].dbo.[classification_migration_083_after_content_classifications]) OR EXISTS(SELECT * FROM [tnenglish_dictation].dbo.[classification_migration_083_after_content_classifications] EXCEPT SELECT * FROM [tnenglish_dictation].dbo.[content_classifications]) THROW 51000,N''Rollback từ chối: tnenglish_dictation.content_classifications đã thay đổi.'',1;

IF EXISTS(SELECT * FROM [tnenglish_dictation].dbo.[content_learning_goals] EXCEPT SELECT * FROM [tnenglish_dictation].dbo.[classification_migration_083_after_content_learning_goals]) OR EXISTS(SELECT * FROM [tnenglish_dictation].dbo.[classification_migration_083_after_content_learning_goals] EXCEPT SELECT * FROM [tnenglish_dictation].dbo.[content_learning_goals]) THROW 51000,N''Rollback từ chối: tnenglish_dictation.content_learning_goals đã thay đổi.'',1;

IF EXISTS(SELECT * FROM [tnenglish_dictation].dbo.[content_classification_audit] EXCEPT SELECT * FROM [tnenglish_dictation].dbo.[classification_migration_083_after_content_classification_audit]) OR EXISTS(SELECT * FROM [tnenglish_dictation].dbo.[classification_migration_083_after_content_classification_audit] EXCEPT SELECT * FROM [tnenglish_dictation].dbo.[content_classification_audit]) THROW 51000,N''Rollback từ chối: tnenglish_dictation.content_classification_audit đã thay đổi.'',1;

IF EXISTS(SELECT [id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[topic_id],[content_version],[source_dictation_id],[created_at],[updated_at],[error_message] FROM [tnenglish_shadowing].dbo.[shadowing_lessons] EXCEPT SELECT [id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[topic_id],[content_version],[source_dictation_id],[created_at],[updated_at],[error_message] FROM [tnenglish_shadowing].dbo.[classification_migration_083_after_shadowing_lessons]) OR EXISTS(SELECT [id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[topic_id],[content_version],[source_dictation_id],[created_at],[updated_at],[error_message] FROM [tnenglish_shadowing].dbo.[classification_migration_083_after_shadowing_lessons] EXCEPT SELECT [id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[topic_id],[content_version],[source_dictation_id],[created_at],[updated_at],[error_message] FROM [tnenglish_shadowing].dbo.[shadowing_lessons]) THROW 51000,N''Rollback từ chối: tnenglish_shadowing.shadowing_lessons đã thay đổi.'',1;

IF EXISTS(SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at] FROM [tnenglish_shadowing].dbo.[module_topics] EXCEPT SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at] FROM [tnenglish_shadowing].dbo.[classification_migration_083_after_module_topics]) OR EXISTS(SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at] FROM [tnenglish_shadowing].dbo.[classification_migration_083_after_module_topics] EXCEPT SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at] FROM [tnenglish_shadowing].dbo.[module_topics]) THROW 51000,N''Rollback từ chối: tnenglish_shadowing.module_topics đã thay đổi.'',1;

IF EXISTS(SELECT * FROM [tnenglish_shadowing].dbo.[cefr_levels] EXCEPT SELECT * FROM [tnenglish_shadowing].dbo.[classification_migration_083_after_cefr_levels]) OR EXISTS(SELECT * FROM [tnenglish_shadowing].dbo.[classification_migration_083_after_cefr_levels] EXCEPT SELECT * FROM [tnenglish_shadowing].dbo.[cefr_levels]) THROW 51000,N''Rollback từ chối: tnenglish_shadowing.cefr_levels đã thay đổi.'',1;

IF EXISTS(SELECT * FROM [tnenglish_shadowing].dbo.[learning_goals] EXCEPT SELECT * FROM [tnenglish_shadowing].dbo.[classification_migration_083_after_learning_goals]) OR EXISTS(SELECT * FROM [tnenglish_shadowing].dbo.[classification_migration_083_after_learning_goals] EXCEPT SELECT * FROM [tnenglish_shadowing].dbo.[learning_goals]) THROW 51000,N''Rollback từ chối: tnenglish_shadowing.learning_goals đã thay đổi.'',1;

IF EXISTS(SELECT * FROM [tnenglish_shadowing].dbo.[content_classifications] EXCEPT SELECT * FROM [tnenglish_shadowing].dbo.[classification_migration_083_after_content_classifications]) OR EXISTS(SELECT * FROM [tnenglish_shadowing].dbo.[classification_migration_083_after_content_classifications] EXCEPT SELECT * FROM [tnenglish_shadowing].dbo.[content_classifications]) THROW 51000,N''Rollback từ chối: tnenglish_shadowing.content_classifications đã thay đổi.'',1;

IF EXISTS(SELECT * FROM [tnenglish_shadowing].dbo.[content_learning_goals] EXCEPT SELECT * FROM [tnenglish_shadowing].dbo.[classification_migration_083_after_content_learning_goals]) OR EXISTS(SELECT * FROM [tnenglish_shadowing].dbo.[classification_migration_083_after_content_learning_goals] EXCEPT SELECT * FROM [tnenglish_shadowing].dbo.[content_learning_goals]) THROW 51000,N''Rollback từ chối: tnenglish_shadowing.content_learning_goals đã thay đổi.'',1;

IF EXISTS(SELECT * FROM [tnenglish_shadowing].dbo.[content_classification_audit] EXCEPT SELECT * FROM [tnenglish_shadowing].dbo.[classification_migration_083_after_content_classification_audit]) OR EXISTS(SELECT * FROM [tnenglish_shadowing].dbo.[classification_migration_083_after_content_classification_audit] EXCEPT SELECT * FROM [tnenglish_shadowing].dbo.[content_classification_audit]) THROW 51000,N''Rollback từ chối: tnenglish_shadowing.content_classification_audit đã thay đổi.'',1;

IF EXISTS(SELECT * FROM [tnenglish_speaking].dbo.[cefr_levels] EXCEPT SELECT * FROM [tnenglish_speaking].dbo.[classification_migration_083_after_cefr_levels]) OR EXISTS(SELECT * FROM [tnenglish_speaking].dbo.[classification_migration_083_after_cefr_levels] EXCEPT SELECT * FROM [tnenglish_speaking].dbo.[cefr_levels]) THROW 51000,N''Rollback từ chối: tnenglish_speaking.cefr_levels đã thay đổi.'',1;

IF EXISTS(SELECT * FROM [tnenglish_speaking].dbo.[learning_goals] EXCEPT SELECT * FROM [tnenglish_speaking].dbo.[classification_migration_083_after_learning_goals]) OR EXISTS(SELECT * FROM [tnenglish_speaking].dbo.[classification_migration_083_after_learning_goals] EXCEPT SELECT * FROM [tnenglish_speaking].dbo.[learning_goals]) THROW 51000,N''Rollback từ chối: tnenglish_speaking.learning_goals đã thay đổi.'',1;

IF EXISTS(SELECT * FROM [tnenglish_speaking].dbo.[content_classifications] EXCEPT SELECT * FROM [tnenglish_speaking].dbo.[classification_migration_083_after_content_classifications]) OR EXISTS(SELECT * FROM [tnenglish_speaking].dbo.[classification_migration_083_after_content_classifications] EXCEPT SELECT * FROM [tnenglish_speaking].dbo.[content_classifications]) THROW 51000,N''Rollback từ chối: tnenglish_speaking.content_classifications đã thay đổi.'',1;

IF EXISTS(SELECT * FROM [tnenglish_speaking].dbo.[content_learning_goals] EXCEPT SELECT * FROM [tnenglish_speaking].dbo.[classification_migration_083_after_content_learning_goals]) OR EXISTS(SELECT * FROM [tnenglish_speaking].dbo.[classification_migration_083_after_content_learning_goals] EXCEPT SELECT * FROM [tnenglish_speaking].dbo.[content_learning_goals]) THROW 51000,N''Rollback từ chối: tnenglish_speaking.content_learning_goals đã thay đổi.'',1;

IF EXISTS(SELECT * FROM [tnenglish_speaking].dbo.[content_classification_audit] EXCEPT SELECT * FROM [tnenglish_speaking].dbo.[classification_migration_083_after_content_classification_audit]) OR EXISTS(SELECT * FROM [tnenglish_speaking].dbo.[classification_migration_083_after_content_classification_audit] EXCEPT SELECT * FROM [tnenglish_speaking].dbo.[content_classification_audit]) THROW 51000,N''Rollback từ chối: tnenglish_speaking.content_classification_audit đã thay đổi.'',1;

/* Hoàn trả các cột metadata của tnenglish_vocabulary.vocabulary_sets; giữ nguyên khóa và lịch sử học. */
UPDATE c SET c.[name]=b.[name],c.[slug]=b.[slug],c.[description]=b.[description],c.[thumbnail_url]=b.[thumbnail_url],c.[level]=b.[level],c.[access_level]=b.[access_level],c.[display_order]=b.[display_order],c.[is_published]=b.[is_published],c.[grouping_mode]=b.[grouping_mode],c.[content_version]=b.[content_version],c.[created_at]=b.[created_at],c.[updated_at]=b.[updated_at] FROM [tnenglish_vocabulary].dbo.[vocabulary_sets] c JOIN [tnenglish_vocabulary].dbo.[classification_migration_083_before_vocabulary_sets] b ON c.[id]=b.[id];

/* Hoàn trả các cột metadata của tnenglish_vocabulary.word_sets; giữ nguyên khóa và lịch sử học. */
UPDATE c SET c.[name]=b.[name],c.[description]=b.[description],c.[vocabulary_set_id]=b.[vocabulary_set_id],c.[display_order]=b.[display_order],c.[group_key]=b.[group_key],c.[group_label]=b.[group_label],c.[group_sort_order]=b.[group_sort_order],c.[cefr_level]=b.[cefr_level],c.[created_at]=b.[created_at],c.[updated_at]=b.[updated_at] FROM [tnenglish_vocabulary].dbo.[word_sets] c JOIN [tnenglish_vocabulary].dbo.[classification_migration_083_before_word_sets] b ON c.[id]=b.[id];

/* Hoàn trả các cột metadata của tnenglish_vocabulary.categories; giữ nguyên khóa và lịch sử học. */
UPDATE c SET c.[name]=b.[name],c.[slug]=b.[slug],c.[description]=b.[description],c.[display_order]=b.[display_order],c.[created_at]=b.[created_at],c.[updated_at]=b.[updated_at] FROM [tnenglish_vocabulary].dbo.[categories] c JOIN [tnenglish_vocabulary].dbo.[classification_migration_083_before_categories] b ON c.[id]=b.[id];

/* Hoàn trả các cột metadata của tnenglish_dictation.dictation_lessons; giữ nguyên khóa và lịch sử học. */
UPDATE c SET c.[title]=b.[title],c.[description]=b.[description],c.[youtube_url]=b.[youtube_url],c.[audio_url]=b.[audio_url],c.[thumbnail_url]=b.[thumbnail_url],c.[level]=b.[level],c.[status]=b.[status],c.[category_id]=b.[category_id],c.[created_by]=b.[created_by],c.[created_at]=b.[created_at],c.[updated_at]=b.[updated_at] FROM [tnenglish_dictation].dbo.[dictation_lessons] c JOIN [tnenglish_dictation].dbo.[classification_migration_083_before_dictation_lessons] b ON c.[id]=b.[id];

/* Hoàn trả các cột metadata của tnenglish_shadowing.shadowing_lessons; giữ nguyên khóa và lịch sử học. */
UPDATE c SET c.[title]=b.[title],c.[description]=b.[description],c.[youtube_url]=b.[youtube_url],c.[audio_url]=b.[audio_url],c.[thumbnail_url]=b.[thumbnail_url],c.[level]=b.[level],c.[status]=b.[status],c.[topic_id]=b.[topic_id],c.[content_version]=b.[content_version],c.[source_dictation_id]=b.[source_dictation_id],c.[created_at]=b.[created_at],c.[updated_at]=b.[updated_at],c.[error_message]=b.[error_message] FROM [tnenglish_shadowing].dbo.[shadowing_lessons] c JOIN [tnenglish_shadowing].dbo.[classification_migration_083_before_shadowing_lessons] b ON c.[id]=b.[id];

/* Khôi phục đúng các liên kết chủ đề trước migration, bao gồm version/ID cũ. */
DELETE FROM [tnenglish_vocabulary].dbo.[vocabulary_collection_topics];

SET IDENTITY_INSERT [tnenglish_vocabulary].dbo.[vocabulary_collection_topics] ON;

INSERT [tnenglish_vocabulary].dbo.[vocabulary_collection_topics] ([id],[collection_id],[topic_id]) SELECT [id],[collection_id],[topic_id] FROM [tnenglish_vocabulary].dbo.[classification_migration_083_before_vocabulary_collection_topics];

SET IDENTITY_INSERT [tnenglish_vocabulary].dbo.[vocabulary_collection_topics] OFF;

/* Khôi phục đúng các liên kết chủ đề trước migration, bao gồm version/ID cũ. */
DELETE FROM [tnenglish_dictation].dbo.[dictation_lesson_topics];

INSERT [tnenglish_dictation].dbo.[dictation_lesson_topics] ([lesson_id],[topic_id],[version]) SELECT [lesson_id],[topic_id],[version] FROM [tnenglish_dictation].dbo.[classification_migration_083_before_dictation_lesson_topics];

/* Xóa riêng chủ đề mới do 083 thêm; liên kết vừa được khôi phục ở trên. */
DELETE c FROM [tnenglish_vocabulary].dbo.module_topics c WHERE NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.classification_migration_083_before_module_topics b WHERE b.id=c.id);

DROP TABLE [tnenglish_vocabulary].dbo.[content_classification_audit];

DROP TABLE [tnenglish_vocabulary].dbo.[content_learning_goals];

DROP TABLE [tnenglish_vocabulary].dbo.[content_classifications];

DROP TABLE [tnenglish_vocabulary].dbo.[learning_goals];

DROP TABLE [tnenglish_vocabulary].dbo.[cefr_levels];

/* Xóa riêng chủ đề mới do 083 thêm; liên kết vừa được khôi phục ở trên. */
DELETE c FROM [tnenglish_dictation].dbo.module_topics c WHERE NOT EXISTS(SELECT 1 FROM [tnenglish_dictation].dbo.classification_migration_083_before_module_topics b WHERE b.id=c.id);

DROP TABLE [tnenglish_dictation].dbo.[content_classification_audit];

DROP TABLE [tnenglish_dictation].dbo.[content_learning_goals];

DROP TABLE [tnenglish_dictation].dbo.[content_classifications];

DROP TABLE [tnenglish_dictation].dbo.[learning_goals];

DROP TABLE [tnenglish_dictation].dbo.[cefr_levels];

/* Xóa riêng chủ đề mới do 083 thêm; liên kết vừa được khôi phục ở trên. */
DELETE c FROM [tnenglish_shadowing].dbo.module_topics c WHERE NOT EXISTS(SELECT 1 FROM [tnenglish_shadowing].dbo.classification_migration_083_before_module_topics b WHERE b.id=c.id);

DROP TABLE [tnenglish_shadowing].dbo.[content_classification_audit];

DROP TABLE [tnenglish_shadowing].dbo.[content_learning_goals];

DROP TABLE [tnenglish_shadowing].dbo.[content_classifications];

DROP TABLE [tnenglish_shadowing].dbo.[learning_goals];

DROP TABLE [tnenglish_shadowing].dbo.[cefr_levels];

DROP TABLE [tnenglish_speaking].dbo.[content_classification_audit];

DROP TABLE [tnenglish_speaking].dbo.[content_learning_goals];

DROP TABLE [tnenglish_speaking].dbo.[content_classifications];

DROP TABLE [tnenglish_speaking].dbo.[learning_goals];

DROP TABLE [tnenglish_speaking].dbo.[cefr_levels];

UPDATE tnenglish_vocabulary.dbo.classification_migration_083_control SET state=N''ROLLED_BACK'',rolled_back_at=SYSDATETIMEOFFSET();
 COMMIT;
 SELECT state,applied_at,rolled_back_at FROM tnenglish_vocabulary.dbo.classification_migration_083_control;';
 RETURN;
END;

/* Sao lưu COPY_ONLY kèm checksum cả 4 database trước khi ghi; VERIFYONLY phải thành công. */
DECLARE @BackupRoot nvarchar(4000)=CONVERT(nvarchar(4000),SERVERPROPERTY('InstanceDefaultBackupPath'));
IF @BackupRoot IS NULL THROW 51000,N'Không xác định được thư mục backup.',1;
DECLARE @Stamp nvarchar(30)=REPLACE(REPLACE(REPLACE(CONVERT(nvarchar(30),SYSDATETIME(),126),N'-',N''),N':',N''),N'.',N'');
DECLARE @Backup nvarchar(4000);

SET @Backup=@BackupRoot+N'\tnenglish_dictation_pre_083_'+@Stamp+N'.bak';
BACKUP DATABASE [tnenglish_dictation] TO DISK=@Backup WITH COPY_ONLY,CHECKSUM,INIT;
RESTORE VERIFYONLY FROM DISK=@Backup WITH CHECKSUM;
PRINT @Backup;

SET @Backup=@BackupRoot+N'\tnenglish_shadowing_pre_083_'+@Stamp+N'.bak';
BACKUP DATABASE [tnenglish_shadowing] TO DISK=@Backup WITH COPY_ONLY,CHECKSUM,INIT;
RESTORE VERIFYONLY FROM DISK=@Backup WITH CHECKSUM;
PRINT @Backup;

SET @Backup=@BackupRoot+N'\tnenglish_speaking_pre_083_'+@Stamp+N'.bak';
BACKUP DATABASE [tnenglish_speaking] TO DISK=@Backup WITH COPY_ONLY,CHECKSUM,INIT;
RESTORE VERIFYONLY FROM DISK=@Backup WITH CHECKSUM;
PRINT @Backup;

SET @Backup=@BackupRoot+N'\tnenglish_vocabulary_pre_083_'+@Stamp+N'.bak';
BACKUP DATABASE [tnenglish_vocabulary] TO DISK=@Backup WITH COPY_ONLY,CHECKSUM,INIT;
RESTORE VERIFYONLY FROM DISK=@Backup WITH CHECKSUM;
PRINT @Backup;

BEGIN TRAN;
/* Khóa migration để hai lần chạy không cùng ghi, và kiểm tra các bảng metadata chưa tồn tại. */
DECLARE @Lock int;
EXEC @Lock=tnenglish_vocabulary.sys.sp_getapplock @Resource=N'classification-083',@LockMode=N'Exclusive',@LockOwner=N'Transaction',@LockTimeout=0;
IF @Lock<0 THROW 51000,N'Có tiến trình khác đang áp dụng phân loại.',1;

IF OBJECT_ID(N'tnenglish_dictation.dbo.cefr_levels',N'U') IS NOT NULL THROW 51000,N'Bảng tnenglish_dictation.cefr_levels đã tồn tại; cần rà soát thay vì ghi đè.',1;

IF OBJECT_ID(N'tnenglish_dictation.dbo.learning_goals',N'U') IS NOT NULL THROW 51000,N'Bảng tnenglish_dictation.learning_goals đã tồn tại; cần rà soát thay vì ghi đè.',1;

IF OBJECT_ID(N'tnenglish_dictation.dbo.content_classifications',N'U') IS NOT NULL THROW 51000,N'Bảng tnenglish_dictation.content_classifications đã tồn tại; cần rà soát thay vì ghi đè.',1;

IF OBJECT_ID(N'tnenglish_dictation.dbo.content_learning_goals',N'U') IS NOT NULL THROW 51000,N'Bảng tnenglish_dictation.content_learning_goals đã tồn tại; cần rà soát thay vì ghi đè.',1;

IF OBJECT_ID(N'tnenglish_dictation.dbo.content_classification_audit',N'U') IS NOT NULL THROW 51000,N'Bảng tnenglish_dictation.content_classification_audit đã tồn tại; cần rà soát thay vì ghi đè.',1;

IF OBJECT_ID(N'tnenglish_shadowing.dbo.cefr_levels',N'U') IS NOT NULL THROW 51000,N'Bảng tnenglish_shadowing.cefr_levels đã tồn tại; cần rà soát thay vì ghi đè.',1;

IF OBJECT_ID(N'tnenglish_shadowing.dbo.learning_goals',N'U') IS NOT NULL THROW 51000,N'Bảng tnenglish_shadowing.learning_goals đã tồn tại; cần rà soát thay vì ghi đè.',1;

IF OBJECT_ID(N'tnenglish_shadowing.dbo.content_classifications',N'U') IS NOT NULL THROW 51000,N'Bảng tnenglish_shadowing.content_classifications đã tồn tại; cần rà soát thay vì ghi đè.',1;

IF OBJECT_ID(N'tnenglish_shadowing.dbo.content_learning_goals',N'U') IS NOT NULL THROW 51000,N'Bảng tnenglish_shadowing.content_learning_goals đã tồn tại; cần rà soát thay vì ghi đè.',1;

IF OBJECT_ID(N'tnenglish_shadowing.dbo.content_classification_audit',N'U') IS NOT NULL THROW 51000,N'Bảng tnenglish_shadowing.content_classification_audit đã tồn tại; cần rà soát thay vì ghi đè.',1;

IF OBJECT_ID(N'tnenglish_speaking.dbo.cefr_levels',N'U') IS NOT NULL THROW 51000,N'Bảng tnenglish_speaking.cefr_levels đã tồn tại; cần rà soát thay vì ghi đè.',1;

IF OBJECT_ID(N'tnenglish_speaking.dbo.learning_goals',N'U') IS NOT NULL THROW 51000,N'Bảng tnenglish_speaking.learning_goals đã tồn tại; cần rà soát thay vì ghi đè.',1;

IF OBJECT_ID(N'tnenglish_speaking.dbo.content_classifications',N'U') IS NOT NULL THROW 51000,N'Bảng tnenglish_speaking.content_classifications đã tồn tại; cần rà soát thay vì ghi đè.',1;

IF OBJECT_ID(N'tnenglish_speaking.dbo.content_learning_goals',N'U') IS NOT NULL THROW 51000,N'Bảng tnenglish_speaking.content_learning_goals đã tồn tại; cần rà soát thay vì ghi đè.',1;

IF OBJECT_ID(N'tnenglish_speaking.dbo.content_classification_audit',N'U') IS NOT NULL THROW 51000,N'Bảng tnenglish_speaking.content_classification_audit đã tồn tại; cần rà soát thay vì ghi đè.',1;

IF OBJECT_ID(N'tnenglish_vocabulary.dbo.cefr_levels',N'U') IS NOT NULL THROW 51000,N'Bảng tnenglish_vocabulary.cefr_levels đã tồn tại; cần rà soát thay vì ghi đè.',1;

IF OBJECT_ID(N'tnenglish_vocabulary.dbo.learning_goals',N'U') IS NOT NULL THROW 51000,N'Bảng tnenglish_vocabulary.learning_goals đã tồn tại; cần rà soát thay vì ghi đè.',1;

IF OBJECT_ID(N'tnenglish_vocabulary.dbo.content_classifications',N'U') IS NOT NULL THROW 51000,N'Bảng tnenglish_vocabulary.content_classifications đã tồn tại; cần rà soát thay vì ghi đè.',1;

IF OBJECT_ID(N'tnenglish_vocabulary.dbo.content_learning_goals',N'U') IS NOT NULL THROW 51000,N'Bảng tnenglish_vocabulary.content_learning_goals đã tồn tại; cần rà soát thay vì ghi đè.',1;

IF OBJECT_ID(N'tnenglish_vocabulary.dbo.content_classification_audit',N'U') IS NOT NULL THROW 51000,N'Bảng tnenglish_vocabulary.content_classification_audit đã tồn tại; cần rà soát thay vì ghi đè.',1;

/* Kiểm tra optimistic pre-image của tnenglish_vocabulary.vocabulary_sets để không đè chỉnh sửa mới. */
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[vocabulary_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=2 AND [name]=N'Oxford 5000' AND [description]=N'Oxford 5000 — 5309 từ, các mức CEFR: A1.' AND [level]=N'A1' AND [content_version]=23) THROW 51000,N'Dữ liệu vocabulary_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[vocabulary_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=4 AND [name]=N'Destination B2' AND [description]=N'Destination B2 — 592 từ, các mức CEFR: B2.' AND [level]=N'B2' AND [content_version]=7) THROW 51000,N'Dữ liệu vocabulary_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[vocabulary_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=5 AND [name]=N'600 Essential Words for the TOEIC' AND [description]=N'600 Essential Words for the TOEIC — 622 từ, các mức CEFR: không rõ.' AND [level]=N'B1' AND [content_version]=7) THROW 51000,N'Dữ liệu vocabulary_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[vocabulary_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=6 AND [name]=N'IELTS Cambridge 11' AND [description]=N'IELTS Cambridge 11 — 416 từ, các mức CEFR: không rõ.' AND [level]=N'B1' AND [content_version]=7) THROW 51000,N'Dữ liệu vocabulary_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[vocabulary_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=7 AND [name]=N'IELTS Cambridge 10' AND [description]=N'IELTS Cambridge 10 — 343 từ, các mức CEFR: không rõ.' AND [level]=N'B1' AND [content_version]=7) THROW 51000,N'Dữ liệu vocabulary_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[vocabulary_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=3 AND [name]=N'Destination B1' AND [description]=N'Destination B1 — 527 từ, các mức CEFR: B1.' AND [level]=N'B1' AND [content_version]=9) THROW 51000,N'Dữ liệu vocabulary_sets đã đổi; dừng để rà lại.',1;

IF (SELECT COUNT(*) FROM [tnenglish_vocabulary].dbo.[vocabulary_sets])<>6 THROW 51000,N'Số dòng vocabulary_sets đã thay đổi.',1;
SELECT * INTO [tnenglish_vocabulary].dbo.[classification_migration_083_before_vocabulary_sets] FROM [tnenglish_vocabulary].dbo.[vocabulary_sets] WITH(UPDLOCK,HOLDLOCK);

/* Kiểm tra optimistic pre-image của tnenglish_vocabulary.word_sets để không đè chỉnh sửa mới. */
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=24 AND [name]=N'Unit 1 – A1 - Part 1' AND [description]=N'A1 - Part 1 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=25 AND [name]=N'Unit 2 – A1 - Part 2' AND [description]=N'A1 - Part 2 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=26 AND [name]=N'Unit 3 – A1 - Part 3' AND [description]=N'A1 - Part 3 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=27 AND [name]=N'Unit 4 – A1 - Part 4' AND [description]=N'A1 - Part 4 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=28 AND [name]=N'Unit 5 – A1 - Part 5' AND [description]=N'A1 - Part 5 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=29 AND [name]=N'Unit 6 – A1 - Part 6' AND [description]=N'A1 - Part 6 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=30 AND [name]=N'Unit 7 – A1 - Part 7' AND [description]=N'A1 - Part 7 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=31 AND [name]=N'Unit 8 – A1 - Part 8' AND [description]=N'A1 - Part 8 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=32 AND [name]=N'Unit 9 – A1 - Part 9' AND [description]=N'A1 - Part 9 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=100 AND [name]=N'Unit 10 – A1 - Part 10' AND [description]=N'A1 - Part 10 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=101 AND [name]=N'Unit 11 – A1 - Part 11' AND [description]=N'A1 - Part 11 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=102 AND [name]=N'Unit 12 – A1 - Part 12' AND [description]=N'A1 - Part 12 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=103 AND [name]=N'Unit 13 – A1 - Part 13' AND [description]=N'A1 - Part 13 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=104 AND [name]=N'Unit 14 – A1 - Part 14' AND [description]=N'A1 - Part 14 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=105 AND [name]=N'Unit 15 – A1 - Part 15' AND [description]=N'A1 - Part 15 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=106 AND [name]=N'Unit 16 – A1 - Part 16' AND [description]=N'A1 - Part 16 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=107 AND [name]=N'Unit 17 – A1 - Part 17' AND [description]=N'A1 - Part 17 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=108 AND [name]=N'Unit 18 – A1 - Part 18' AND [description]=N'A1 - Part 18 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=109 AND [name]=N'Unit 19 – A1 - Part 19' AND [description]=N'A1 - Part 19 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=110 AND [name]=N'Unit 20 – A1 - Part 20' AND [description]=N'A1 - Part 20 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=111 AND [name]=N'Unit 21 – A1 - Part 21' AND [description]=N'A1 - Part 21 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=112 AND [name]=N'Unit 22 – A1 - Part 22' AND [description]=N'A1 - Part 22 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=113 AND [name]=N'Unit 23 – A1 - Part 23' AND [description]=N'A1 - Part 23 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=114 AND [name]=N'Unit 24 – A1 - Part 24' AND [description]=N'A1 - Part 24 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=115 AND [name]=N'Unit 25 – A1 - Part 25' AND [description]=N'A1 - Part 25 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=116 AND [name]=N'Unit 26 – A1 - Part 26' AND [description]=N'A1 - Part 26 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=117 AND [name]=N'Unit 27 – A1 - Part 27' AND [description]=N'A1 - Part 27 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=118 AND [name]=N'Unit 28 – A1 - Part 28' AND [description]=N'A1 - Part 28 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=119 AND [name]=N'Unit 29 – A1 - Part 29' AND [description]=N'A1 - Part 29 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=120 AND [name]=N'Unit 30 – A1 - Part 30' AND [description]=N'A1 - Part 30 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=121 AND [name]=N'Unit 31 – A1 - Part 31' AND [description]=N'A1 - Part 31 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=122 AND [name]=N'Unit 32 – A1 - Part 32' AND [description]=N'A1 - Part 32 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=123 AND [name]=N'Unit 33 – A1 - Part 33' AND [description]=N'A1 - Part 33 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=124 AND [name]=N'Unit 34 – A1 - Part 34' AND [description]=N'A1 - Part 34 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=125 AND [name]=N'Unit 35 – A1 - Part 35' AND [description]=N'A1 - Part 35 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=126 AND [name]=N'Unit 36 – A1 - Part 36' AND [description]=N'A1 - Part 36 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=127 AND [name]=N'Unit 37 – A1 - Part 37' AND [description]=N'A1 - Part 37 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=128 AND [name]=N'Unit 38 – A1 - Part 38' AND [description]=N'A1 - Part 38 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=129 AND [name]=N'Unit 39 – A1 - Part 39' AND [description]=N'A1 - Part 39 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=130 AND [name]=N'Unit 40 – A1 - Part 40' AND [description]=N'A1 - Part 40 — CEFR A1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'A1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=33 AND [name]=N'Unit 1 – 03. Fun and games - Part 1' AND [description]=N'03. Fun and games - Part 1 — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=34 AND [name]=N'Unit 2 – 03. Fun and games - Part 2' AND [description]=N'03. Fun and games - Part 2 — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=35 AND [name]=N'Unit 3 – 06. Learning and doing - Part 1' AND [description]=N'06. Learning and doing - Part 1 — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=36 AND [name]=N'Unit 4 – 06. Learning and doing - Part 2' AND [description]=N'06. Learning and doing - Part 2 — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=37 AND [name]=N'Unit 5 – 09. Coming and going - Part 1' AND [description]=N'09. Coming and going - Part 1 — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=38 AND [name]=N'Unit 6 – 09. Coming and going - Part 2' AND [description]=N'09. Coming and going - Part 2 — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=39 AND [name]=N'Unit 7 – 12. Friends and relations - Part 1' AND [description]=N'12. Friends and relations - Part 1 — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=40 AND [name]=N'Unit 8 – 12. Friends and relations - Part 2' AND [description]=N'12. Friends and relations - Part 2 — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=41 AND [name]=N'Unit 9 – 15. Buying and selling - Part 1' AND [description]=N'15. Buying and selling - Part 1 — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=52 AND [name]=N'Unit 1 – 01. Contract' AND [description]=N'01. Contract — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=53 AND [name]=N'Unit 2 – 02. Marketing' AND [description]=N'02. Marketing — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=54 AND [name]=N'Unit 3 – 03. Warranties' AND [description]=N'03. Warranties — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=55 AND [name]=N'Unit 4 – 04. Business Planning' AND [description]=N'04. Business Planning — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=56 AND [name]=N'Unit 5 – 05. Conferences' AND [description]=N'05. Conferences — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=57 AND [name]=N'Unit 6 – 06. Computers and Internet' AND [description]=N'06. Computers and Internet — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=58 AND [name]=N'Unit 7 – 07. Office Technology' AND [description]=N'07. Office Technology — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=59 AND [name]=N'Unit 8 – 08. Office Procedures' AND [description]=N'08. Office Procedures — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=60 AND [name]=N'Unit 9 – 09. Electronics' AND [description]=N'09. Electronics — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=61 AND [name]=N'Unit 10 – 10. Correspondence' AND [description]=N'10. Correspondence — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=62 AND [name]=N'Unit 11 – 11. Job Advertising and Recruiting' AND [description]=N'11. Job Advertising and Recruiting — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=63 AND [name]=N'Unit 12 – 12. Applying and Interviewing' AND [description]=N'12. Applying and Interviewing — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=64 AND [name]=N'Unit 13 – 13. Hiring and Training' AND [description]=N'13. Hiring and Training — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=65 AND [name]=N'Unit 14 – 14. Salaries and Benefits' AND [description]=N'14. Salaries and Benefits — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=66 AND [name]=N'Unit 1 – Part 1' AND [description]=N'Part 1 — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=67 AND [name]=N'Unit 2 – Part 2' AND [description]=N'Part 2 — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=68 AND [name]=N'Unit 3 – Part 3' AND [description]=N'Part 3 — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=69 AND [name]=N'Unit 4 – Part 4' AND [description]=N'Part 4 — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=70 AND [name]=N'Unit 5 – Part 5' AND [description]=N'Part 5 — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=71 AND [name]=N'Unit 6 – Part 6' AND [description]=N'Part 6 — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=72 AND [name]=N'Unit 7 – Part 7' AND [description]=N'Part 7 — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=73 AND [name]=N'Unit 8 – Part 8' AND [description]=N'Part 8 — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=74 AND [name]=N'Unit 9 – Part 9' AND [description]=N'Part 9 — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=75 AND [name]=N'Unit 1 – Part 1' AND [description]=N'Part 1 — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=76 AND [name]=N'Unit 2 – Part 2' AND [description]=N'Part 2 — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=77 AND [name]=N'Unit 3 – Part 3' AND [description]=N'Part 3 — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=78 AND [name]=N'Unit 4 – Part 4' AND [description]=N'Part 4 — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=79 AND [name]=N'Unit 5 – Part 5' AND [description]=N'Part 5 — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=80 AND [name]=N'Unit 6 – Part 6' AND [description]=N'Part 6 — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=81 AND [name]=N'Unit 7 – Part 7' AND [description]=N'Part 7 — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=82 AND [name]=N'Unit 8 – Part 8' AND [description]=N'Part 8 — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=83 AND [name]=N'Unit 9 – Part 9' AND [description]=N'Part 9 — CEFR n/a.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=84 AND [name]=N'Unit 10 – 15. Buying and selling - Part 2' AND [description]=N'15. Buying and selling - Part 2 — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=131 AND [name]=N'Unit 15 – 15. Promotions, Pensions, and Awards' AND [description]=N'15. Promotions, Pensions, and Awards — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=132 AND [name]=N'Unit 16 – 16. Shopping' AND [description]=N'16. Shopping — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=133 AND [name]=N'Unit 17 – 17. Ordering Supplies' AND [description]=N'17. Ordering Supplies — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=85 AND [name]=N'Unit 11 – 18. Inventions and discoveries - Part 1' AND [description]=N'18. Inventions and discoveries - Part 1 — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=86 AND [name]=N'Unit 12 – 18. Inventions and discoveries - Part 2' AND [description]=N'18. Inventions and discoveries - Part 2 — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=134 AND [name]=N'Unit 18 – 18. Shipping' AND [description]=N'18. Shipping — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=135 AND [name]=N'Unit 19 – 19. Invoices' AND [description]=N'19. Invoices — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=136 AND [name]=N'Unit 20 – 20. Inventory' AND [description]=N'20. Inventory — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=137 AND [name]=N'Unit 21 – 21. Banking' AND [description]=N'21. Banking — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=87 AND [name]=N'Unit 13 – 21. Sending and receiving - Part 1' AND [description]=N'21. Sending and receiving - Part 1 — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=88 AND [name]=N'Unit 14 – 21. Sending and receiving - Part 2' AND [description]=N'21. Sending and receiving - Part 2 — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=138 AND [name]=N'Unit 22 – 22. Accounting' AND [description]=N'22. Accounting — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=139 AND [name]=N'Unit 23 – 23. Investments' AND [description]=N'23. Investments — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=89 AND [name]=N'Unit 15 – 24. People and daily life - Part 1' AND [description]=N'24. People and daily life - Part 1 — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=90 AND [name]=N'Unit 16 – 24. People and daily life - Part 2' AND [description]=N'24. People and daily life - Part 2 — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=140 AND [name]=N'Unit 24 – 24. Taxes' AND [description]=N'24. Taxes — CEFR B1.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B1') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=42 AND [name]=N'Unit 1 – 02. Travel and transport - Part 1' AND [description]=N'02. Travel and transport - Part 1 — CEFR B2.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B2') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=43 AND [name]=N'Unit 2 – 02. Travel and transport - Part 2' AND [description]=N'02. Travel and transport - Part 2 — CEFR B2.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B2') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=44 AND [name]=N'Unit 3 – 02. Travel and transport - Part 3' AND [description]=N'02. Travel and transport - Part 3 — CEFR B2.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B2') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=45 AND [name]=N'Unit 4 – 04. Hobbies,sport and games - Part 1' AND [description]=N'04. Hobbies,sport and games - Part 1 — CEFR B2.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B2') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=46 AND [name]=N'Unit 5 – 04. Hobbies,sport and games - Part 2' AND [description]=N'04. Hobbies,sport and games - Part 2 — CEFR B2.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B2') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=47 AND [name]=N'Unit 6 – 06. Science and technology - Part 1' AND [description]=N'06. Science and technology - Part 1 — CEFR B2.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B2') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=48 AND [name]=N'Unit 7 – 06. Science and technology - Part 2' AND [description]=N'06. Science and technology - Part 2 — CEFR B2.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B2') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=49 AND [name]=N'Unit 8 – 08. The media - Part 1' AND [description]=N'08. The media - Part 1 — CEFR B2.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B2') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=50 AND [name]=N'Unit 9 – 08. The media - Part 2' AND [description]=N'08. The media - Part 2 — CEFR B2.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B2') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=51 AND [name]=N'Unit 10 – 10. People and society - Part 1' AND [description]=N'10. People and society - Part 1 — CEFR B2.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B2') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=91 AND [name]=N'Unit 11 – 10. People and society - Part 2' AND [description]=N'10. People and society - Part 2 — CEFR B2.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B2') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=92 AND [name]=N'Unit 12 – 10. People and society - Part 3' AND [description]=N'10. People and society - Part 3 — CEFR B2.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B2') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=93 AND [name]=N'Unit 13 – 12. The law and crime - Part 1' AND [description]=N'12. The law and crime - Part 1 — CEFR B2.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B2') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=94 AND [name]=N'Unit 14 – 12. The law and crime - Part 2' AND [description]=N'12. The law and crime - Part 2 — CEFR B2.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B2') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=95 AND [name]=N'Unit 15 – 12. The law and crime - Part 3' AND [description]=N'12. The law and crime - Part 3 — CEFR B2.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B2') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=96 AND [name]=N'Unit 16 – 14. Health and fitness - Part 1' AND [description]=N'14. Health and fitness - Part 1 — CEFR B2.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B2') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=97 AND [name]=N'Unit 17 – 14. Health and fitness - Part 2' AND [description]=N'14. Health and fitness - Part 2 — CEFR B2.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B2') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=98 AND [name]=N'Unit 18 – 14. Health and fitness - Part 3' AND [description]=N'14. Health and fitness - Part 3 — CEFR B2.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B2') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=99 AND [name]=N'Unit 19 – 16. Food and drink - Part 1' AND [description]=N'16. Food and drink - Part 1 — CEFR B2.' AND [group_key] IS NULL AND [group_label] IS NULL AND [group_sort_order] IS NULL AND [cefr_level]=N'B2') THROW 51000,N'Dữ liệu word_sets đã đổi; dừng để rà lại.',1;

IF (SELECT COUNT(*) FROM [tnenglish_vocabulary].dbo.[word_sets])<>117 THROW 51000,N'Số dòng word_sets đã thay đổi.',1;
SELECT * INTO [tnenglish_vocabulary].dbo.[classification_migration_083_before_word_sets] FROM [tnenglish_vocabulary].dbo.[word_sets] WITH(UPDLOCK,HOLDLOCK);

/* Kiểm tra optimistic pre-image của tnenglish_vocabulary.categories để không đè chỉnh sửa mới. */
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[categories] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=2 AND [name]=N'Từ vựng Oxford 5000' AND [description]=N'Bộ từ vựng "Oxford 5000" — 167 từ theo chủ đề (nguồn: senglish.net, bộ FREE).') THROW 51000,N'Dữ liệu categories đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[categories] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=3 AND [name]=N'Từ vựng Destination B1' AND [description]=N'Bộ từ vựng "Destination B1" — 167 từ theo chủ đề (nguồn: senglish.net, bộ FREE).') THROW 51000,N'Dữ liệu categories đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[categories] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=4 AND [name]=N'Từ vựng Destination B2' AND [description]=N'Bộ từ vựng "Destination B2" — 167 từ theo chủ đề (nguồn: senglish.net, bộ FREE).') THROW 51000,N'Dữ liệu categories đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[categories] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=5 AND [name]=N'Từ vựng 600 Essential Words for the TOEIC' AND [description]=N'Bộ từ vựng "600 Essential Words for the TOEIC" — 167 từ theo chủ đề (nguồn: senglish.net, bộ FREE).') THROW 51000,N'Dữ liệu categories đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[categories] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=6 AND [name]=N'Từ vựng IELTS Cambridge 11' AND [description]=N'Bộ từ vựng "IELTS Cambridge 11" — 166 từ theo chủ đề (nguồn: senglish.net, bộ FREE).') THROW 51000,N'Dữ liệu categories đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[categories] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=7 AND [name]=N'Từ vựng IELTS Cambridge 10' AND [description]=N'Bộ từ vựng "IELTS Cambridge 10" — 166 từ theo chủ đề (nguồn: senglish.net, bộ FREE).') THROW 51000,N'Dữ liệu categories đã đổi; dừng để rà lại.',1;

IF (SELECT COUNT(*) FROM [tnenglish_vocabulary].dbo.[categories])<>6 THROW 51000,N'Số dòng categories đã thay đổi.',1;
SELECT * INTO [tnenglish_vocabulary].dbo.[classification_migration_083_before_categories] FROM [tnenglish_vocabulary].dbo.[categories] WITH(UPDLOCK,HOLDLOCK);

/* Kiểm tra optimistic pre-image của tnenglish_vocabulary.module_topics để không đè chỉnh sửa mới. */
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[module_topics] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=1 AND [name]=N'Du lịch' AND [description]=N'Sân bay, khách sạn và những chuyến đi.' AND [topic_version]=0) THROW 51000,N'Dữ liệu module_topics đã đổi; dừng để rà lại.',1;

IF (SELECT COUNT(*) FROM [tnenglish_vocabulary].dbo.[module_topics])<>1 THROW 51000,N'Số dòng module_topics đã thay đổi.',1;
SELECT * INTO [tnenglish_vocabulary].dbo.[classification_migration_083_before_module_topics] FROM [tnenglish_vocabulary].dbo.[module_topics] WITH(UPDLOCK,HOLDLOCK);

/* Kiểm tra optimistic pre-image của tnenglish_vocabulary.vocabulary_collection_topics để không đè chỉnh sửa mới. */
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.[vocabulary_collection_topics] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=1 AND [collection_id]=2 AND [topic_id]=1) THROW 51000,N'Dữ liệu vocabulary_collection_topics đã đổi; dừng để rà lại.',1;

IF (SELECT COUNT(*) FROM [tnenglish_vocabulary].dbo.[vocabulary_collection_topics])<>1 THROW 51000,N'Số dòng vocabulary_collection_topics đã thay đổi.',1;
SELECT * INTO [tnenglish_vocabulary].dbo.[classification_migration_083_before_vocabulary_collection_topics] FROM [tnenglish_vocabulary].dbo.[vocabulary_collection_topics] WITH(UPDLOCK,HOLDLOCK);

/* Kiểm tra optimistic pre-image của tnenglish_dictation.dictation_lessons để không đè chỉnh sửa mới. */
IF NOT EXISTS(SELECT 1 FROM [tnenglish_dictation].dbo.[dictation_lessons] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=41 AND [title]=N'Daily Dictation 1 - Nghe Chép Chính Tả - LEVEL A1 - Easy Learning English' AND [description] IS NULL AND [level]=N'A1') THROW 51000,N'Dữ liệu dictation_lessons đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_dictation].dbo.[dictation_lessons] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=43 AND [title]=N'Daily Dictation 1 - Nghe Chép Chính Tả - LEVEL A1 - Easy Learning English' AND [description] IS NULL AND [level] IS NULL) THROW 51000,N'Dữ liệu dictation_lessons đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_dictation].dbo.[dictation_lessons] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=44 AND [title]=N'Daily Dictation 3 - Nghe Chép Chính Tả - LEVEL A1 - Easy Learning English' AND [description] IS NULL AND [level]=N'B1') THROW 51000,N'Dữ liệu dictation_lessons đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_dictation].dbo.[dictation_lessons] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=46 AND [title]=N'Job Interview in English 💼 | Common Questions & Easy Answers for Beginners (A1–A2)' AND [description] IS NULL AND [level]=N'A2') THROW 51000,N'Dữ liệu dictation_lessons đã đổi; dừng để rà lại.',1;

IF (SELECT COUNT(*) FROM [tnenglish_dictation].dbo.[dictation_lessons])<>4 THROW 51000,N'Số dòng dictation_lessons đã thay đổi.',1;
SELECT * INTO [tnenglish_dictation].dbo.[classification_migration_083_before_dictation_lessons] FROM [tnenglish_dictation].dbo.[dictation_lessons] WITH(UPDLOCK,HOLDLOCK);

/* Kiểm tra optimistic pre-image của tnenglish_dictation.dictation_lesson_topics để không đè chỉnh sửa mới. */
IF NOT EXISTS(SELECT 1 FROM [tnenglish_dictation].dbo.[dictation_lesson_topics] WITH(UPDLOCK,HOLDLOCK) WHERE [lesson_id]=44 AND [topic_id]=1 AND [version]=2) THROW 51000,N'Dữ liệu dictation_lesson_topics đã đổi; dừng để rà lại.',1;

IF (SELECT COUNT(*) FROM [tnenglish_dictation].dbo.[dictation_lesson_topics])<>1 THROW 51000,N'Số dòng dictation_lesson_topics đã thay đổi.',1;
SELECT * INTO [tnenglish_dictation].dbo.[classification_migration_083_before_dictation_lesson_topics] FROM [tnenglish_dictation].dbo.[dictation_lesson_topics] WITH(UPDLOCK,HOLDLOCK);

/* Kiểm tra optimistic pre-image của tnenglish_dictation.module_topics để không đè chỉnh sửa mới. */
IF NOT EXISTS(SELECT 1 FROM [tnenglish_dictation].dbo.[module_topics] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=1 AND [name]=N'Du lịch' AND [description]=N'Sân bay, khách sạn và những chuyến đi.' AND [topic_version]=0) THROW 51000,N'Dữ liệu module_topics đã đổi; dừng để rà lại.',1;

IF (SELECT COUNT(*) FROM [tnenglish_dictation].dbo.[module_topics])<>1 THROW 51000,N'Số dòng module_topics đã thay đổi.',1;
SELECT * INTO [tnenglish_dictation].dbo.[classification_migration_083_before_module_topics] FROM [tnenglish_dictation].dbo.[module_topics] WITH(UPDLOCK,HOLDLOCK);

/* Kiểm tra optimistic pre-image của tnenglish_shadowing.shadowing_lessons để không đè chỉnh sửa mới. */
IF NOT EXISTS(SELECT 1 FROM [tnenglish_shadowing].dbo.[shadowing_lessons] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=41 AND [title]=N'Daily Dictation 1 - Nghe Chép Chính Tả - LEVEL A1 - Easy Learning English' AND [description] IS NULL AND [level]=N'A1' AND [topic_id] IS NULL AND [content_version]=0) THROW 51000,N'Dữ liệu shadowing_lessons đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_shadowing].dbo.[shadowing_lessons] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=43 AND [title]=N'Daily Dictation 1 - Nghe Chép Chính Tả - LEVEL A1 - Easy Learning English' AND [description] IS NULL AND [level] IS NULL AND [topic_id] IS NULL AND [content_version]=0) THROW 51000,N'Dữ liệu shadowing_lessons đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_shadowing].dbo.[shadowing_lessons] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=44 AND [title]=N'Daily Dictation 3 - Nghe Chép Chính Tả - LEVEL A1 - Easy Learning English' AND [description] IS NULL AND [level]=N'B1' AND [topic_id]=1 AND [content_version]=0) THROW 51000,N'Dữ liệu shadowing_lessons đã đổi; dừng để rà lại.',1;

IF (SELECT COUNT(*) FROM [tnenglish_shadowing].dbo.[shadowing_lessons])<>3 THROW 51000,N'Số dòng shadowing_lessons đã thay đổi.',1;
SELECT * INTO [tnenglish_shadowing].dbo.[classification_migration_083_before_shadowing_lessons] FROM [tnenglish_shadowing].dbo.[shadowing_lessons] WITH(UPDLOCK,HOLDLOCK);

/* Kiểm tra optimistic pre-image của tnenglish_shadowing.module_topics để không đè chỉnh sửa mới. */
IF NOT EXISTS(SELECT 1 FROM [tnenglish_shadowing].dbo.[module_topics] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=1 AND [name]=N'Du lịch' AND [description]=N'Sân bay, khách sạn và những chuyến đi.' AND [topic_version]=4) THROW 51000,N'Dữ liệu module_topics đã đổi; dừng để rà lại.',1;

IF (SELECT COUNT(*) FROM [tnenglish_shadowing].dbo.[module_topics])<>1 THROW 51000,N'Số dòng module_topics đã thay đổi.',1;
SELECT * INTO [tnenglish_shadowing].dbo.[classification_migration_083_before_module_topics] FROM [tnenglish_shadowing].dbo.[module_topics] WITH(UPDLOCK,HOLDLOCK);

/* Xác minh metadata nguồn của Speaking trong transaction; không cập nhật tình huống hoặc phiên học. */
IF NOT EXISTS(SELECT 1 FROM [tnenglish_speaking].dbo.[speaking_scenarios] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=N'48CA0000-0000-4000-8000-000000000007' AND [level]=N'B1' AND [status]=N'PUBLISHED' AND [topic_ids_json]=N'[1]' AND [published_version]=1 AND [updated_at]=N'2026-11-26T06:46:10.1599156') THROW 51000,N'Dữ liệu speaking_scenarios đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_speaking].dbo.[speaking_scenarios] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=N'48CA0000-0000-4000-8000-000000000008' AND [level]=N'B2' AND [status]=N'PUBLISHED' AND [topic_ids_json]=N'[3]' AND [published_version]=1 AND [updated_at]=N'2026-11-26T06:46:10.1599156') THROW 51000,N'Dữ liệu speaking_scenarios đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_speaking].dbo.[speaking_scenarios] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=N'48CA0000-0000-4000-8000-000000000006' AND [level]=N'A1' AND [status]=N'PUBLISHED' AND [topic_ids_json]=N'[2]' AND [published_version]=1 AND [updated_at]=N'2026-11-26T06:46:10.1589111') THROW 51000,N'Dữ liệu speaking_scenarios đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_speaking].dbo.[speaking_scenarios] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=N'48CA0000-0000-4000-8000-000000000004' AND [level]=N'B2' AND [status]=N'PUBLISHED' AND [topic_ids_json]=N'[3]' AND [published_version]=1 AND [updated_at]=N'2026-11-26T06:46:10.1534160') THROW 51000,N'Dữ liệu speaking_scenarios đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_speaking].dbo.[speaking_scenarios] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=N'48CA0000-0000-4000-8000-000000000005' AND [level]=N'C1' AND [status]=N'PUBLISHED' AND [topic_ids_json]=N'[5]' AND [published_version]=1 AND [updated_at]=N'2026-11-26T06:46:10.1534160') THROW 51000,N'Dữ liệu speaking_scenarios đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_speaking].dbo.[speaking_scenarios] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=N'48CA0000-0000-4000-8000-000000000003' AND [level]=N'B1' AND [status]=N'PUBLISHED' AND [topic_ids_json]=N'[4]' AND [published_version]=1 AND [updated_at]=N'2026-11-26T06:46:10.1524158') THROW 51000,N'Dữ liệu speaking_scenarios đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_speaking].dbo.[speaking_scenarios] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=N'48CA0000-0000-4000-8000-000000000001' AND [level]=N'A2' AND [status]=N'PUBLISHED' AND [topic_ids_json]=N'[2]' AND [published_version]=1 AND [updated_at]=N'2026-11-26T06:46:10.1514089') THROW 51000,N'Dữ liệu speaking_scenarios đã đổi; dừng để rà lại.',1;
IF NOT EXISTS(SELECT 1 FROM [tnenglish_speaking].dbo.[speaking_scenarios] WITH(UPDLOCK,HOLDLOCK) WHERE [id]=N'48CA0000-0000-4000-8000-000000000002' AND [level]=N'A2' AND [status]=N'PUBLISHED' AND [topic_ids_json]=N'[1]' AND [published_version]=1 AND [updated_at]=N'2026-11-26T06:46:10.1514089') THROW 51000,N'Dữ liệu speaking_scenarios đã đổi; dừng để rà lại.',1;

CREATE TABLE tnenglish_vocabulary.dbo.classification_migration_083_control(state nvarchar(20) NOT NULL,applied_at datetimeoffset NOT NULL,rolled_back_at datetimeoffset NULL,source_sha256 varchar(64) NOT NULL);
INSERT tnenglish_vocabulary.dbo.classification_migration_083_control VALUES(N'APPLYING',SYSDATETIMEOFFSET(),NULL,N'443a764b84b9c8edee2c2c4d967029387b5a7ef153ff00031030166813d95a5b');

EXEC sys.sp_executesql N'/* Tạo danh mục tham chiếu độc lập trong tnenglish_dictation; không FK xuyên database. */
USE [tnenglish_dictation];
CREATE TABLE [tnenglish_dictation].dbo.cefr_levels(code nvarchar(2) NOT NULL PRIMARY KEY,sort_order int NOT NULL UNIQUE,name_vi nvarchar(100) NOT NULL,name_en nvarchar(100) NOT NULL,description_vi nvarchar(1000) NOT NULL,description_en nvarchar(1000) NOT NULL,reference_url nvarchar(500) NOT NULL,CHECK(code IN (''A1'',''A2'',''B1'',''B2'',''C1'',''C2'')));
CREATE TABLE [tnenglish_dictation].dbo.learning_goals(code nvarchar(30) NOT NULL PRIMARY KEY,sort_order int NOT NULL UNIQUE,name_vi nvarchar(100) NOT NULL,name_en nvarchar(100) NOT NULL,description_vi nvarchar(500) NOT NULL,description_en nvarchar(500) NOT NULL);
CREATE TABLE [tnenglish_dictation].dbo.content_classifications(content_kind nvarchar(20) NOT NULL,content_id nvarchar(100) NOT NULL,level_basis nvarchar(30) NOT NULL,evidence nvarchar(2000) NULL,reviewed_level nvarchar(20) NULL,classification_version bigint NOT NULL DEFAULT 0,PRIMARY KEY(content_kind,content_id),CHECK(classification_version>=0),CHECK(level_basis IN (''SOURCE'',''EDITORIAL'',''UNREVIEWED'',''UNSPECIFIED'',''NOT_APPLICABLE'',''CONFLICT'')));
CREATE TABLE [tnenglish_dictation].dbo.content_learning_goals(content_kind nvarchar(20) NOT NULL,content_id nvarchar(100) NOT NULL,goal_code nvarchar(30) NOT NULL,PRIMARY KEY(content_kind,content_id,goal_code),FOREIGN KEY(goal_code) REFERENCES dbo.learning_goals(code));
CREATE TABLE [tnenglish_dictation].dbo.content_classification_audit(id bigint IDENTITY PRIMARY KEY,content_kind nvarchar(20) NOT NULL,content_id nvarchar(100) NOT NULL,actor nvarchar(200) NOT NULL,goal_codes nvarchar(500) NOT NULL,classification_version bigint NOT NULL,created_at datetimeoffset NOT NULL DEFAULT SYSDATETIMEOFFSET());
/* Mô tả tóm tắt biên tập dựa trên Hội đồng châu Âu, không phải chứng nhận hay rubric chấm điểm. */';

INSERT [tnenglish_dictation].dbo.cefr_levels VALUES
(N'A1',1,N'Sơ cấp',N'Beginner',N'Hiểu và dùng các cách diễn đạt rất cơ bản trong tình huống quen thuộc.',N'Understands and uses very basic expressions in familiar situations.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'A2',2,N'Cơ bản',N'Elementary',N'Giao tiếp đơn giản về nhu cầu trực tiếp và các hoạt động thường ngày.',N'Communicates simply about immediate needs and routine activities.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'B1',3,N'Trung cấp',N'Intermediate',N'Hiểu ý chính và xử lý nhiều tình huống quen thuộc trong học tập, công việc và đời sống.',N'Understands main points and handles many familiar study, work and everyday situations.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'B2',4,N'Trung cấp cao',N'Upper-intermediate',N'Hiểu nội dung phức tạp và tương tác tương đối tự nhiên, trình bày quan điểm rõ ràng.',N'Understands complex content, interacts with relative fluency and explains viewpoints clearly.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'C1',5,N'Nâng cao',N'Advanced',N'Sử dụng ngôn ngữ linh hoạt, hiệu quả với nội dung dài, phức tạp và hàm ý.',N'Uses language flexibly and effectively with extended, complex and implicit content.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'C2',6,N'Thành thạo',N'Proficient',N'Hiểu gần như mọi nội dung và diễn đạt chính xác các sắc thái tinh tế.',N'Understands virtually all content and expresses fine shades of meaning precisely.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');

INSERT [tnenglish_dictation].dbo.learning_goals VALUES
(N'GENERAL',1,N'Tiếng Anh tổng quát',N'General English',N'Phát triển tiếng Anh nền tảng theo kỹ năng.',N'Develops general English across language skills.'),
(N'COMMUNICATION',2,N'Giao tiếp',N'Communication',N'Luyện giao tiếp trong các tình huống thực tế.',N'Practises communication in real-life situations.'),
(N'WORKPLACE',3,N'Tiếng Anh công việc',N'Workplace English',N'Tiếng Anh phục vụ công việc và môi trường nghề nghiệp.',N'English for work and professional situations.'),
(N'TOEIC',4,N'TOEIC',N'TOEIC',N'Nội dung hướng tới TOEIC; không tự quy đổi sang CEFR hoặc điểm mục tiêu.',N'TOEIC-oriented content; no automatic CEFR or target-score conversion.'),
(N'IELTS',5,N'IELTS',N'IELTS',N'Nội dung hướng tới IELTS; không tự gán band điểm hoặc mức CEFR.',N'IELTS-oriented content; no automatic band or CEFR assignment.');

EXEC sys.sp_executesql N'/* Tạo danh mục tham chiếu độc lập trong tnenglish_shadowing; không FK xuyên database. */
USE [tnenglish_shadowing];
CREATE TABLE [tnenglish_shadowing].dbo.cefr_levels(code nvarchar(2) NOT NULL PRIMARY KEY,sort_order int NOT NULL UNIQUE,name_vi nvarchar(100) NOT NULL,name_en nvarchar(100) NOT NULL,description_vi nvarchar(1000) NOT NULL,description_en nvarchar(1000) NOT NULL,reference_url nvarchar(500) NOT NULL,CHECK(code IN (''A1'',''A2'',''B1'',''B2'',''C1'',''C2'')));
CREATE TABLE [tnenglish_shadowing].dbo.learning_goals(code nvarchar(30) NOT NULL PRIMARY KEY,sort_order int NOT NULL UNIQUE,name_vi nvarchar(100) NOT NULL,name_en nvarchar(100) NOT NULL,description_vi nvarchar(500) NOT NULL,description_en nvarchar(500) NOT NULL);
CREATE TABLE [tnenglish_shadowing].dbo.content_classifications(content_kind nvarchar(20) NOT NULL,content_id nvarchar(100) NOT NULL,level_basis nvarchar(30) NOT NULL,evidence nvarchar(2000) NULL,reviewed_level nvarchar(20) NULL,classification_version bigint NOT NULL DEFAULT 0,PRIMARY KEY(content_kind,content_id),CHECK(classification_version>=0),CHECK(level_basis IN (''SOURCE'',''EDITORIAL'',''UNREVIEWED'',''UNSPECIFIED'',''NOT_APPLICABLE'',''CONFLICT'')));
CREATE TABLE [tnenglish_shadowing].dbo.content_learning_goals(content_kind nvarchar(20) NOT NULL,content_id nvarchar(100) NOT NULL,goal_code nvarchar(30) NOT NULL,PRIMARY KEY(content_kind,content_id,goal_code),FOREIGN KEY(goal_code) REFERENCES dbo.learning_goals(code));
CREATE TABLE [tnenglish_shadowing].dbo.content_classification_audit(id bigint IDENTITY PRIMARY KEY,content_kind nvarchar(20) NOT NULL,content_id nvarchar(100) NOT NULL,actor nvarchar(200) NOT NULL,goal_codes nvarchar(500) NOT NULL,classification_version bigint NOT NULL,created_at datetimeoffset NOT NULL DEFAULT SYSDATETIMEOFFSET());
/* Mô tả tóm tắt biên tập dựa trên Hội đồng châu Âu, không phải chứng nhận hay rubric chấm điểm. */';

INSERT [tnenglish_shadowing].dbo.cefr_levels VALUES
(N'A1',1,N'Sơ cấp',N'Beginner',N'Hiểu và dùng các cách diễn đạt rất cơ bản trong tình huống quen thuộc.',N'Understands and uses very basic expressions in familiar situations.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'A2',2,N'Cơ bản',N'Elementary',N'Giao tiếp đơn giản về nhu cầu trực tiếp và các hoạt động thường ngày.',N'Communicates simply about immediate needs and routine activities.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'B1',3,N'Trung cấp',N'Intermediate',N'Hiểu ý chính và xử lý nhiều tình huống quen thuộc trong học tập, công việc và đời sống.',N'Understands main points and handles many familiar study, work and everyday situations.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'B2',4,N'Trung cấp cao',N'Upper-intermediate',N'Hiểu nội dung phức tạp và tương tác tương đối tự nhiên, trình bày quan điểm rõ ràng.',N'Understands complex content, interacts with relative fluency and explains viewpoints clearly.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'C1',5,N'Nâng cao',N'Advanced',N'Sử dụng ngôn ngữ linh hoạt, hiệu quả với nội dung dài, phức tạp và hàm ý.',N'Uses language flexibly and effectively with extended, complex and implicit content.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'C2',6,N'Thành thạo',N'Proficient',N'Hiểu gần như mọi nội dung và diễn đạt chính xác các sắc thái tinh tế.',N'Understands virtually all content and expresses fine shades of meaning precisely.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');

INSERT [tnenglish_shadowing].dbo.learning_goals VALUES
(N'GENERAL',1,N'Tiếng Anh tổng quát',N'General English',N'Phát triển tiếng Anh nền tảng theo kỹ năng.',N'Develops general English across language skills.'),
(N'COMMUNICATION',2,N'Giao tiếp',N'Communication',N'Luyện giao tiếp trong các tình huống thực tế.',N'Practises communication in real-life situations.'),
(N'WORKPLACE',3,N'Tiếng Anh công việc',N'Workplace English',N'Tiếng Anh phục vụ công việc và môi trường nghề nghiệp.',N'English for work and professional situations.'),
(N'TOEIC',4,N'TOEIC',N'TOEIC',N'Nội dung hướng tới TOEIC; không tự quy đổi sang CEFR hoặc điểm mục tiêu.',N'TOEIC-oriented content; no automatic CEFR or target-score conversion.'),
(N'IELTS',5,N'IELTS',N'IELTS',N'Nội dung hướng tới IELTS; không tự gán band điểm hoặc mức CEFR.',N'IELTS-oriented content; no automatic band or CEFR assignment.');

EXEC sys.sp_executesql N'/* Tạo danh mục tham chiếu độc lập trong tnenglish_speaking; không FK xuyên database. */
USE [tnenglish_speaking];
CREATE TABLE [tnenglish_speaking].dbo.cefr_levels(code nvarchar(2) NOT NULL PRIMARY KEY,sort_order int NOT NULL UNIQUE,name_vi nvarchar(100) NOT NULL,name_en nvarchar(100) NOT NULL,description_vi nvarchar(1000) NOT NULL,description_en nvarchar(1000) NOT NULL,reference_url nvarchar(500) NOT NULL,CHECK(code IN (''A1'',''A2'',''B1'',''B2'',''C1'',''C2'')));
CREATE TABLE [tnenglish_speaking].dbo.learning_goals(code nvarchar(30) NOT NULL PRIMARY KEY,sort_order int NOT NULL UNIQUE,name_vi nvarchar(100) NOT NULL,name_en nvarchar(100) NOT NULL,description_vi nvarchar(500) NOT NULL,description_en nvarchar(500) NOT NULL);
CREATE TABLE [tnenglish_speaking].dbo.content_classifications(content_kind nvarchar(20) NOT NULL,content_id nvarchar(100) NOT NULL,level_basis nvarchar(30) NOT NULL,evidence nvarchar(2000) NULL,reviewed_level nvarchar(20) NULL,classification_version bigint NOT NULL DEFAULT 0,PRIMARY KEY(content_kind,content_id),CHECK(classification_version>=0),CHECK(level_basis IN (''SOURCE'',''EDITORIAL'',''UNREVIEWED'',''UNSPECIFIED'',''NOT_APPLICABLE'',''CONFLICT'')));
CREATE TABLE [tnenglish_speaking].dbo.content_learning_goals(content_kind nvarchar(20) NOT NULL,content_id nvarchar(100) NOT NULL,goal_code nvarchar(30) NOT NULL,PRIMARY KEY(content_kind,content_id,goal_code),FOREIGN KEY(goal_code) REFERENCES dbo.learning_goals(code));
CREATE TABLE [tnenglish_speaking].dbo.content_classification_audit(id bigint IDENTITY PRIMARY KEY,content_kind nvarchar(20) NOT NULL,content_id nvarchar(100) NOT NULL,actor nvarchar(200) NOT NULL,goal_codes nvarchar(500) NOT NULL,classification_version bigint NOT NULL,created_at datetimeoffset NOT NULL DEFAULT SYSDATETIMEOFFSET());
/* Mô tả tóm tắt biên tập dựa trên Hội đồng châu Âu, không phải chứng nhận hay rubric chấm điểm. */';

INSERT [tnenglish_speaking].dbo.cefr_levels VALUES
(N'A1',1,N'Sơ cấp',N'Beginner',N'Hiểu và dùng các cách diễn đạt rất cơ bản trong tình huống quen thuộc.',N'Understands and uses very basic expressions in familiar situations.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'A2',2,N'Cơ bản',N'Elementary',N'Giao tiếp đơn giản về nhu cầu trực tiếp và các hoạt động thường ngày.',N'Communicates simply about immediate needs and routine activities.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'B1',3,N'Trung cấp',N'Intermediate',N'Hiểu ý chính và xử lý nhiều tình huống quen thuộc trong học tập, công việc và đời sống.',N'Understands main points and handles many familiar study, work and everyday situations.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'B2',4,N'Trung cấp cao',N'Upper-intermediate',N'Hiểu nội dung phức tạp và tương tác tương đối tự nhiên, trình bày quan điểm rõ ràng.',N'Understands complex content, interacts with relative fluency and explains viewpoints clearly.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'C1',5,N'Nâng cao',N'Advanced',N'Sử dụng ngôn ngữ linh hoạt, hiệu quả với nội dung dài, phức tạp và hàm ý.',N'Uses language flexibly and effectively with extended, complex and implicit content.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'C2',6,N'Thành thạo',N'Proficient',N'Hiểu gần như mọi nội dung và diễn đạt chính xác các sắc thái tinh tế.',N'Understands virtually all content and expresses fine shades of meaning precisely.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');

INSERT [tnenglish_speaking].dbo.learning_goals VALUES
(N'GENERAL',1,N'Tiếng Anh tổng quát',N'General English',N'Phát triển tiếng Anh nền tảng theo kỹ năng.',N'Develops general English across language skills.'),
(N'COMMUNICATION',2,N'Giao tiếp',N'Communication',N'Luyện giao tiếp trong các tình huống thực tế.',N'Practises communication in real-life situations.'),
(N'WORKPLACE',3,N'Tiếng Anh công việc',N'Workplace English',N'Tiếng Anh phục vụ công việc và môi trường nghề nghiệp.',N'English for work and professional situations.'),
(N'TOEIC',4,N'TOEIC',N'TOEIC',N'Nội dung hướng tới TOEIC; không tự quy đổi sang CEFR hoặc điểm mục tiêu.',N'TOEIC-oriented content; no automatic CEFR or target-score conversion.'),
(N'IELTS',5,N'IELTS',N'IELTS',N'Nội dung hướng tới IELTS; không tự gán band điểm hoặc mức CEFR.',N'IELTS-oriented content; no automatic band or CEFR assignment.');

EXEC sys.sp_executesql N'/* Tạo danh mục tham chiếu độc lập trong tnenglish_vocabulary; không FK xuyên database. */
USE [tnenglish_vocabulary];
CREATE TABLE [tnenglish_vocabulary].dbo.cefr_levels(code nvarchar(2) NOT NULL PRIMARY KEY,sort_order int NOT NULL UNIQUE,name_vi nvarchar(100) NOT NULL,name_en nvarchar(100) NOT NULL,description_vi nvarchar(1000) NOT NULL,description_en nvarchar(1000) NOT NULL,reference_url nvarchar(500) NOT NULL,CHECK(code IN (''A1'',''A2'',''B1'',''B2'',''C1'',''C2'')));
CREATE TABLE [tnenglish_vocabulary].dbo.learning_goals(code nvarchar(30) NOT NULL PRIMARY KEY,sort_order int NOT NULL UNIQUE,name_vi nvarchar(100) NOT NULL,name_en nvarchar(100) NOT NULL,description_vi nvarchar(500) NOT NULL,description_en nvarchar(500) NOT NULL);
CREATE TABLE [tnenglish_vocabulary].dbo.content_classifications(content_kind nvarchar(20) NOT NULL,content_id nvarchar(100) NOT NULL,level_basis nvarchar(30) NOT NULL,evidence nvarchar(2000) NULL,reviewed_level nvarchar(20) NULL,classification_version bigint NOT NULL DEFAULT 0,PRIMARY KEY(content_kind,content_id),CHECK(classification_version>=0),CHECK(level_basis IN (''SOURCE'',''EDITORIAL'',''UNREVIEWED'',''UNSPECIFIED'',''NOT_APPLICABLE'',''CONFLICT'')));
CREATE TABLE [tnenglish_vocabulary].dbo.content_learning_goals(content_kind nvarchar(20) NOT NULL,content_id nvarchar(100) NOT NULL,goal_code nvarchar(30) NOT NULL,PRIMARY KEY(content_kind,content_id,goal_code),FOREIGN KEY(goal_code) REFERENCES dbo.learning_goals(code));
CREATE TABLE [tnenglish_vocabulary].dbo.content_classification_audit(id bigint IDENTITY PRIMARY KEY,content_kind nvarchar(20) NOT NULL,content_id nvarchar(100) NOT NULL,actor nvarchar(200) NOT NULL,goal_codes nvarchar(500) NOT NULL,classification_version bigint NOT NULL,created_at datetimeoffset NOT NULL DEFAULT SYSDATETIMEOFFSET());
/* Mô tả tóm tắt biên tập dựa trên Hội đồng châu Âu, không phải chứng nhận hay rubric chấm điểm. */';

INSERT [tnenglish_vocabulary].dbo.cefr_levels VALUES
(N'A1',1,N'Sơ cấp',N'Beginner',N'Hiểu và dùng các cách diễn đạt rất cơ bản trong tình huống quen thuộc.',N'Understands and uses very basic expressions in familiar situations.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'A2',2,N'Cơ bản',N'Elementary',N'Giao tiếp đơn giản về nhu cầu trực tiếp và các hoạt động thường ngày.',N'Communicates simply about immediate needs and routine activities.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'B1',3,N'Trung cấp',N'Intermediate',N'Hiểu ý chính và xử lý nhiều tình huống quen thuộc trong học tập, công việc và đời sống.',N'Understands main points and handles many familiar study, work and everyday situations.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'B2',4,N'Trung cấp cao',N'Upper-intermediate',N'Hiểu nội dung phức tạp và tương tác tương đối tự nhiên, trình bày quan điểm rõ ràng.',N'Understands complex content, interacts with relative fluency and explains viewpoints clearly.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'C1',5,N'Nâng cao',N'Advanced',N'Sử dụng ngôn ngữ linh hoạt, hiệu quả với nội dung dài, phức tạp và hàm ý.',N'Uses language flexibly and effectively with extended, complex and implicit content.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions'),
(N'C2',6,N'Thành thạo',N'Proficient',N'Hiểu gần như mọi nội dung và diễn đạt chính xác các sắc thái tinh tế.',N'Understands virtually all content and expresses fine shades of meaning precisely.',N'https://www.coe.int/en/web/common-european-framework-reference-languages/level-descriptions');

INSERT [tnenglish_vocabulary].dbo.learning_goals VALUES
(N'GENERAL',1,N'Tiếng Anh tổng quát',N'General English',N'Phát triển tiếng Anh nền tảng theo kỹ năng.',N'Develops general English across language skills.'),
(N'COMMUNICATION',2,N'Giao tiếp',N'Communication',N'Luyện giao tiếp trong các tình huống thực tế.',N'Practises communication in real-life situations.'),
(N'WORKPLACE',3,N'Tiếng Anh công việc',N'Workplace English',N'Tiếng Anh phục vụ công việc và môi trường nghề nghiệp.',N'English for work and professional situations.'),
(N'TOEIC',4,N'TOEIC',N'TOEIC',N'Nội dung hướng tới TOEIC; không tự quy đổi sang CEFR hoặc điểm mục tiêu.',N'TOEIC-oriented content; no automatic CEFR or target-score conversion.'),
(N'IELTS',5,N'IELTS',N'IELTS',N'Nội dung hướng tới IELTS; không tự gán band điểm hoặc mức CEFR.',N'IELTS-oriented content; no automatic band or CEFR assignment.');

/* Chuẩn hóa mô tả và trình độ của bộ 2; không đổi ID/slug/từ/tiến độ. */
UPDATE [tnenglish_vocabulary].dbo.vocabulary_sets SET level=N'A1',description=N'Oxford 5000 — 800 mục từ hiện có. Phần A1 hiện có trong bộ; không đại diện toàn bộ tài liệu gốc.',content_version=content_version+1,updated_at=SYSDATETIMEOFFSET() WHERE id=2;
UPDATE [tnenglish_vocabulary].dbo.categories SET description=N'Oxford 5000 — 800 mục từ hiện có. Phần A1 hiện có trong bộ; không đại diện toàn bộ tài liệu gốc.',updated_at=SYSDATETIMEOFFSET() WHERE id=(SELECT category_id FROM [tnenglish_vocabulary].dbo.vocabulary_set_categories WHERE vocabulary_set_id=2);

INSERT [tnenglish_vocabulary].dbo.content_classifications VALUES(N'VOCABULARY',N'2',N'SOURCE',N'Metadata nguồn harvest_2026-11-03.json, SHA256 443a764b84b9c8edee2c2c4d967029387b5a7ef153ff00031030166813d95a5b. Nguồn khai báo A1 cho các unit hiện có. Nhãn ở cấp bộ/unit, không xác thực từng nghĩa của từng từ.',N'A1',0);
INSERT [tnenglish_vocabulary].dbo.content_learning_goals VALUES(N'VOCABULARY',N'2',N'GENERAL');

/* Unit 24: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 1 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=24;

/* Unit 25: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 2 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=25;

/* Unit 26: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 3 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=26;

/* Unit 27: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 4 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=27;

/* Unit 28: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 5 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=28;

/* Unit 29: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 6 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=29;

/* Unit 30: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 7 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=30;

/* Unit 31: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 8 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=31;

/* Unit 32: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 9 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=32;

/* Unit 100: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 10 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=100;

/* Unit 101: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 11 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=101;

/* Unit 102: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 12 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=102;

/* Unit 103: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 13 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=103;

/* Unit 104: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 14 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=104;

/* Unit 105: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 15 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=105;

/* Unit 106: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 16 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=106;

/* Unit 107: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 17 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=107;

/* Unit 108: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 18 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=108;

/* Unit 109: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 19 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=109;

/* Unit 110: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 20 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=110;

/* Unit 111: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 21 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=111;

/* Unit 112: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 22 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=112;

/* Unit 113: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 23 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=113;

/* Unit 114: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 24 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=114;

/* Unit 115: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 25 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=115;

/* Unit 116: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 26 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=116;

/* Unit 117: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 27 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=117;

/* Unit 118: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 28 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=118;

/* Unit 119: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 29 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=119;

/* Unit 120: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 30 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=120;

/* Unit 121: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 31 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=121;

/* Unit 122: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 32 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=122;

/* Unit 123: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 33 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=123;

/* Unit 124: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 34 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=124;

/* Unit 125: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 35 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=125;

/* Unit 126: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 36 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=126;

/* Unit 127: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 37 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=127;

/* Unit 128: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 38 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=128;

/* Unit 129: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 39 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=129;

/* Unit 130: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'A1',description=N'A1 - Part 40 — trình độ mục tiêu A1 theo nguồn.',group_key=N'oxford-a1',group_label=N'A1',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=130;

/* Chuẩn hóa mô tả và trình độ của bộ 4; không đổi ID/slug/từ/tiến độ. */
UPDATE [tnenglish_vocabulary].dbo.vocabulary_sets SET level=N'B2',description=N'Destination B2 — 305 mục từ hiện có. Trình độ mục tiêu B2 theo tài liệu nguồn; không chứng nhận trình độ từng từ.',content_version=content_version+1,updated_at=SYSDATETIMEOFFSET() WHERE id=4;
UPDATE [tnenglish_vocabulary].dbo.categories SET description=N'Destination B2 — 305 mục từ hiện có. Trình độ mục tiêu B2 theo tài liệu nguồn; không chứng nhận trình độ từng từ.',updated_at=SYSDATETIMEOFFSET() WHERE id=(SELECT category_id FROM [tnenglish_vocabulary].dbo.vocabulary_set_categories WHERE vocabulary_set_id=4);

INSERT [tnenglish_vocabulary].dbo.content_classifications VALUES(N'VOCABULARY',N'4',N'SOURCE',N'Metadata nguồn harvest_2026-11-03.json, SHA256 443a764b84b9c8edee2c2c4d967029387b5a7ef153ff00031030166813d95a5b. Nguồn khai báo B2 cho các unit hiện có. Nhãn ở cấp bộ/unit, không xác thực từng nghĩa của từng từ.',N'B2',0);
INSERT [tnenglish_vocabulary].dbo.content_learning_goals VALUES(N'VOCABULARY',N'4',N'GENERAL');

/* Unit 42: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B2',description=N'02. Travel and transport - Part 1 — trình độ mục tiêu B2 theo nguồn.',group_key=N'destination-b2-topic-2',group_label=N'Travel and transport',group_sort_order=2,updated_at=SYSDATETIMEOFFSET() WHERE id=42;

/* Unit 43: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B2',description=N'02. Travel and transport - Part 2 — trình độ mục tiêu B2 theo nguồn.',group_key=N'destination-b2-topic-2',group_label=N'Travel and transport',group_sort_order=2,updated_at=SYSDATETIMEOFFSET() WHERE id=43;

/* Unit 44: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B2',description=N'02. Travel and transport - Part 3 — trình độ mục tiêu B2 theo nguồn.',group_key=N'destination-b2-topic-2',group_label=N'Travel and transport',group_sort_order=2,updated_at=SYSDATETIMEOFFSET() WHERE id=44;

/* Unit 45: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B2',description=N'04. Hobbies,sport and games - Part 1 — trình độ mục tiêu B2 theo nguồn.',group_key=N'destination-b2-topic-4',group_label=N'Hobbies,sport and games',group_sort_order=4,updated_at=SYSDATETIMEOFFSET() WHERE id=45;

/* Unit 46: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B2',description=N'04. Hobbies,sport and games - Part 2 — trình độ mục tiêu B2 theo nguồn.',group_key=N'destination-b2-topic-4',group_label=N'Hobbies,sport and games',group_sort_order=4,updated_at=SYSDATETIMEOFFSET() WHERE id=46;

/* Unit 47: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B2',description=N'06. Science and technology - Part 1 — trình độ mục tiêu B2 theo nguồn.',group_key=N'destination-b2-topic-6',group_label=N'Science and technology',group_sort_order=6,updated_at=SYSDATETIMEOFFSET() WHERE id=47;

/* Unit 48: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B2',description=N'06. Science and technology - Part 2 — trình độ mục tiêu B2 theo nguồn.',group_key=N'destination-b2-topic-6',group_label=N'Science and technology',group_sort_order=6,updated_at=SYSDATETIMEOFFSET() WHERE id=48;

/* Unit 49: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B2',description=N'08. The media - Part 1 — trình độ mục tiêu B2 theo nguồn.',group_key=N'destination-b2-topic-8',group_label=N'The media',group_sort_order=8,updated_at=SYSDATETIMEOFFSET() WHERE id=49;

/* Unit 50: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B2',description=N'08. The media - Part 2 — trình độ mục tiêu B2 theo nguồn.',group_key=N'destination-b2-topic-8',group_label=N'The media',group_sort_order=8,updated_at=SYSDATETIMEOFFSET() WHERE id=50;

/* Unit 51: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B2',description=N'10. People and society - Part 1 — trình độ mục tiêu B2 theo nguồn.',group_key=N'destination-b2-topic-10',group_label=N'People and society',group_sort_order=10,updated_at=SYSDATETIMEOFFSET() WHERE id=51;

/* Unit 91: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B2',description=N'10. People and society - Part 2 — trình độ mục tiêu B2 theo nguồn.',group_key=N'destination-b2-topic-10',group_label=N'People and society',group_sort_order=10,updated_at=SYSDATETIMEOFFSET() WHERE id=91;

/* Unit 92: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B2',description=N'10. People and society - Part 3 — trình độ mục tiêu B2 theo nguồn.',group_key=N'destination-b2-topic-10',group_label=N'People and society',group_sort_order=10,updated_at=SYSDATETIMEOFFSET() WHERE id=92;

/* Unit 93: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B2',description=N'12. The law and crime - Part 1 — trình độ mục tiêu B2 theo nguồn.',group_key=N'destination-b2-topic-12',group_label=N'The law and crime',group_sort_order=12,updated_at=SYSDATETIMEOFFSET() WHERE id=93;

/* Unit 94: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B2',description=N'12. The law and crime - Part 2 — trình độ mục tiêu B2 theo nguồn.',group_key=N'destination-b2-topic-12',group_label=N'The law and crime',group_sort_order=12,updated_at=SYSDATETIMEOFFSET() WHERE id=94;

/* Unit 95: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B2',description=N'12. The law and crime - Part 3 — trình độ mục tiêu B2 theo nguồn.',group_key=N'destination-b2-topic-12',group_label=N'The law and crime',group_sort_order=12,updated_at=SYSDATETIMEOFFSET() WHERE id=95;

/* Unit 96: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B2',description=N'14. Health and fitness - Part 1 — trình độ mục tiêu B2 theo nguồn.',group_key=N'destination-b2-topic-14',group_label=N'Health and fitness',group_sort_order=14,updated_at=SYSDATETIMEOFFSET() WHERE id=96;

/* Unit 97: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B2',description=N'14. Health and fitness - Part 2 — trình độ mục tiêu B2 theo nguồn.',group_key=N'destination-b2-topic-14',group_label=N'Health and fitness',group_sort_order=14,updated_at=SYSDATETIMEOFFSET() WHERE id=97;

/* Unit 98: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B2',description=N'14. Health and fitness - Part 3 — trình độ mục tiêu B2 theo nguồn.',group_key=N'destination-b2-topic-14',group_label=N'Health and fitness',group_sort_order=14,updated_at=SYSDATETIMEOFFSET() WHERE id=98;

/* Unit 99: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B2',description=N'16. Food and drink - Part 1 — trình độ mục tiêu B2 theo nguồn.',group_key=N'destination-b2-topic-16',group_label=N'Food and drink',group_sort_order=16,updated_at=SYSDATETIMEOFFSET() WHERE id=99;

/* Chuẩn hóa mô tả và trình độ của bộ 5; không đổi ID/slug/từ/tiến độ. */
UPDATE [tnenglish_vocabulary].dbo.vocabulary_sets SET level=N'UNKNOWN',description=N'600 Essential Words for the TOEIC — 300 mục từ hiện có. Tài liệu luyện TOEIC; nguồn hiện có chưa xác định mức CEFR.',content_version=content_version+1,updated_at=SYSDATETIMEOFFSET() WHERE id=5;
UPDATE [tnenglish_vocabulary].dbo.categories SET description=N'600 Essential Words for the TOEIC — 300 mục từ hiện có. Tài liệu luyện TOEIC; nguồn hiện có chưa xác định mức CEFR.',updated_at=SYSDATETIMEOFFSET() WHERE id=(SELECT category_id FROM [tnenglish_vocabulary].dbo.vocabulary_set_categories WHERE vocabulary_set_id=5);

INSERT [tnenglish_vocabulary].dbo.content_classifications VALUES(N'VOCABULARY',N'5',N'UNSPECIFIED',N'Metadata nguồn harvest_2026-11-03.json, SHA256 443a764b84b9c8edee2c2c4d967029387b5a7ef153ff00031030166813d95a5b. Tất cả unit có cefrLevel=null; xóa mức B1 suy diễn trước đây, không quy đổi điểm thi.',N'UNKNOWN',0);
INSERT [tnenglish_vocabulary].dbo.content_learning_goals VALUES(N'VOCABULARY',N'5',N'TOEIC');

INSERT [tnenglish_vocabulary].dbo.content_learning_goals VALUES(N'VOCABULARY',N'5',N'WORKPLACE');

/* Unit 52: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'01. Contract — nguồn chưa xác định mức CEFR.',group_key=N'toeic-600-essential-words-topic-1',group_label=N'Contract',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=52;

/* Unit 53: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'02. Marketing — nguồn chưa xác định mức CEFR.',group_key=N'toeic-600-essential-words-topic-2',group_label=N'Marketing',group_sort_order=2,updated_at=SYSDATETIMEOFFSET() WHERE id=53;

/* Unit 54: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'03. Warranties — nguồn chưa xác định mức CEFR.',group_key=N'toeic-600-essential-words-topic-3',group_label=N'Warranties',group_sort_order=3,updated_at=SYSDATETIMEOFFSET() WHERE id=54;

/* Unit 55: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'04. Business Planning — nguồn chưa xác định mức CEFR.',group_key=N'toeic-600-essential-words-topic-4',group_label=N'Business Planning',group_sort_order=4,updated_at=SYSDATETIMEOFFSET() WHERE id=55;

/* Unit 56: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'05. Conferences — nguồn chưa xác định mức CEFR.',group_key=N'toeic-600-essential-words-topic-5',group_label=N'Conferences',group_sort_order=5,updated_at=SYSDATETIMEOFFSET() WHERE id=56;

/* Unit 57: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'06. Computers and Internet — nguồn chưa xác định mức CEFR.',group_key=N'toeic-600-essential-words-topic-6',group_label=N'Computers and Internet',group_sort_order=6,updated_at=SYSDATETIMEOFFSET() WHERE id=57;

/* Unit 58: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'07. Office Technology — nguồn chưa xác định mức CEFR.',group_key=N'toeic-600-essential-words-topic-7',group_label=N'Office Technology',group_sort_order=7,updated_at=SYSDATETIMEOFFSET() WHERE id=58;

/* Unit 59: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'08. Office Procedures — nguồn chưa xác định mức CEFR.',group_key=N'toeic-600-essential-words-topic-8',group_label=N'Office Procedures',group_sort_order=8,updated_at=SYSDATETIMEOFFSET() WHERE id=59;

/* Unit 60: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'09. Electronics — nguồn chưa xác định mức CEFR.',group_key=N'toeic-600-essential-words-topic-9',group_label=N'Electronics',group_sort_order=9,updated_at=SYSDATETIMEOFFSET() WHERE id=60;

/* Unit 61: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'10. Correspondence — nguồn chưa xác định mức CEFR.',group_key=N'toeic-600-essential-words-topic-10',group_label=N'Correspondence',group_sort_order=10,updated_at=SYSDATETIMEOFFSET() WHERE id=61;

/* Unit 62: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'11. Job Advertising and Recruiting — nguồn chưa xác định mức CEFR.',group_key=N'toeic-600-essential-words-topic-11',group_label=N'Job Advertising and Recruiting',group_sort_order=11,updated_at=SYSDATETIMEOFFSET() WHERE id=62;

/* Unit 63: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'12. Applying and Interviewing — nguồn chưa xác định mức CEFR.',group_key=N'toeic-600-essential-words-topic-12',group_label=N'Applying and Interviewing',group_sort_order=12,updated_at=SYSDATETIMEOFFSET() WHERE id=63;

/* Unit 64: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'13. Hiring and Training — nguồn chưa xác định mức CEFR.',group_key=N'toeic-600-essential-words-topic-13',group_label=N'Hiring and Training',group_sort_order=13,updated_at=SYSDATETIMEOFFSET() WHERE id=64;

/* Unit 65: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'14. Salaries and Benefits — nguồn chưa xác định mức CEFR.',group_key=N'toeic-600-essential-words-topic-14',group_label=N'Salaries and Benefits',group_sort_order=14,updated_at=SYSDATETIMEOFFSET() WHERE id=65;

/* Unit 131: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'15. Promotions, Pensions, and Awards — nguồn chưa xác định mức CEFR.',group_key=N'toeic-600-essential-words-topic-15',group_label=N'Promotions, Pensions, and Awards',group_sort_order=15,updated_at=SYSDATETIMEOFFSET() WHERE id=131;

/* Unit 132: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'16. Shopping — nguồn chưa xác định mức CEFR.',group_key=N'toeic-600-essential-words-topic-16',group_label=N'Shopping',group_sort_order=16,updated_at=SYSDATETIMEOFFSET() WHERE id=132;

/* Unit 133: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'17. Ordering Supplies — nguồn chưa xác định mức CEFR.',group_key=N'toeic-600-essential-words-topic-17',group_label=N'Ordering Supplies',group_sort_order=17,updated_at=SYSDATETIMEOFFSET() WHERE id=133;

/* Unit 134: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'18. Shipping — nguồn chưa xác định mức CEFR.',group_key=N'toeic-600-essential-words-topic-18',group_label=N'Shipping',group_sort_order=18,updated_at=SYSDATETIMEOFFSET() WHERE id=134;

/* Unit 135: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'19. Invoices — nguồn chưa xác định mức CEFR.',group_key=N'toeic-600-essential-words-topic-19',group_label=N'Invoices',group_sort_order=19,updated_at=SYSDATETIMEOFFSET() WHERE id=135;

/* Unit 136: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'20. Inventory — nguồn chưa xác định mức CEFR.',group_key=N'toeic-600-essential-words-topic-20',group_label=N'Inventory',group_sort_order=20,updated_at=SYSDATETIMEOFFSET() WHERE id=136;

/* Unit 137: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'21. Banking — nguồn chưa xác định mức CEFR.',group_key=N'toeic-600-essential-words-topic-21',group_label=N'Banking',group_sort_order=21,updated_at=SYSDATETIMEOFFSET() WHERE id=137;

/* Unit 138: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'22. Accounting — nguồn chưa xác định mức CEFR.',group_key=N'toeic-600-essential-words-topic-22',group_label=N'Accounting',group_sort_order=22,updated_at=SYSDATETIMEOFFSET() WHERE id=138;

/* Unit 139: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'23. Investments — nguồn chưa xác định mức CEFR.',group_key=N'toeic-600-essential-words-topic-23',group_label=N'Investments',group_sort_order=23,updated_at=SYSDATETIMEOFFSET() WHERE id=139;

/* Unit 140: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'24. Taxes — nguồn chưa xác định mức CEFR.',group_key=N'toeic-600-essential-words-topic-24',group_label=N'Taxes',group_sort_order=24,updated_at=SYSDATETIMEOFFSET() WHERE id=140;

/* Chuẩn hóa mô tả và trình độ của bộ 6; không đổi ID/slug/từ/tiến độ. */
UPDATE [tnenglish_vocabulary].dbo.vocabulary_sets SET level=N'UNKNOWN',description=N'IELTS Cambridge 11 — 180 mục từ hiện có. Tài liệu luyện IELTS; nguồn hiện có chưa xác định mức CEFR.',content_version=content_version+1,updated_at=SYSDATETIMEOFFSET() WHERE id=6;
UPDATE [tnenglish_vocabulary].dbo.categories SET description=N'IELTS Cambridge 11 — 180 mục từ hiện có. Tài liệu luyện IELTS; nguồn hiện có chưa xác định mức CEFR.',updated_at=SYSDATETIMEOFFSET() WHERE id=(SELECT category_id FROM [tnenglish_vocabulary].dbo.vocabulary_set_categories WHERE vocabulary_set_id=6);

INSERT [tnenglish_vocabulary].dbo.content_classifications VALUES(N'VOCABULARY',N'6',N'UNSPECIFIED',N'Metadata nguồn harvest_2026-11-03.json, SHA256 443a764b84b9c8edee2c2c4d967029387b5a7ef153ff00031030166813d95a5b. Tất cả unit có cefrLevel=null; xóa mức B1 suy diễn trước đây, không quy đổi điểm thi.',N'UNKNOWN',0);
INSERT [tnenglish_vocabulary].dbo.content_learning_goals VALUES(N'VOCABULARY',N'6',N'IELTS');

/* Unit 66: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'Part 1 — nguồn chưa xác định mức CEFR.',group_key=N'ielts-cambridge-11-vocabulary',group_label=N'IELTS Cambridge 11',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=66;

/* Unit 67: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'Part 2 — nguồn chưa xác định mức CEFR.',group_key=N'ielts-cambridge-11-vocabulary',group_label=N'IELTS Cambridge 11',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=67;

/* Unit 68: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'Part 3 — nguồn chưa xác định mức CEFR.',group_key=N'ielts-cambridge-11-vocabulary',group_label=N'IELTS Cambridge 11',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=68;

/* Unit 69: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'Part 4 — nguồn chưa xác định mức CEFR.',group_key=N'ielts-cambridge-11-vocabulary',group_label=N'IELTS Cambridge 11',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=69;

/* Unit 70: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'Part 5 — nguồn chưa xác định mức CEFR.',group_key=N'ielts-cambridge-11-vocabulary',group_label=N'IELTS Cambridge 11',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=70;

/* Unit 71: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'Part 6 — nguồn chưa xác định mức CEFR.',group_key=N'ielts-cambridge-11-vocabulary',group_label=N'IELTS Cambridge 11',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=71;

/* Unit 72: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'Part 7 — nguồn chưa xác định mức CEFR.',group_key=N'ielts-cambridge-11-vocabulary',group_label=N'IELTS Cambridge 11',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=72;

/* Unit 73: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'Part 8 — nguồn chưa xác định mức CEFR.',group_key=N'ielts-cambridge-11-vocabulary',group_label=N'IELTS Cambridge 11',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=73;

/* Unit 74: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'Part 9 — nguồn chưa xác định mức CEFR.',group_key=N'ielts-cambridge-11-vocabulary',group_label=N'IELTS Cambridge 11',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=74;

/* Chuẩn hóa mô tả và trình độ của bộ 7; không đổi ID/slug/từ/tiến độ. */
UPDATE [tnenglish_vocabulary].dbo.vocabulary_sets SET level=N'UNKNOWN',description=N'IELTS Cambridge 10 — 180 mục từ hiện có. Tài liệu luyện IELTS; nguồn hiện có chưa xác định mức CEFR.',content_version=content_version+1,updated_at=SYSDATETIMEOFFSET() WHERE id=7;
UPDATE [tnenglish_vocabulary].dbo.categories SET description=N'IELTS Cambridge 10 — 180 mục từ hiện có. Tài liệu luyện IELTS; nguồn hiện có chưa xác định mức CEFR.',updated_at=SYSDATETIMEOFFSET() WHERE id=(SELECT category_id FROM [tnenglish_vocabulary].dbo.vocabulary_set_categories WHERE vocabulary_set_id=7);

INSERT [tnenglish_vocabulary].dbo.content_classifications VALUES(N'VOCABULARY',N'7',N'UNSPECIFIED',N'Metadata nguồn harvest_2026-11-03.json, SHA256 443a764b84b9c8edee2c2c4d967029387b5a7ef153ff00031030166813d95a5b. Tất cả unit có cefrLevel=null; xóa mức B1 suy diễn trước đây, không quy đổi điểm thi.',N'UNKNOWN',0);
INSERT [tnenglish_vocabulary].dbo.content_learning_goals VALUES(N'VOCABULARY',N'7',N'IELTS');

/* Unit 75: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'Part 1 — nguồn chưa xác định mức CEFR.',group_key=N'ielts-cambridge-10-vocabulary',group_label=N'IELTS Cambridge 10',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=75;

/* Unit 76: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'Part 2 — nguồn chưa xác định mức CEFR.',group_key=N'ielts-cambridge-10-vocabulary',group_label=N'IELTS Cambridge 10',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=76;

/* Unit 77: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'Part 3 — nguồn chưa xác định mức CEFR.',group_key=N'ielts-cambridge-10-vocabulary',group_label=N'IELTS Cambridge 10',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=77;

/* Unit 78: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'Part 4 — nguồn chưa xác định mức CEFR.',group_key=N'ielts-cambridge-10-vocabulary',group_label=N'IELTS Cambridge 10',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=78;

/* Unit 79: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'Part 5 — nguồn chưa xác định mức CEFR.',group_key=N'ielts-cambridge-10-vocabulary',group_label=N'IELTS Cambridge 10',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=79;

/* Unit 80: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'Part 6 — nguồn chưa xác định mức CEFR.',group_key=N'ielts-cambridge-10-vocabulary',group_label=N'IELTS Cambridge 10',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=80;

/* Unit 81: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'Part 7 — nguồn chưa xác định mức CEFR.',group_key=N'ielts-cambridge-10-vocabulary',group_label=N'IELTS Cambridge 10',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=81;

/* Unit 82: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'Part 8 — nguồn chưa xác định mức CEFR.',group_key=N'ielts-cambridge-10-vocabulary',group_label=N'IELTS Cambridge 10',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=82;

/* Unit 83: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=NULL,description=N'Part 9 — nguồn chưa xác định mức CEFR.',group_key=N'ielts-cambridge-10-vocabulary',group_label=N'IELTS Cambridge 10',group_sort_order=1,updated_at=SYSDATETIMEOFFSET() WHERE id=83;

/* Chuẩn hóa mô tả và trình độ của bộ 3; không đổi ID/slug/từ/tiến độ. */
UPDATE [tnenglish_vocabulary].dbo.vocabulary_sets SET level=N'B1',description=N'Destination B1 — 304 mục từ hiện có. Trình độ mục tiêu B1 theo tài liệu nguồn; không chứng nhận trình độ từng từ.',content_version=content_version+1,updated_at=SYSDATETIMEOFFSET() WHERE id=3;
UPDATE [tnenglish_vocabulary].dbo.categories SET description=N'Destination B1 — 304 mục từ hiện có. Trình độ mục tiêu B1 theo tài liệu nguồn; không chứng nhận trình độ từng từ.',updated_at=SYSDATETIMEOFFSET() WHERE id=(SELECT category_id FROM [tnenglish_vocabulary].dbo.vocabulary_set_categories WHERE vocabulary_set_id=3);

INSERT [tnenglish_vocabulary].dbo.content_classifications VALUES(N'VOCABULARY',N'3',N'SOURCE',N'Metadata nguồn harvest_2026-11-03.json, SHA256 443a764b84b9c8edee2c2c4d967029387b5a7ef153ff00031030166813d95a5b. Nguồn khai báo B1 cho các unit hiện có. Nhãn ở cấp bộ/unit, không xác thực từng nghĩa của từng từ.',N'B1',0);
INSERT [tnenglish_vocabulary].dbo.content_learning_goals VALUES(N'VOCABULARY',N'3',N'GENERAL');

/* Unit 33: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B1',description=N'03. Fun and games - Part 1 — trình độ mục tiêu B1 theo nguồn.',group_key=N'destination-b1-topic-3',group_label=N'Fun and games',group_sort_order=3,updated_at=SYSDATETIMEOFFSET() WHERE id=33;

/* Unit 34: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B1',description=N'03. Fun and games - Part 2 — trình độ mục tiêu B1 theo nguồn.',group_key=N'destination-b1-topic-3',group_label=N'Fun and games',group_sort_order=3,updated_at=SYSDATETIMEOFFSET() WHERE id=34;

/* Unit 35: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B1',description=N'06. Learning and doing - Part 1 — trình độ mục tiêu B1 theo nguồn.',group_key=N'destination-b1-topic-6',group_label=N'Learning and doing',group_sort_order=6,updated_at=SYSDATETIMEOFFSET() WHERE id=35;

/* Unit 36: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B1',description=N'06. Learning and doing - Part 2 — trình độ mục tiêu B1 theo nguồn.',group_key=N'destination-b1-topic-6',group_label=N'Learning and doing',group_sort_order=6,updated_at=SYSDATETIMEOFFSET() WHERE id=36;

/* Unit 37: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B1',description=N'09. Coming and going - Part 1 — trình độ mục tiêu B1 theo nguồn.',group_key=N'destination-b1-topic-9',group_label=N'Coming and going',group_sort_order=9,updated_at=SYSDATETIMEOFFSET() WHERE id=37;

/* Unit 38: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B1',description=N'09. Coming and going - Part 2 — trình độ mục tiêu B1 theo nguồn.',group_key=N'destination-b1-topic-9',group_label=N'Coming and going',group_sort_order=9,updated_at=SYSDATETIMEOFFSET() WHERE id=38;

/* Unit 39: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B1',description=N'12. Friends and relations - Part 1 — trình độ mục tiêu B1 theo nguồn.',group_key=N'destination-b1-topic-12',group_label=N'Friends and relations',group_sort_order=12,updated_at=SYSDATETIMEOFFSET() WHERE id=39;

/* Unit 40: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B1',description=N'12. Friends and relations - Part 2 — trình độ mục tiêu B1 theo nguồn.',group_key=N'destination-b1-topic-12',group_label=N'Friends and relations',group_sort_order=12,updated_at=SYSDATETIMEOFFSET() WHERE id=40;

/* Unit 41: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B1',description=N'15. Buying and selling - Part 1 — trình độ mục tiêu B1 theo nguồn.',group_key=N'destination-b1-topic-15',group_label=N'Buying and selling',group_sort_order=15,updated_at=SYSDATETIMEOFFSET() WHERE id=41;

/* Unit 84: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B1',description=N'15. Buying and selling - Part 2 — trình độ mục tiêu B1 theo nguồn.',group_key=N'destination-b1-topic-15',group_label=N'Buying and selling',group_sort_order=15,updated_at=SYSDATETIMEOFFSET() WHERE id=84;

/* Unit 85: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B1',description=N'18. Inventions and discoveries - Part 1 — trình độ mục tiêu B1 theo nguồn.',group_key=N'destination-b1-topic-18',group_label=N'Inventions and discoveries',group_sort_order=18,updated_at=SYSDATETIMEOFFSET() WHERE id=85;

/* Unit 86: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B1',description=N'18. Inventions and discoveries - Part 2 — trình độ mục tiêu B1 theo nguồn.',group_key=N'destination-b1-topic-18',group_label=N'Inventions and discoveries',group_sort_order=18,updated_at=SYSDATETIMEOFFSET() WHERE id=86;

/* Unit 87: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B1',description=N'21. Sending and receiving - Part 1 — trình độ mục tiêu B1 theo nguồn.',group_key=N'destination-b1-topic-21',group_label=N'Sending and receiving',group_sort_order=21,updated_at=SYSDATETIMEOFFSET() WHERE id=87;

/* Unit 88: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B1',description=N'21. Sending and receiving - Part 2 — trình độ mục tiêu B1 theo nguồn.',group_key=N'destination-b1-topic-21',group_label=N'Sending and receiving',group_sort_order=21,updated_at=SYSDATETIMEOFFSET() WHERE id=88;

/* Unit 89: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B1',description=N'24. People and daily life - Part 1 — trình độ mục tiêu B1 theo nguồn.',group_key=N'destination-b1-topic-24',group_label=N'People and daily life',group_sort_order=24,updated_at=SYSDATETIMEOFFSET() WHERE id=89;

/* Unit 90: nhóm lấy từ tên chương nguồn, không suy mức từ chủ đề. */
UPDATE [tnenglish_vocabulary].dbo.word_sets SET cefr_level=N'B1',description=N'24. People and daily life - Part 2 — trình độ mục tiêu B1 theo nguồn.',group_key=N'destination-b1-topic-24',group_label=N'People and daily life',group_sort_order=24,updated_at=SYSDATETIMEOFFSET() WHERE id=90;

/* Bổ sung chủ đề có nội dung thực tế; không xóa hoặc đổi ID chủ đề cũ. */
IF NOT EXISTS(SELECT 1 FROM [tnenglish_vocabulary].dbo.module_topics WHERE slug=N'cong-viec') INSERT [tnenglish_vocabulary].dbo.module_topics(name,name_en,slug,description,is_active,topic_version,created_at) VALUES(N'Công việc',N'Work',N'cong-viec',N'Công việc, văn phòng, kinh doanh và tuyển dụng.',1,0,SYSDATETIMEOFFSET());

/* Bổ sung chủ đề có nội dung thực tế; không xóa hoặc đổi ID chủ đề cũ. */
IF NOT EXISTS(SELECT 1 FROM [tnenglish_dictation].dbo.module_topics WHERE slug=N'thien-nhien-moi-truong') INSERT [tnenglish_dictation].dbo.module_topics(name,name_en,slug,description,is_active,topic_version,created_at) VALUES(N'Thiên nhiên và môi trường',N'Nature and environment',N'thien-nhien-moi-truong',N'Thiên nhiên, làm vườn, dã ngoại và bảo vệ môi trường.',1,0,SYSDATETIMEOFFSET());

/* Bổ sung chủ đề có nội dung thực tế; không xóa hoặc đổi ID chủ đề cũ. */
IF NOT EXISTS(SELECT 1 FROM [tnenglish_dictation].dbo.module_topics WHERE slug=N'cong-viec') INSERT [tnenglish_dictation].dbo.module_topics(name,name_en,slug,description,is_active,topic_version,created_at) VALUES(N'Công việc',N'Work',N'cong-viec',N'Phỏng vấn, tuyển dụng và giao tiếp trong công việc.',1,0,SYSDATETIMEOFFSET());

/* Bổ sung chủ đề có nội dung thực tế; không xóa hoặc đổi ID chủ đề cũ. */
IF NOT EXISTS(SELECT 1 FROM [tnenglish_shadowing].dbo.module_topics WHERE slug=N'thien-nhien-moi-truong') INSERT [tnenglish_shadowing].dbo.module_topics(name,name_en,slug,description,is_active,topic_version,created_at) VALUES(N'Thiên nhiên và môi trường',N'Nature and environment',N'thien-nhien-moi-truong',N'Thiên nhiên, làm vườn, dã ngoại và bảo vệ môi trường.',1,0,SYSDATETIMEOFFSET());

/* Liên kết Du lịch của toàn bộ Oxford A1 không phản ánh bộ đa chủ đề: chỉ gỡ liên kết, không xóa chủ đề/bộ. */
DELETE FROM [tnenglish_vocabulary].dbo.vocabulary_collection_topics WHERE collection_id=2 AND topic_id=1;
INSERT [tnenglish_vocabulary].dbo.vocabulary_collection_topics(collection_id,topic_id) SELECT 5,id FROM [tnenglish_vocabulary].dbo.module_topics WHERE slug=N'cong-viec';

/* Bài DICTATION 41: bổ sung mô tả/chủ đề theo transcript, không sửa câu/media hoặc kết quả học. */
UPDATE [tnenglish_dictation].dbo.[dictation_lessons] SET description=N'Hội thoại về buổi dã ngoại bên sông và thu gom rác để bảo vệ môi trường.',level=N'A1',updated_at=SYSDATETIMEOFFSET() WHERE id=41;

IF EXISTS(SELECT 1 FROM [tnenglish_dictation].dbo.dictation_lesson_topics WHERE lesson_id=41) UPDATE [tnenglish_dictation].dbo.dictation_lesson_topics SET topic_id=(SELECT id FROM [tnenglish_dictation].dbo.module_topics WHERE slug=N'thien-nhien-moi-truong'),version=version+1 WHERE lesson_id=41; ELSE INSERT [tnenglish_dictation].dbo.dictation_lesson_topics(lesson_id,topic_id,version) SELECT 41,id,0 FROM [tnenglish_dictation].dbo.module_topics WHERE slug=N'thien-nhien-moi-truong';

INSERT [tnenglish_dictation].dbo.content_classifications VALUES(N'DICTATION',N'41',N'SOURCE',N'Giữ nhãn A1 hiện có; tiêu đề nguồn ghi LEVEL A1. Chưa đánh giá độc lập.',N'A1',0);
INSERT [tnenglish_dictation].dbo.content_learning_goals VALUES(N'DICTATION',N'41',N'COMMUNICATION');

/* Bài DICTATION 43: bổ sung mô tả/chủ đề theo transcript, không sửa câu/media hoặc kết quả học. */
UPDATE [tnenglish_dictation].dbo.[dictation_lessons] SET description=N'Hội thoại về buổi dã ngoại bên sông và thu gom rác để bảo vệ môi trường.',level=N'A1',updated_at=SYSDATETIMEOFFSET() WHERE id=43;

IF EXISTS(SELECT 1 FROM [tnenglish_dictation].dbo.dictation_lesson_topics WHERE lesson_id=43) UPDATE [tnenglish_dictation].dbo.dictation_lesson_topics SET topic_id=(SELECT id FROM [tnenglish_dictation].dbo.module_topics WHERE slug=N'thien-nhien-moi-truong'),version=version+1 WHERE lesson_id=43; ELSE INSERT [tnenglish_dictation].dbo.dictation_lesson_topics(lesson_id,topic_id,version) SELECT 43,id,0 FROM [tnenglish_dictation].dbo.module_topics WHERE slug=N'thien-nhien-moi-truong';

INSERT [tnenglish_dictation].dbo.content_classifications VALUES(N'DICTATION',N'43',N'SOURCE',N'Cùng URL nguồn và cùng transcript với bài 41 đã có A1; nguồn ghi LEVEL A1. Đây là nhãn nguồn, chưa phải đánh giá độc lập.',N'A1',0);
INSERT [tnenglish_dictation].dbo.content_learning_goals VALUES(N'DICTATION',N'43',N'COMMUNICATION');

/* Bài DICTATION 44: bổ sung mô tả/chủ đề theo transcript, không sửa câu/media hoặc kết quả học. */
UPDATE [tnenglish_dictation].dbo.[dictation_lessons] SET description=N'Hội thoại về chăm sóc cây hoa hồng và sử dụng phân bón.',level=N'B1',updated_at=SYSDATETIMEOFFSET() WHERE id=44;

IF EXISTS(SELECT 1 FROM [tnenglish_dictation].dbo.dictation_lesson_topics WHERE lesson_id=44) UPDATE [tnenglish_dictation].dbo.dictation_lesson_topics SET topic_id=(SELECT id FROM [tnenglish_dictation].dbo.module_topics WHERE slug=N'thien-nhien-moi-truong'),version=version+1 WHERE lesson_id=44; ELSE INSERT [tnenglish_dictation].dbo.dictation_lesson_topics(lesson_id,topic_id,version) SELECT 44,id,0 FROM [tnenglish_dictation].dbo.module_topics WHERE slug=N'thien-nhien-moi-truong';

INSERT [tnenglish_dictation].dbo.content_classifications VALUES(N'DICTATION',N'44',N'CONFLICT',N'Giữ B1 hiện có. Tiêu đề video ghi A1 nhưng transcript có used to, rose bush, fertilizer; chưa đủ căn cứ để tự thay mức. Cần biên tập viên thẩm định nội dung và âm thanh.',N'B1',0);
INSERT [tnenglish_dictation].dbo.content_learning_goals VALUES(N'DICTATION',N'44',N'COMMUNICATION');

/* Bài DICTATION 46: bổ sung mô tả/chủ đề theo transcript, không sửa câu/media hoặc kết quả học. */
UPDATE [tnenglish_dictation].dbo.[dictation_lessons] SET description=N'Hội thoại và câu trả lời mẫu trong phỏng vấn xin việc.',level=N'A2',updated_at=SYSDATETIMEOFFSET() WHERE id=46;

IF EXISTS(SELECT 1 FROM [tnenglish_dictation].dbo.dictation_lesson_topics WHERE lesson_id=46) UPDATE [tnenglish_dictation].dbo.dictation_lesson_topics SET topic_id=(SELECT id FROM [tnenglish_dictation].dbo.module_topics WHERE slug=N'cong-viec'),version=version+1 WHERE lesson_id=46; ELSE INSERT [tnenglish_dictation].dbo.dictation_lesson_topics(lesson_id,topic_id,version) SELECT 46,id,0 FROM [tnenglish_dictation].dbo.module_topics WHERE slug=N'cong-viec';

INSERT [tnenglish_dictation].dbo.content_classifications VALUES(N'DICTATION',N'46',N'SOURCE',N'Giữ A2 hiện có trong khoảng A1–A2 do tiêu đề nguồn cung cấp. Nội dung phỏng vấn đã đối chiếu transcript; không gắn mục tiêu TOEIC khi nguồn không nêu.',N'A2',0);
INSERT [tnenglish_dictation].dbo.content_learning_goals VALUES(N'DICTATION',N'46',N'COMMUNICATION');

INSERT [tnenglish_dictation].dbo.content_learning_goals VALUES(N'DICTATION',N'46',N'WORKPLACE');

/* Bài SHADOWING 41: bổ sung mô tả/chủ đề theo transcript, không sửa câu/media hoặc kết quả học. */
UPDATE [tnenglish_shadowing].dbo.[shadowing_lessons] SET description=N'Hội thoại về buổi dã ngoại bên sông và thu gom rác để bảo vệ môi trường.',level=N'A1',topic_id=(SELECT id FROM [tnenglish_shadowing].dbo.module_topics WHERE slug=N'thien-nhien-moi-truong'),content_version=content_version+1,updated_at=SYSDATETIMEOFFSET() WHERE id=41;

INSERT [tnenglish_shadowing].dbo.content_classifications VALUES(N'SHADOWING',N'41',N'SOURCE',N'Giữ nhãn A1 hiện có; tiêu đề nguồn ghi LEVEL A1. Chưa đánh giá độc lập.',N'A1',0);
INSERT [tnenglish_shadowing].dbo.content_learning_goals VALUES(N'SHADOWING',N'41',N'COMMUNICATION');

/* Bài SHADOWING 43: bổ sung mô tả/chủ đề theo transcript, không sửa câu/media hoặc kết quả học. */
UPDATE [tnenglish_shadowing].dbo.[shadowing_lessons] SET description=N'Hội thoại về buổi dã ngoại bên sông và thu gom rác để bảo vệ môi trường.',level=N'A1',topic_id=(SELECT id FROM [tnenglish_shadowing].dbo.module_topics WHERE slug=N'thien-nhien-moi-truong'),content_version=content_version+1,updated_at=SYSDATETIMEOFFSET() WHERE id=43;

INSERT [tnenglish_shadowing].dbo.content_classifications VALUES(N'SHADOWING',N'43',N'SOURCE',N'Cùng URL nguồn và cùng transcript với bài 41 đã có A1; nguồn ghi LEVEL A1. Đây là nhãn nguồn, chưa phải đánh giá độc lập.',N'A1',0);
INSERT [tnenglish_shadowing].dbo.content_learning_goals VALUES(N'SHADOWING',N'43',N'COMMUNICATION');

/* Bài SHADOWING 44: bổ sung mô tả/chủ đề theo transcript, không sửa câu/media hoặc kết quả học. */
UPDATE [tnenglish_shadowing].dbo.[shadowing_lessons] SET description=N'Hội thoại về chăm sóc cây hoa hồng và sử dụng phân bón.',level=N'B1',topic_id=(SELECT id FROM [tnenglish_shadowing].dbo.module_topics WHERE slug=N'thien-nhien-moi-truong'),content_version=content_version+1,updated_at=SYSDATETIMEOFFSET() WHERE id=44;

INSERT [tnenglish_shadowing].dbo.content_classifications VALUES(N'SHADOWING',N'44',N'CONFLICT',N'Giữ B1 hiện có. Tiêu đề video ghi A1 nhưng transcript có used to, rose bush, fertilizer; chưa đủ căn cứ để tự thay mức. Cần biên tập viên thẩm định nội dung và âm thanh.',N'B1',0);
INSERT [tnenglish_shadowing].dbo.content_learning_goals VALUES(N'SHADOWING',N'44',N'COMMUNICATION');

/* Speaking 48CA0000-0000-4000-8000-000000000007: giữ toàn bộ nội dung, mức và version đã xuất bản; chỉ bổ sung mục tiêu/căn cứ. */
INSERT tnenglish_speaking.dbo.content_classifications VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000007',N'EDITORIAL',N'Giữ mức mục tiêu do biên tập viên khai báo trong tình huống. Không dùng điểm luyện tập để chứng nhận CEFR; không sửa phiên bản đã xuất bản hoặc báo cáo cũ.',N'B1',0);
INSERT tnenglish_speaking.dbo.content_learning_goals VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000007',N'COMMUNICATION');

/* Speaking 48CA0000-0000-4000-8000-000000000008: giữ toàn bộ nội dung, mức và version đã xuất bản; chỉ bổ sung mục tiêu/căn cứ. */
INSERT tnenglish_speaking.dbo.content_classifications VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000008',N'EDITORIAL',N'Giữ mức mục tiêu do biên tập viên khai báo trong tình huống. Không dùng điểm luyện tập để chứng nhận CEFR; không sửa phiên bản đã xuất bản hoặc báo cáo cũ.',N'B2',0);
INSERT tnenglish_speaking.dbo.content_learning_goals VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000008',N'COMMUNICATION');

INSERT tnenglish_speaking.dbo.content_learning_goals VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000008',N'WORKPLACE');

/* Speaking 48CA0000-0000-4000-8000-000000000006: giữ toàn bộ nội dung, mức và version đã xuất bản; chỉ bổ sung mục tiêu/căn cứ. */
INSERT tnenglish_speaking.dbo.content_classifications VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000006',N'EDITORIAL',N'Giữ mức mục tiêu do biên tập viên khai báo trong tình huống. Không dùng điểm luyện tập để chứng nhận CEFR; không sửa phiên bản đã xuất bản hoặc báo cáo cũ.',N'A1',0);
INSERT tnenglish_speaking.dbo.content_learning_goals VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000006',N'COMMUNICATION');

/* Speaking 48CA0000-0000-4000-8000-000000000004: giữ toàn bộ nội dung, mức và version đã xuất bản; chỉ bổ sung mục tiêu/căn cứ. */
INSERT tnenglish_speaking.dbo.content_classifications VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000004',N'EDITORIAL',N'Giữ mức mục tiêu do biên tập viên khai báo trong tình huống. Không dùng điểm luyện tập để chứng nhận CEFR; không sửa phiên bản đã xuất bản hoặc báo cáo cũ.',N'B2',0);
INSERT tnenglish_speaking.dbo.content_learning_goals VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000004',N'COMMUNICATION');

INSERT tnenglish_speaking.dbo.content_learning_goals VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000004',N'WORKPLACE');

/* Speaking 48CA0000-0000-4000-8000-000000000005: giữ toàn bộ nội dung, mức và version đã xuất bản; chỉ bổ sung mục tiêu/căn cứ. */
INSERT tnenglish_speaking.dbo.content_classifications VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000005',N'EDITORIAL',N'Giữ mức mục tiêu do biên tập viên khai báo trong tình huống. Không dùng điểm luyện tập để chứng nhận CEFR; không sửa phiên bản đã xuất bản hoặc báo cáo cũ.',N'C1',0);
INSERT tnenglish_speaking.dbo.content_learning_goals VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000005',N'COMMUNICATION');

INSERT tnenglish_speaking.dbo.content_learning_goals VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000005',N'WORKPLACE');

/* Speaking 48CA0000-0000-4000-8000-000000000003: giữ toàn bộ nội dung, mức và version đã xuất bản; chỉ bổ sung mục tiêu/căn cứ. */
INSERT tnenglish_speaking.dbo.content_classifications VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000003',N'EDITORIAL',N'Giữ mức mục tiêu do biên tập viên khai báo trong tình huống. Không dùng điểm luyện tập để chứng nhận CEFR; không sửa phiên bản đã xuất bản hoặc báo cáo cũ.',N'B1',0);
INSERT tnenglish_speaking.dbo.content_learning_goals VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000003',N'COMMUNICATION');

/* Speaking 48CA0000-0000-4000-8000-000000000001: giữ toàn bộ nội dung, mức và version đã xuất bản; chỉ bổ sung mục tiêu/căn cứ. */
INSERT tnenglish_speaking.dbo.content_classifications VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000001',N'EDITORIAL',N'Giữ mức mục tiêu do biên tập viên khai báo trong tình huống. Không dùng điểm luyện tập để chứng nhận CEFR; không sửa phiên bản đã xuất bản hoặc báo cáo cũ.',N'A2',0);
INSERT tnenglish_speaking.dbo.content_learning_goals VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000001',N'COMMUNICATION');

/* Speaking 48CA0000-0000-4000-8000-000000000002: giữ toàn bộ nội dung, mức và version đã xuất bản; chỉ bổ sung mục tiêu/căn cứ. */
INSERT tnenglish_speaking.dbo.content_classifications VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000002',N'EDITORIAL',N'Giữ mức mục tiêu do biên tập viên khai báo trong tình huống. Không dùng điểm luyện tập để chứng nhận CEFR; không sửa phiên bản đã xuất bản hoặc báo cáo cũ.',N'A2',0);
INSERT tnenglish_speaking.dbo.content_learning_goals VALUES(N'SPEAKING',N'48CA0000-0000-4000-8000-000000000002',N'COMMUNICATION');

/* Lưu post-image trong cùng transaction để rollback kiểm tra chính xác trước khi khôi phục. */

SELECT * INTO [tnenglish_vocabulary].dbo.[classification_migration_083_after_vocabulary_sets] FROM [tnenglish_vocabulary].dbo.[vocabulary_sets];

SELECT * INTO [tnenglish_vocabulary].dbo.[classification_migration_083_after_word_sets] FROM [tnenglish_vocabulary].dbo.[word_sets];

SELECT * INTO [tnenglish_vocabulary].dbo.[classification_migration_083_after_categories] FROM [tnenglish_vocabulary].dbo.[categories];

SELECT * INTO [tnenglish_vocabulary].dbo.[classification_migration_083_after_module_topics] FROM [tnenglish_vocabulary].dbo.[module_topics];

SELECT * INTO [tnenglish_vocabulary].dbo.[classification_migration_083_after_vocabulary_collection_topics] FROM [tnenglish_vocabulary].dbo.[vocabulary_collection_topics];

SELECT * INTO [tnenglish_vocabulary].dbo.[classification_migration_083_after_cefr_levels] FROM [tnenglish_vocabulary].dbo.[cefr_levels];

SELECT * INTO [tnenglish_vocabulary].dbo.[classification_migration_083_after_learning_goals] FROM [tnenglish_vocabulary].dbo.[learning_goals];

SELECT * INTO [tnenglish_vocabulary].dbo.[classification_migration_083_after_content_classifications] FROM [tnenglish_vocabulary].dbo.[content_classifications];

SELECT * INTO [tnenglish_vocabulary].dbo.[classification_migration_083_after_content_learning_goals] FROM [tnenglish_vocabulary].dbo.[content_learning_goals];

SELECT * INTO [tnenglish_vocabulary].dbo.[classification_migration_083_after_content_classification_audit] FROM [tnenglish_vocabulary].dbo.[content_classification_audit];

SELECT * INTO [tnenglish_dictation].dbo.[classification_migration_083_after_dictation_lessons] FROM [tnenglish_dictation].dbo.[dictation_lessons];

SELECT * INTO [tnenglish_dictation].dbo.[classification_migration_083_after_dictation_lesson_topics] FROM [tnenglish_dictation].dbo.[dictation_lesson_topics];

SELECT * INTO [tnenglish_dictation].dbo.[classification_migration_083_after_module_topics] FROM [tnenglish_dictation].dbo.[module_topics];

SELECT * INTO [tnenglish_dictation].dbo.[classification_migration_083_after_cefr_levels] FROM [tnenglish_dictation].dbo.[cefr_levels];

SELECT * INTO [tnenglish_dictation].dbo.[classification_migration_083_after_learning_goals] FROM [tnenglish_dictation].dbo.[learning_goals];

SELECT * INTO [tnenglish_dictation].dbo.[classification_migration_083_after_content_classifications] FROM [tnenglish_dictation].dbo.[content_classifications];

SELECT * INTO [tnenglish_dictation].dbo.[classification_migration_083_after_content_learning_goals] FROM [tnenglish_dictation].dbo.[content_learning_goals];

SELECT * INTO [tnenglish_dictation].dbo.[classification_migration_083_after_content_classification_audit] FROM [tnenglish_dictation].dbo.[content_classification_audit];

SELECT * INTO [tnenglish_shadowing].dbo.[classification_migration_083_after_shadowing_lessons] FROM [tnenglish_shadowing].dbo.[shadowing_lessons];

SELECT * INTO [tnenglish_shadowing].dbo.[classification_migration_083_after_module_topics] FROM [tnenglish_shadowing].dbo.[module_topics];

SELECT * INTO [tnenglish_shadowing].dbo.[classification_migration_083_after_cefr_levels] FROM [tnenglish_shadowing].dbo.[cefr_levels];

SELECT * INTO [tnenglish_shadowing].dbo.[classification_migration_083_after_learning_goals] FROM [tnenglish_shadowing].dbo.[learning_goals];

SELECT * INTO [tnenglish_shadowing].dbo.[classification_migration_083_after_content_classifications] FROM [tnenglish_shadowing].dbo.[content_classifications];

SELECT * INTO [tnenglish_shadowing].dbo.[classification_migration_083_after_content_learning_goals] FROM [tnenglish_shadowing].dbo.[content_learning_goals];

SELECT * INTO [tnenglish_shadowing].dbo.[classification_migration_083_after_content_classification_audit] FROM [tnenglish_shadowing].dbo.[content_classification_audit];

SELECT * INTO [tnenglish_speaking].dbo.[classification_migration_083_after_cefr_levels] FROM [tnenglish_speaking].dbo.[cefr_levels];

SELECT * INTO [tnenglish_speaking].dbo.[classification_migration_083_after_learning_goals] FROM [tnenglish_speaking].dbo.[learning_goals];

SELECT * INTO [tnenglish_speaking].dbo.[classification_migration_083_after_content_classifications] FROM [tnenglish_speaking].dbo.[content_classifications];

SELECT * INTO [tnenglish_speaking].dbo.[classification_migration_083_after_content_learning_goals] FROM [tnenglish_speaking].dbo.[content_learning_goals];

SELECT * INTO [tnenglish_speaking].dbo.[classification_migration_083_after_content_classification_audit] FROM [tnenglish_speaking].dbo.[content_classification_audit];

UPDATE tnenglish_vocabulary.dbo.classification_migration_083_control SET state=N'APPLIED';
COMMIT;
/* Truy vấn xác minh: đủ 6 mức/5 mục tiêu mỗi module, các bộ luyện thi không bị gắn B1, các bài có chủ đề và căn cứ. */

SELECT N'tnenglish_dictation' database_name,(SELECT COUNT(*) FROM [tnenglish_dictation].dbo.cefr_levels) cefr_levels,(SELECT COUNT(*) FROM [tnenglish_dictation].dbo.learning_goals) learning_goals,(SELECT COUNT(*) FROM [tnenglish_dictation].dbo.content_classifications) classified_content;
SELECT content_kind,content_id,level_basis,reviewed_level FROM [tnenglish_dictation].dbo.content_classifications ORDER BY content_id;

SELECT N'tnenglish_shadowing' database_name,(SELECT COUNT(*) FROM [tnenglish_shadowing].dbo.cefr_levels) cefr_levels,(SELECT COUNT(*) FROM [tnenglish_shadowing].dbo.learning_goals) learning_goals,(SELECT COUNT(*) FROM [tnenglish_shadowing].dbo.content_classifications) classified_content;
SELECT content_kind,content_id,level_basis,reviewed_level FROM [tnenglish_shadowing].dbo.content_classifications ORDER BY content_id;

SELECT N'tnenglish_speaking' database_name,(SELECT COUNT(*) FROM [tnenglish_speaking].dbo.cefr_levels) cefr_levels,(SELECT COUNT(*) FROM [tnenglish_speaking].dbo.learning_goals) learning_goals,(SELECT COUNT(*) FROM [tnenglish_speaking].dbo.content_classifications) classified_content;
SELECT content_kind,content_id,level_basis,reviewed_level FROM [tnenglish_speaking].dbo.content_classifications ORDER BY content_id;

SELECT N'tnenglish_vocabulary' database_name,(SELECT COUNT(*) FROM [tnenglish_vocabulary].dbo.cefr_levels) cefr_levels,(SELECT COUNT(*) FROM [tnenglish_vocabulary].dbo.learning_goals) learning_goals,(SELECT COUNT(*) FROM [tnenglish_vocabulary].dbo.content_classifications) classified_content;
SELECT content_kind,content_id,level_basis,reviewed_level FROM [tnenglish_vocabulary].dbo.content_classifications ORDER BY content_id;

SELECT id,name,level,description FROM tnenglish_vocabulary.dbo.vocabulary_sets ORDER BY id;
SELECT id,level,description FROM tnenglish_dictation.dbo.dictation_lessons ORDER BY id;
SELECT id,level,topic_id,description FROM tnenglish_shadowing.dbo.shadowing_lessons ORDER BY id;
