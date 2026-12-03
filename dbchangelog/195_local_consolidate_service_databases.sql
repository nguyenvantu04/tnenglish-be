/* 195 - BREAKING cấu hình local: chuyển bốn DB kỹ năng MyPC_Tu vào hai DB service.
Owner yêu cầu dùng DB Windows thật ngày03/12, không dùng DB Docker sạch thay dữ liệu.
Biến thể mới của182: giữ nguyên bốn DB nguồn, archive083/115 không copy vào runtime.
Chỉ chấp nhận đúng danh sách bảng/archive đã inventory, schema nghiệp vụ phải khớp.
Giữ hai trigger Writing bất biến, không tắt bảo vệ nguồn hoặc bỏ trigger để copy.
Backup194 COPY_ONLY CHECKSUM/VERIFYONLY đủ8DB là tiền điều kiện, không phải restore rehearsal.
Chạy bằng sqlcmd -b -V16 với ExpectedServer, BackupVerified, WritersStopped, ChangelogRoot.
Hai target phải chưa dùng/rỗng. Lỗi trong transaction rollback target, có thể còn DB rỗng.
Không DROP/reset/restore/grant, không UPDATE/DROP/RENAME nguồn, không seed catalog.
Rollback trước cutover: dừng target, giữ nguyên nguồn, chưa tự xóa target hoặc backup.
Rollback sau target có writes: dừng writers, backup cả hai phía, reconcile bằng migration
được duyệt riêng trước trỏ nguồn cũ, không restore đè hoặc làm mất dữ liệu mới.
Bootstrap đồng bộ: schema/catalog không đổi so v5/192/193 (có sẵn2trigger Writing).
Archive nguồn KHÔNG phải seed/runtime, không tái xuất snapshot để hồi sinh bài đã xóa.
*/
:on error exit
USE [master];
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
-- Chốt instance/quyền và xác nhận vận hành trước mọi CREATE/copy.
IF N'$(ExpectedServer)'<>N'MyPC_Tu' OR CONVERT(nvarchar(128),SERVERPROPERTY('ServerName'))<>N'$(ExpectedServer)'
 THROW 51195,N'Phải xác nhận đúng SQL Server đích.',1;
-- Chỉ chấp nhận8backup194 có CHECKSUM/COPY_ONLY và đã hoàn tất trên instance này.
IF (SELECT COUNT(DISTINCT b.database_name) FROM msdb.dbo.backupset b
 JOIN msdb.dbo.backupmediafamily m ON m.media_set_id=b.media_set_id
 WHERE m.physical_device_name LIKE N'%tnenglish-local-pre-service-20261203-1905-%.bak'
 AND b.is_copy_only=1 AND b.has_backup_checksums=1 AND b.backup_finish_date IS NOT NULL)<>8
 THROW 51195,N'Chưa đủ8backup194; không tạo/copy target.',1;
IF N'$(BackupVerified)'<>N'YES' OR N'$(WritersStopped)'<>N'YES'
 THROW 51195,N'Cần backup xác minh và dừng toàn bộ writers trước migration.',1;
IF IS_SRVROLEMEMBER(N'sysadmin')<>1 THROW 51195,N'Migration cần operator sysadmin để inventory đầy đủ, không dùng tài khoản ứng dụng.',1;
IF EXISTS(SELECT 1 FROM (VALUES(N'tnenglish_dictation'),(N'tnenglish_shadowing'),(N'tnenglish_reading'),(N'tnenglish_writing')) n(name)
 LEFT JOIN sys.databases d ON d.name=n.name WHERE d.database_id IS NULL OR d.state<>0)
 THROW 51195,N'Thiếu DB nguồn ONLINE.',1;
-- Không chấp nhận phiên người dùng khác trong DB nguồn/đích; vẫn cần operator bảo đảm writers đã dừng.
IF EXISTS(SELECT 1 FROM sys.dm_exec_sessions WHERE is_user_process=1 AND session_id<>@@SPID
 AND database_id IN(DB_ID(N'tnenglish_dictation'),DB_ID(N'tnenglish_shadowing'),DB_ID(N'tnenglish_reading'),DB_ID(N'tnenglish_writing'),DB_ID(N'tnenglish_listening'),DB_ID(N'tnenglish_literacy')))
 THROW 51195,N'Còn phiên nguồn/đích; dừng ứng dụng trước migration.',1;
GO
-- Tạo target mới nếu chưa có; không ghi đè DB có marker, bảng hoặc object người dùng.
DECLARE @db sysname,@sql nvarchar(max);
DECLARE dest CURSOR LOCAL FAST_FORWARD FOR SELECT name FROM (VALUES(N'tnenglish_listening'),(N'tnenglish_literacy')) d(name);
OPEN dest; FETCH NEXT FROM dest INTO @db;
WHILE @@FETCH_STATUS=0
BEGIN
 IF DB_ID(@db) IS NULL
 BEGIN
  SET @sql=N'CREATE DATABASE '+QUOTENAME(@db)+N' COLLATE SQL_Latin1_General_CP1_CI_AS';
  EXEC sys.sp_executesql @sql;
 END;
 IF NOT EXISTS(SELECT 1 FROM sys.databases WHERE name=@db AND state=0) THROW 51195,N'Target không ONLINE.',1;
 SET @sql=N'USE '+QUOTENAME(@db)+N'; IF EXISTS(SELECT 1 FROM sys.objects WHERE is_ms_shipped=0) THROW 51195,N''Target không rỗng, không merge/upsert tự động.'',1;';
 EXEC sys.sp_executesql @sql;
 FETCH NEXT FROM dest INTO @db;
END;
CLOSE dest; DEALLOCATE dest;
GO
SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
BEGIN TRANSACTION;
GO
-- DDL target không seed, toàn bộ nằm trong transaction copy của hai DB.
USE [tnenglish_listening];
GO
:r $(ChangelogRoot)/192_six_db_tnenglish_listening_schema.sql
USE [tnenglish_literacy];
GO
:r $(ChangelogRoot)/193_six_db_tnenglish_literacy_schema.sql
GO
-- Nguồn tnenglish_dictation phải đúng inventory, không bỏ qua bảng/object ngoài baseline.
-- Allowlist chính xác: 19 bảng nghiệp vụ copy; 19 bảng archive chỉ giữ nguồn.
IF EXISTS(SELECT s.name,t.name FROM [tnenglish_dictation].sys.tables t JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id
 WHERE t.is_ms_shipped=0 EXCEPT SELECT N'dbo',v.name FROM (VALUES(N'audio_quality_reviews'),(N'cefr_levels'),(N'content_classification_audit'),(N'content_classifications'),(N'content_learning_goals'),(N'dictation_lesson_topics'),(N'dictation_lessons'),(N'dictation_results'),(N'dictation_runtime_settings'),(N'dictation_sentences'),(N'dictation_settings_audit'),(N'learning_goals'),(N'module_topic_audit'),(N'module_topics'),(N'practice_content_links'),(N'practice_content_mutex'),(N'practice_content_versions'),(N'topic_sync_state'),(N'topics'),(N'classification_migration_083_after_cefr_levels'),(N'classification_migration_083_after_content_classification_audit'),(N'classification_migration_083_after_content_classifications'),(N'classification_migration_083_after_content_learning_goals'),(N'classification_migration_083_after_dictation_lesson_topics'),(N'classification_migration_083_after_dictation_lessons'),(N'classification_migration_083_after_learning_goals'),(N'classification_migration_083_after_module_topics'),(N'classification_migration_083_before_dictation_lesson_topics'),(N'classification_migration_083_before_dictation_lessons'),(N'classification_migration_083_before_module_topics'),(N'zz_audio115_audio_quality_reviews'),(N'zz_audio115_content_classification_audit'),(N'zz_audio115_content_classifications'),(N'zz_audio115_content_learning_goals'),(N'zz_audio115_dictation_lesson_topics'),(N'zz_audio115_dictation_lessons'),(N'zz_audio115_dictation_results'),(N'zz_audio115_dictation_sentences')) v(name))
 OR EXISTS(SELECT N'dbo',v.name FROM (VALUES(N'audio_quality_reviews'),(N'cefr_levels'),(N'content_classification_audit'),(N'content_classifications'),(N'content_learning_goals'),(N'dictation_lesson_topics'),(N'dictation_lessons'),(N'dictation_results'),(N'dictation_runtime_settings'),(N'dictation_sentences'),(N'dictation_settings_audit'),(N'learning_goals'),(N'module_topic_audit'),(N'module_topics'),(N'practice_content_links'),(N'practice_content_mutex'),(N'practice_content_versions'),(N'topic_sync_state'),(N'topics'),(N'classification_migration_083_after_cefr_levels'),(N'classification_migration_083_after_content_classification_audit'),(N'classification_migration_083_after_content_classifications'),(N'classification_migration_083_after_content_learning_goals'),(N'classification_migration_083_after_dictation_lesson_topics'),(N'classification_migration_083_after_dictation_lessons'),(N'classification_migration_083_after_learning_goals'),(N'classification_migration_083_after_module_topics'),(N'classification_migration_083_before_dictation_lesson_topics'),(N'classification_migration_083_before_dictation_lessons'),(N'classification_migration_083_before_module_topics'),(N'zz_audio115_audio_quality_reviews'),(N'zz_audio115_content_classification_audit'),(N'zz_audio115_content_classifications'),(N'zz_audio115_content_learning_goals'),(N'zz_audio115_dictation_lesson_topics'),(N'zz_audio115_dictation_lessons'),(N'zz_audio115_dictation_results'),(N'zz_audio115_dictation_sentences')) v(name)
 EXCEPT SELECT s.name,t.name FROM [tnenglish_dictation].sys.tables t JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE t.is_ms_shipped=0)
 THROW 51195,N'Bảng nguồn khác inventory local; không bỏ qua drift hoặc archive mới.',1;
IF EXISTS(SELECT 1 FROM [tnenglish_dictation].sys.objects WHERE is_ms_shipped=0 AND type IN('V','P','FN','IF','TF','SO','SN')) THROW 51195,N'Nguồn có object chưa hỗ trợ copy.',1;
-- Khóa bảng nguồn tnenglish_dictation.dbo.audio_quality_reviews đến hết transaction, không cập nhật nguồn.
DECLARE @lock_dictation_audio_quality_reviews bigint;
SELECT @lock_dictation_audio_quality_reviews=COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[audio_quality_reviews] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_dictation.dbo.cefr_levels đến hết transaction, không cập nhật nguồn.
DECLARE @lock_dictation_cefr_levels bigint;
SELECT @lock_dictation_cefr_levels=COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[cefr_levels] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_dictation.dbo.content_classification_audit đến hết transaction, không cập nhật nguồn.
DECLARE @lock_dictation_content_classification_audit bigint;
SELECT @lock_dictation_content_classification_audit=COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[content_classification_audit] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_dictation.dbo.content_classifications đến hết transaction, không cập nhật nguồn.
DECLARE @lock_dictation_content_classifications bigint;
SELECT @lock_dictation_content_classifications=COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[content_classifications] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_dictation.dbo.content_learning_goals đến hết transaction, không cập nhật nguồn.
DECLARE @lock_dictation_content_learning_goals bigint;
SELECT @lock_dictation_content_learning_goals=COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[content_learning_goals] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_dictation.dbo.dictation_lesson_topics đến hết transaction, không cập nhật nguồn.
DECLARE @lock_dictation_dictation_lesson_topics bigint;
SELECT @lock_dictation_dictation_lesson_topics=COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[dictation_lesson_topics] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_dictation.dbo.dictation_lessons đến hết transaction, không cập nhật nguồn.
DECLARE @lock_dictation_dictation_lessons bigint;
SELECT @lock_dictation_dictation_lessons=COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[dictation_lessons] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_dictation.dbo.dictation_results đến hết transaction, không cập nhật nguồn.
DECLARE @lock_dictation_dictation_results bigint;
SELECT @lock_dictation_dictation_results=COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[dictation_results] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_dictation.dbo.dictation_runtime_settings đến hết transaction, không cập nhật nguồn.
DECLARE @lock_dictation_dictation_runtime_settings bigint;
SELECT @lock_dictation_dictation_runtime_settings=COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[dictation_runtime_settings] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_dictation.dbo.dictation_sentences đến hết transaction, không cập nhật nguồn.
DECLARE @lock_dictation_dictation_sentences bigint;
SELECT @lock_dictation_dictation_sentences=COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[dictation_sentences] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_dictation.dbo.dictation_settings_audit đến hết transaction, không cập nhật nguồn.
DECLARE @lock_dictation_dictation_settings_audit bigint;
SELECT @lock_dictation_dictation_settings_audit=COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[dictation_settings_audit] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_dictation.dbo.learning_goals đến hết transaction, không cập nhật nguồn.
DECLARE @lock_dictation_learning_goals bigint;
SELECT @lock_dictation_learning_goals=COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[learning_goals] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_dictation.dbo.module_topic_audit đến hết transaction, không cập nhật nguồn.
DECLARE @lock_dictation_module_topic_audit bigint;
SELECT @lock_dictation_module_topic_audit=COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[module_topic_audit] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_dictation.dbo.module_topics đến hết transaction, không cập nhật nguồn.
DECLARE @lock_dictation_module_topics bigint;
SELECT @lock_dictation_module_topics=COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[module_topics] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_dictation.dbo.practice_content_links đến hết transaction, không cập nhật nguồn.
DECLARE @lock_dictation_practice_content_links bigint;
SELECT @lock_dictation_practice_content_links=COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[practice_content_links] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_dictation.dbo.practice_content_mutex đến hết transaction, không cập nhật nguồn.
DECLARE @lock_dictation_practice_content_mutex bigint;
SELECT @lock_dictation_practice_content_mutex=COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[practice_content_mutex] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_dictation.dbo.practice_content_versions đến hết transaction, không cập nhật nguồn.
DECLARE @lock_dictation_practice_content_versions bigint;
SELECT @lock_dictation_practice_content_versions=COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[practice_content_versions] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_dictation.dbo.topic_sync_state đến hết transaction, không cập nhật nguồn.
DECLARE @lock_dictation_topic_sync_state bigint;
SELECT @lock_dictation_topic_sync_state=COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[topic_sync_state] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_dictation.dbo.topics đến hết transaction, không cập nhật nguồn.
DECLARE @lock_dictation_topics bigint;
SELECT @lock_dictation_topics=COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[topics] WITH(TABLOCKX,HOLDLOCK);
GO
-- Nguồn tnenglish_shadowing phải đúng inventory, không bỏ qua bảng/object ngoài baseline.
-- Allowlist chính xác: 21 bảng nghiệp vụ copy; 17 bảng archive chỉ giữ nguồn.
IF EXISTS(SELECT s.name,t.name FROM [tnenglish_shadowing].sys.tables t JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id
 WHERE t.is_ms_shipped=0 EXCEPT SELECT N'dbo',v.name FROM (VALUES(N'audio_quality_reviews'),(N'cefr_levels'),(N'content_classification_audit'),(N'content_classifications'),(N'content_learning_goals'),(N'learning_goals'),(N'module_topic_audit'),(N'module_topics'),(N'personal_media'),(N'personal_media_attempts'),(N'personal_media_operations'),(N'personal_media_progress'),(N'personal_media_tickets'),(N'personal_media_usage'),(N'personal_media_versions'),(N'shadowing_attempts'),(N'shadowing_catalog_audit'),(N'shadowing_lessons'),(N'shadowing_runtime_settings'),(N'shadowing_sentences'),(N'shadowing_settings_audit'),(N'classification_migration_083_after_cefr_levels'),(N'classification_migration_083_after_content_classification_audit'),(N'classification_migration_083_after_content_classifications'),(N'classification_migration_083_after_content_learning_goals'),(N'classification_migration_083_after_learning_goals'),(N'classification_migration_083_after_module_topics'),(N'classification_migration_083_after_shadowing_lessons'),(N'classification_migration_083_before_module_topics'),(N'classification_migration_083_before_shadowing_lessons'),(N'zz_audio115_audio_quality_reviews'),(N'zz_audio115_content_classification_audit'),(N'zz_audio115_content_classifications'),(N'zz_audio115_content_learning_goals'),(N'zz_audio115_shadowing_attempts'),(N'zz_audio115_shadowing_catalog_audit'),(N'zz_audio115_shadowing_lessons'),(N'zz_audio115_shadowing_sentences')) v(name))
 OR EXISTS(SELECT N'dbo',v.name FROM (VALUES(N'audio_quality_reviews'),(N'cefr_levels'),(N'content_classification_audit'),(N'content_classifications'),(N'content_learning_goals'),(N'learning_goals'),(N'module_topic_audit'),(N'module_topics'),(N'personal_media'),(N'personal_media_attempts'),(N'personal_media_operations'),(N'personal_media_progress'),(N'personal_media_tickets'),(N'personal_media_usage'),(N'personal_media_versions'),(N'shadowing_attempts'),(N'shadowing_catalog_audit'),(N'shadowing_lessons'),(N'shadowing_runtime_settings'),(N'shadowing_sentences'),(N'shadowing_settings_audit'),(N'classification_migration_083_after_cefr_levels'),(N'classification_migration_083_after_content_classification_audit'),(N'classification_migration_083_after_content_classifications'),(N'classification_migration_083_after_content_learning_goals'),(N'classification_migration_083_after_learning_goals'),(N'classification_migration_083_after_module_topics'),(N'classification_migration_083_after_shadowing_lessons'),(N'classification_migration_083_before_module_topics'),(N'classification_migration_083_before_shadowing_lessons'),(N'zz_audio115_audio_quality_reviews'),(N'zz_audio115_content_classification_audit'),(N'zz_audio115_content_classifications'),(N'zz_audio115_content_learning_goals'),(N'zz_audio115_shadowing_attempts'),(N'zz_audio115_shadowing_catalog_audit'),(N'zz_audio115_shadowing_lessons'),(N'zz_audio115_shadowing_sentences')) v(name)
 EXCEPT SELECT s.name,t.name FROM [tnenglish_shadowing].sys.tables t JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE t.is_ms_shipped=0)
 THROW 51195,N'Bảng nguồn khác inventory local; không bỏ qua drift hoặc archive mới.',1;
IF EXISTS(SELECT 1 FROM [tnenglish_shadowing].sys.objects WHERE is_ms_shipped=0 AND type IN('V','P','FN','IF','TF','SO','SN')) THROW 51195,N'Nguồn có object chưa hỗ trợ copy.',1;
-- Khóa bảng nguồn tnenglish_shadowing.dbo.audio_quality_reviews đến hết transaction, không cập nhật nguồn.
DECLARE @lock_shadowing_audio_quality_reviews bigint;
SELECT @lock_shadowing_audio_quality_reviews=COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[audio_quality_reviews] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_shadowing.dbo.cefr_levels đến hết transaction, không cập nhật nguồn.
DECLARE @lock_shadowing_cefr_levels bigint;
SELECT @lock_shadowing_cefr_levels=COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[cefr_levels] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_shadowing.dbo.content_classification_audit đến hết transaction, không cập nhật nguồn.
DECLARE @lock_shadowing_content_classification_audit bigint;
SELECT @lock_shadowing_content_classification_audit=COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[content_classification_audit] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_shadowing.dbo.content_classifications đến hết transaction, không cập nhật nguồn.
DECLARE @lock_shadowing_content_classifications bigint;
SELECT @lock_shadowing_content_classifications=COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[content_classifications] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_shadowing.dbo.content_learning_goals đến hết transaction, không cập nhật nguồn.
DECLARE @lock_shadowing_content_learning_goals bigint;
SELECT @lock_shadowing_content_learning_goals=COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[content_learning_goals] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_shadowing.dbo.learning_goals đến hết transaction, không cập nhật nguồn.
DECLARE @lock_shadowing_learning_goals bigint;
SELECT @lock_shadowing_learning_goals=COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[learning_goals] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_shadowing.dbo.module_topic_audit đến hết transaction, không cập nhật nguồn.
DECLARE @lock_shadowing_module_topic_audit bigint;
SELECT @lock_shadowing_module_topic_audit=COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[module_topic_audit] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_shadowing.dbo.module_topics đến hết transaction, không cập nhật nguồn.
DECLARE @lock_shadowing_module_topics bigint;
SELECT @lock_shadowing_module_topics=COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[module_topics] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_shadowing.dbo.personal_media đến hết transaction, không cập nhật nguồn.
DECLARE @lock_shadowing_personal_media bigint;
SELECT @lock_shadowing_personal_media=COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[personal_media] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_shadowing.dbo.personal_media_attempts đến hết transaction, không cập nhật nguồn.
DECLARE @lock_shadowing_personal_media_attempts bigint;
SELECT @lock_shadowing_personal_media_attempts=COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[personal_media_attempts] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_shadowing.dbo.personal_media_operations đến hết transaction, không cập nhật nguồn.
DECLARE @lock_shadowing_personal_media_operations bigint;
SELECT @lock_shadowing_personal_media_operations=COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[personal_media_operations] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_shadowing.dbo.personal_media_progress đến hết transaction, không cập nhật nguồn.
DECLARE @lock_shadowing_personal_media_progress bigint;
SELECT @lock_shadowing_personal_media_progress=COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[personal_media_progress] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_shadowing.dbo.personal_media_tickets đến hết transaction, không cập nhật nguồn.
DECLARE @lock_shadowing_personal_media_tickets bigint;
SELECT @lock_shadowing_personal_media_tickets=COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[personal_media_tickets] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_shadowing.dbo.personal_media_usage đến hết transaction, không cập nhật nguồn.
DECLARE @lock_shadowing_personal_media_usage bigint;
SELECT @lock_shadowing_personal_media_usage=COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[personal_media_usage] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_shadowing.dbo.personal_media_versions đến hết transaction, không cập nhật nguồn.
DECLARE @lock_shadowing_personal_media_versions bigint;
SELECT @lock_shadowing_personal_media_versions=COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[personal_media_versions] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_shadowing.dbo.shadowing_attempts đến hết transaction, không cập nhật nguồn.
DECLARE @lock_shadowing_shadowing_attempts bigint;
SELECT @lock_shadowing_shadowing_attempts=COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[shadowing_attempts] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_shadowing.dbo.shadowing_catalog_audit đến hết transaction, không cập nhật nguồn.
DECLARE @lock_shadowing_shadowing_catalog_audit bigint;
SELECT @lock_shadowing_shadowing_catalog_audit=COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[shadowing_catalog_audit] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_shadowing.dbo.shadowing_lessons đến hết transaction, không cập nhật nguồn.
DECLARE @lock_shadowing_shadowing_lessons bigint;
SELECT @lock_shadowing_shadowing_lessons=COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[shadowing_lessons] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_shadowing.dbo.shadowing_runtime_settings đến hết transaction, không cập nhật nguồn.
DECLARE @lock_shadowing_shadowing_runtime_settings bigint;
SELECT @lock_shadowing_shadowing_runtime_settings=COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[shadowing_runtime_settings] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_shadowing.dbo.shadowing_sentences đến hết transaction, không cập nhật nguồn.
DECLARE @lock_shadowing_shadowing_sentences bigint;
SELECT @lock_shadowing_shadowing_sentences=COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[shadowing_sentences] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_shadowing.dbo.shadowing_settings_audit đến hết transaction, không cập nhật nguồn.
DECLARE @lock_shadowing_shadowing_settings_audit bigint;
SELECT @lock_shadowing_shadowing_settings_audit=COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[shadowing_settings_audit] WITH(TABLOCKX,HOLDLOCK);
GO
-- Nguồn tnenglish_reading phải đúng inventory, không bỏ qua bảng/object ngoài baseline.
-- Allowlist chính xác: 11 bảng nghiệp vụ copy; 0 bảng archive chỉ giữ nguồn.
IF EXISTS(SELECT s.name,t.name FROM [tnenglish_reading].sys.tables t JOIN [tnenglish_reading].sys.schemas s ON s.schema_id=t.schema_id
 WHERE t.is_ms_shipped=0 EXCEPT SELECT N'dbo',v.name FROM (VALUES(N'module_topic_audit'),(N'module_topics'),(N'reading_ai_explanations'),(N'reading_ai_usage'),(N'reading_attempt_answers'),(N'reading_attempt_results'),(N'reading_attempts'),(N'reading_content_audit'),(N'reading_lesson_versions'),(N'reading_lessons'),(N'reading_operations')) v(name))
 OR EXISTS(SELECT N'dbo',v.name FROM (VALUES(N'module_topic_audit'),(N'module_topics'),(N'reading_ai_explanations'),(N'reading_ai_usage'),(N'reading_attempt_answers'),(N'reading_attempt_results'),(N'reading_attempts'),(N'reading_content_audit'),(N'reading_lesson_versions'),(N'reading_lessons'),(N'reading_operations')) v(name)
 EXCEPT SELECT s.name,t.name FROM [tnenglish_reading].sys.tables t JOIN [tnenglish_reading].sys.schemas s ON s.schema_id=t.schema_id WHERE t.is_ms_shipped=0)
 THROW 51195,N'Bảng nguồn khác inventory local; không bỏ qua drift hoặc archive mới.',1;
IF EXISTS(SELECT 1 FROM [tnenglish_reading].sys.objects WHERE is_ms_shipped=0 AND type IN('V','P','FN','IF','TF','SO','SN')) THROW 51195,N'Nguồn có object chưa hỗ trợ copy.',1;
-- Khóa bảng nguồn tnenglish_reading.dbo.module_topic_audit đến hết transaction, không cập nhật nguồn.
DECLARE @lock_reading_module_topic_audit bigint;
SELECT @lock_reading_module_topic_audit=COUNT_BIG(*) FROM [tnenglish_reading].[dbo].[module_topic_audit] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_reading.dbo.module_topics đến hết transaction, không cập nhật nguồn.
DECLARE @lock_reading_module_topics bigint;
SELECT @lock_reading_module_topics=COUNT_BIG(*) FROM [tnenglish_reading].[dbo].[module_topics] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_reading.dbo.reading_ai_explanations đến hết transaction, không cập nhật nguồn.
DECLARE @lock_reading_reading_ai_explanations bigint;
SELECT @lock_reading_reading_ai_explanations=COUNT_BIG(*) FROM [tnenglish_reading].[dbo].[reading_ai_explanations] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_reading.dbo.reading_ai_usage đến hết transaction, không cập nhật nguồn.
DECLARE @lock_reading_reading_ai_usage bigint;
SELECT @lock_reading_reading_ai_usage=COUNT_BIG(*) FROM [tnenglish_reading].[dbo].[reading_ai_usage] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_reading.dbo.reading_attempt_answers đến hết transaction, không cập nhật nguồn.
DECLARE @lock_reading_reading_attempt_answers bigint;
SELECT @lock_reading_reading_attempt_answers=COUNT_BIG(*) FROM [tnenglish_reading].[dbo].[reading_attempt_answers] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_reading.dbo.reading_attempt_results đến hết transaction, không cập nhật nguồn.
DECLARE @lock_reading_reading_attempt_results bigint;
SELECT @lock_reading_reading_attempt_results=COUNT_BIG(*) FROM [tnenglish_reading].[dbo].[reading_attempt_results] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_reading.dbo.reading_attempts đến hết transaction, không cập nhật nguồn.
DECLARE @lock_reading_reading_attempts bigint;
SELECT @lock_reading_reading_attempts=COUNT_BIG(*) FROM [tnenglish_reading].[dbo].[reading_attempts] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_reading.dbo.reading_content_audit đến hết transaction, không cập nhật nguồn.
DECLARE @lock_reading_reading_content_audit bigint;
SELECT @lock_reading_reading_content_audit=COUNT_BIG(*) FROM [tnenglish_reading].[dbo].[reading_content_audit] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_reading.dbo.reading_lesson_versions đến hết transaction, không cập nhật nguồn.
DECLARE @lock_reading_reading_lesson_versions bigint;
SELECT @lock_reading_reading_lesson_versions=COUNT_BIG(*) FROM [tnenglish_reading].[dbo].[reading_lesson_versions] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_reading.dbo.reading_lessons đến hết transaction, không cập nhật nguồn.
DECLARE @lock_reading_reading_lessons bigint;
SELECT @lock_reading_reading_lessons=COUNT_BIG(*) FROM [tnenglish_reading].[dbo].[reading_lessons] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_reading.dbo.reading_operations đến hết transaction, không cập nhật nguồn.
DECLARE @lock_reading_reading_operations bigint;
SELECT @lock_reading_reading_operations=COUNT_BIG(*) FROM [tnenglish_reading].[dbo].[reading_operations] WITH(TABLOCKX,HOLDLOCK);
GO
-- Nguồn tnenglish_writing phải đúng inventory, không bỏ qua bảng/object ngoài baseline.
-- Allowlist chính xác: 12 bảng nghiệp vụ copy; 0 bảng archive chỉ giữ nguồn.
IF EXISTS(SELECT s.name,t.name FROM [tnenglish_writing].sys.tables t JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id
 WHERE t.is_ms_shipped=0 EXCEPT SELECT N'dbo',v.name FROM (VALUES(N'module_topic_audit'),(N'module_topics'),(N'writing_content_audit'),(N'writing_evaluation_results'),(N'writing_evaluations'),(N'writing_lesson_versions'),(N'writing_lessons'),(N'writing_operations'),(N'writing_submissions'),(N'writing_task_type_audit'),(N'writing_task_types'),(N'writing_works')) v(name))
 OR EXISTS(SELECT N'dbo',v.name FROM (VALUES(N'module_topic_audit'),(N'module_topics'),(N'writing_content_audit'),(N'writing_evaluation_results'),(N'writing_evaluations'),(N'writing_lesson_versions'),(N'writing_lessons'),(N'writing_operations'),(N'writing_submissions'),(N'writing_task_type_audit'),(N'writing_task_types'),(N'writing_works')) v(name)
 EXCEPT SELECT s.name,t.name FROM [tnenglish_writing].sys.tables t JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE t.is_ms_shipped=0)
 THROW 51195,N'Bảng nguồn khác inventory local; không bỏ qua drift hoặc archive mới.',1;
IF EXISTS(SELECT 1 FROM [tnenglish_writing].sys.objects WHERE is_ms_shipped=0 AND type IN('V','P','FN','IF','TF','SO','SN')) THROW 51195,N'Nguồn có object chưa hỗ trợ copy.',1;
-- Khóa bảng nguồn tnenglish_writing.dbo.module_topic_audit đến hết transaction, không cập nhật nguồn.
DECLARE @lock_writing_module_topic_audit bigint;
SELECT @lock_writing_module_topic_audit=COUNT_BIG(*) FROM [tnenglish_writing].[dbo].[module_topic_audit] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_writing.dbo.module_topics đến hết transaction, không cập nhật nguồn.
DECLARE @lock_writing_module_topics bigint;
SELECT @lock_writing_module_topics=COUNT_BIG(*) FROM [tnenglish_writing].[dbo].[module_topics] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_writing.dbo.writing_content_audit đến hết transaction, không cập nhật nguồn.
DECLARE @lock_writing_writing_content_audit bigint;
SELECT @lock_writing_writing_content_audit=COUNT_BIG(*) FROM [tnenglish_writing].[dbo].[writing_content_audit] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_writing.dbo.writing_evaluation_results đến hết transaction, không cập nhật nguồn.
DECLARE @lock_writing_writing_evaluation_results bigint;
SELECT @lock_writing_writing_evaluation_results=COUNT_BIG(*) FROM [tnenglish_writing].[dbo].[writing_evaluation_results] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_writing.dbo.writing_evaluations đến hết transaction, không cập nhật nguồn.
DECLARE @lock_writing_writing_evaluations bigint;
SELECT @lock_writing_writing_evaluations=COUNT_BIG(*) FROM [tnenglish_writing].[dbo].[writing_evaluations] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_writing.dbo.writing_lesson_versions đến hết transaction, không cập nhật nguồn.
DECLARE @lock_writing_writing_lesson_versions bigint;
SELECT @lock_writing_writing_lesson_versions=COUNT_BIG(*) FROM [tnenglish_writing].[dbo].[writing_lesson_versions] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_writing.dbo.writing_lessons đến hết transaction, không cập nhật nguồn.
DECLARE @lock_writing_writing_lessons bigint;
SELECT @lock_writing_writing_lessons=COUNT_BIG(*) FROM [tnenglish_writing].[dbo].[writing_lessons] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_writing.dbo.writing_operations đến hết transaction, không cập nhật nguồn.
DECLARE @lock_writing_writing_operations bigint;
SELECT @lock_writing_writing_operations=COUNT_BIG(*) FROM [tnenglish_writing].[dbo].[writing_operations] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_writing.dbo.writing_submissions đến hết transaction, không cập nhật nguồn.
DECLARE @lock_writing_writing_submissions bigint;
SELECT @lock_writing_writing_submissions=COUNT_BIG(*) FROM [tnenglish_writing].[dbo].[writing_submissions] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_writing.dbo.writing_task_type_audit đến hết transaction, không cập nhật nguồn.
DECLARE @lock_writing_writing_task_type_audit bigint;
SELECT @lock_writing_writing_task_type_audit=COUNT_BIG(*) FROM [tnenglish_writing].[dbo].[writing_task_type_audit] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_writing.dbo.writing_task_types đến hết transaction, không cập nhật nguồn.
DECLARE @lock_writing_writing_task_types bigint;
SELECT @lock_writing_writing_task_types=COUNT_BIG(*) FROM [tnenglish_writing].[dbo].[writing_task_types] WITH(TABLOCKX,HOLDLOCK);
GO
-- Khóa bảng nguồn tnenglish_writing.dbo.writing_works đến hết transaction, không cập nhật nguồn.
DECLARE @lock_writing_writing_works bigint;
SELECT @lock_writing_writing_works=COUNT_BIG(*) FROM [tnenglish_writing].[dbo].[writing_works] WITH(TABLOCKX,HOLDLOCK);
GO
-- Allowlist nghiệp vụ dùng chung verifier, không truy vấn nội dung/archive để seed.
CREATE TABLE #local_migration_tables(module_schema sysname NOT NULL,table_name sysname NOT NULL,PRIMARY KEY(module_schema,table_name));
INSERT #local_migration_tables VALUES(N'dictation',N'audio_quality_reviews'),(N'dictation',N'cefr_levels'),(N'dictation',N'content_classification_audit'),(N'dictation',N'content_classifications'),(N'dictation',N'content_learning_goals'),(N'dictation',N'dictation_lesson_topics'),(N'dictation',N'dictation_lessons'),(N'dictation',N'dictation_results'),(N'dictation',N'dictation_runtime_settings'),(N'dictation',N'dictation_sentences'),(N'dictation',N'dictation_settings_audit'),(N'dictation',N'learning_goals'),(N'dictation',N'module_topic_audit'),(N'dictation',N'module_topics'),(N'dictation',N'practice_content_links'),(N'dictation',N'practice_content_mutex'),(N'dictation',N'practice_content_versions'),(N'dictation',N'topic_sync_state'),(N'dictation',N'topics'),(N'shadowing',N'audio_quality_reviews'),(N'shadowing',N'cefr_levels'),(N'shadowing',N'content_classification_audit'),(N'shadowing',N'content_classifications'),(N'shadowing',N'content_learning_goals'),(N'shadowing',N'learning_goals'),(N'shadowing',N'module_topic_audit'),(N'shadowing',N'module_topics'),(N'shadowing',N'personal_media'),(N'shadowing',N'personal_media_attempts'),(N'shadowing',N'personal_media_operations'),(N'shadowing',N'personal_media_progress'),(N'shadowing',N'personal_media_tickets'),(N'shadowing',N'personal_media_usage'),(N'shadowing',N'personal_media_versions'),(N'shadowing',N'shadowing_attempts'),(N'shadowing',N'shadowing_catalog_audit'),(N'shadowing',N'shadowing_lessons'),(N'shadowing',N'shadowing_runtime_settings'),(N'shadowing',N'shadowing_sentences'),(N'shadowing',N'shadowing_settings_audit'),(N'reading',N'module_topic_audit'),(N'reading',N'module_topics'),(N'reading',N'reading_ai_explanations'),(N'reading',N'reading_ai_usage'),(N'reading',N'reading_attempt_answers'),(N'reading',N'reading_attempt_results'),(N'reading',N'reading_attempts'),(N'reading',N'reading_content_audit'),(N'reading',N'reading_lesson_versions'),(N'reading',N'reading_lessons'),(N'reading',N'reading_operations'),(N'writing',N'module_topic_audit'),(N'writing',N'module_topics'),(N'writing',N'writing_content_audit'),(N'writing',N'writing_evaluation_results'),(N'writing',N'writing_evaluations'),(N'writing',N'writing_lesson_versions'),(N'writing',N'writing_lessons'),(N'writing',N'writing_operations'),(N'writing',N'writing_submissions'),(N'writing',N'writing_task_type_audit'),(N'writing',N'writing_task_types'),(N'writing',N'writing_works');
GO
-- Kiểm tra identity/default/index/PK/UQ/FK/CHECK sau khóa, trước bất kỳ copy nào.
:r $(ChangelogRoot)/196_local_service_database_metadata_verify.sql
USE [tnenglish_listening];
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'audio_quality_reviews'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.audio_quality_reviews'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.audio_quality_reviews')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'audio_quality_reviews')
 THROW 51195,N'Metadata nguồn/đích không khớp: dictation.audio_quality_reviews.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [dictation].[audio_quality_reviews] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'cefr_levels'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.cefr_levels'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.cefr_levels')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'cefr_levels')
 THROW 51195,N'Metadata nguồn/đích không khớp: dictation.cefr_levels.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [dictation].[cefr_levels] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'content_classification_audit'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.content_classification_audit'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.content_classification_audit')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'content_classification_audit')
 THROW 51195,N'Metadata nguồn/đích không khớp: dictation.content_classification_audit.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [dictation].[content_classification_audit] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'content_classifications'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.content_classifications'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.content_classifications')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'content_classifications')
 THROW 51195,N'Metadata nguồn/đích không khớp: dictation.content_classifications.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [dictation].[content_classifications] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'content_learning_goals'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.content_learning_goals'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.content_learning_goals')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'content_learning_goals')
 THROW 51195,N'Metadata nguồn/đích không khớp: dictation.content_learning_goals.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [dictation].[content_learning_goals] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'dictation_lesson_topics'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.dictation_lesson_topics'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.dictation_lesson_topics')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'dictation_lesson_topics')
 THROW 51195,N'Metadata nguồn/đích không khớp: dictation.dictation_lesson_topics.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [dictation].[dictation_lesson_topics] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'dictation_lessons'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.dictation_lessons'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.dictation_lessons')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'dictation_lessons')
 THROW 51195,N'Metadata nguồn/đích không khớp: dictation.dictation_lessons.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [dictation].[dictation_lessons] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'dictation_results'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.dictation_results'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.dictation_results')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'dictation_results')
 THROW 51195,N'Metadata nguồn/đích không khớp: dictation.dictation_results.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [dictation].[dictation_results] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'dictation_runtime_settings'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.dictation_runtime_settings'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.dictation_runtime_settings')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'dictation_runtime_settings')
 THROW 51195,N'Metadata nguồn/đích không khớp: dictation.dictation_runtime_settings.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [dictation].[dictation_runtime_settings] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'dictation_sentences'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.dictation_sentences'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.dictation_sentences')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'dictation_sentences')
 THROW 51195,N'Metadata nguồn/đích không khớp: dictation.dictation_sentences.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [dictation].[dictation_sentences] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'dictation_settings_audit'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.dictation_settings_audit'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.dictation_settings_audit')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'dictation_settings_audit')
 THROW 51195,N'Metadata nguồn/đích không khớp: dictation.dictation_settings_audit.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [dictation].[dictation_settings_audit] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'learning_goals'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.learning_goals'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.learning_goals')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'learning_goals')
 THROW 51195,N'Metadata nguồn/đích không khớp: dictation.learning_goals.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [dictation].[learning_goals] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'module_topic_audit'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.module_topic_audit'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.module_topic_audit')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'module_topic_audit')
 THROW 51195,N'Metadata nguồn/đích không khớp: dictation.module_topic_audit.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [dictation].[module_topic_audit] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'module_topics'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.module_topics'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.module_topics')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'module_topics')
 THROW 51195,N'Metadata nguồn/đích không khớp: dictation.module_topics.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [dictation].[module_topics] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'practice_content_links'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.practice_content_links'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.practice_content_links')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'practice_content_links')
 THROW 51195,N'Metadata nguồn/đích không khớp: dictation.practice_content_links.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [dictation].[practice_content_links] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'practice_content_mutex'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.practice_content_mutex'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.practice_content_mutex')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'practice_content_mutex')
 THROW 51195,N'Metadata nguồn/đích không khớp: dictation.practice_content_mutex.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [dictation].[practice_content_mutex] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'practice_content_versions'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.practice_content_versions'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.practice_content_versions')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'practice_content_versions')
 THROW 51195,N'Metadata nguồn/đích không khớp: dictation.practice_content_versions.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [dictation].[practice_content_versions] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'topic_sync_state'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.topic_sync_state'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.topic_sync_state')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'topic_sync_state')
 THROW 51195,N'Metadata nguồn/đích không khớp: dictation.topic_sync_state.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [dictation].[topic_sync_state] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'topics'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.topics'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'dictation.topics')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_dictation].sys.columns c JOIN [tnenglish_dictation].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_dictation].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'topics')
 THROW 51195,N'Metadata nguồn/đích không khớp: dictation.topics.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [dictation].[topics] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'audio_quality_reviews'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.audio_quality_reviews'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.audio_quality_reviews')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'audio_quality_reviews')
 THROW 51195,N'Metadata nguồn/đích không khớp: shadowing.audio_quality_reviews.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [shadowing].[audio_quality_reviews] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'cefr_levels'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.cefr_levels'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.cefr_levels')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'cefr_levels')
 THROW 51195,N'Metadata nguồn/đích không khớp: shadowing.cefr_levels.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [shadowing].[cefr_levels] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'content_classification_audit'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.content_classification_audit'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.content_classification_audit')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'content_classification_audit')
 THROW 51195,N'Metadata nguồn/đích không khớp: shadowing.content_classification_audit.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [shadowing].[content_classification_audit] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'content_classifications'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.content_classifications'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.content_classifications')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'content_classifications')
 THROW 51195,N'Metadata nguồn/đích không khớp: shadowing.content_classifications.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [shadowing].[content_classifications] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'content_learning_goals'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.content_learning_goals'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.content_learning_goals')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'content_learning_goals')
 THROW 51195,N'Metadata nguồn/đích không khớp: shadowing.content_learning_goals.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [shadowing].[content_learning_goals] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'learning_goals'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.learning_goals'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.learning_goals')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'learning_goals')
 THROW 51195,N'Metadata nguồn/đích không khớp: shadowing.learning_goals.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [shadowing].[learning_goals] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'module_topic_audit'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.module_topic_audit'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.module_topic_audit')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'module_topic_audit')
 THROW 51195,N'Metadata nguồn/đích không khớp: shadowing.module_topic_audit.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [shadowing].[module_topic_audit] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'module_topics'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.module_topics'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.module_topics')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'module_topics')
 THROW 51195,N'Metadata nguồn/đích không khớp: shadowing.module_topics.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [shadowing].[module_topics] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'personal_media'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.personal_media'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.personal_media')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'personal_media')
 THROW 51195,N'Metadata nguồn/đích không khớp: shadowing.personal_media.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [shadowing].[personal_media] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'personal_media_attempts'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.personal_media_attempts'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.personal_media_attempts')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'personal_media_attempts')
 THROW 51195,N'Metadata nguồn/đích không khớp: shadowing.personal_media_attempts.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [shadowing].[personal_media_attempts] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'personal_media_operations'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.personal_media_operations'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.personal_media_operations')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'personal_media_operations')
 THROW 51195,N'Metadata nguồn/đích không khớp: shadowing.personal_media_operations.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [shadowing].[personal_media_operations] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'personal_media_progress'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.personal_media_progress'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.personal_media_progress')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'personal_media_progress')
 THROW 51195,N'Metadata nguồn/đích không khớp: shadowing.personal_media_progress.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [shadowing].[personal_media_progress] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'personal_media_tickets'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.personal_media_tickets'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.personal_media_tickets')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'personal_media_tickets')
 THROW 51195,N'Metadata nguồn/đích không khớp: shadowing.personal_media_tickets.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [shadowing].[personal_media_tickets] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'personal_media_usage'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.personal_media_usage'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.personal_media_usage')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'personal_media_usage')
 THROW 51195,N'Metadata nguồn/đích không khớp: shadowing.personal_media_usage.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [shadowing].[personal_media_usage] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'personal_media_versions'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.personal_media_versions'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.personal_media_versions')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'personal_media_versions')
 THROW 51195,N'Metadata nguồn/đích không khớp: shadowing.personal_media_versions.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [shadowing].[personal_media_versions] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'shadowing_attempts'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.shadowing_attempts'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.shadowing_attempts')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'shadowing_attempts')
 THROW 51195,N'Metadata nguồn/đích không khớp: shadowing.shadowing_attempts.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [shadowing].[shadowing_attempts] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'shadowing_catalog_audit'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.shadowing_catalog_audit'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.shadowing_catalog_audit')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'shadowing_catalog_audit')
 THROW 51195,N'Metadata nguồn/đích không khớp: shadowing.shadowing_catalog_audit.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [shadowing].[shadowing_catalog_audit] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'shadowing_lessons'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.shadowing_lessons'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.shadowing_lessons')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'shadowing_lessons')
 THROW 51195,N'Metadata nguồn/đích không khớp: shadowing.shadowing_lessons.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [shadowing].[shadowing_lessons] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'shadowing_runtime_settings'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.shadowing_runtime_settings'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.shadowing_runtime_settings')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'shadowing_runtime_settings')
 THROW 51195,N'Metadata nguồn/đích không khớp: shadowing.shadowing_runtime_settings.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [shadowing].[shadowing_runtime_settings] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'shadowing_sentences'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.shadowing_sentences'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.shadowing_sentences')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'shadowing_sentences')
 THROW 51195,N'Metadata nguồn/đích không khớp: shadowing.shadowing_sentences.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [shadowing].[shadowing_sentences] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'shadowing_settings_audit'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.shadowing_settings_audit'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'shadowing.shadowing_settings_audit')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_shadowing].sys.columns c JOIN [tnenglish_shadowing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_shadowing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'shadowing_settings_audit')
 THROW 51195,N'Metadata nguồn/đích không khớp: shadowing.shadowing_settings_audit.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [shadowing].[shadowing_settings_audit] NOCHECK CONSTRAINT ALL;
GO
-- Copy toàn bộ dòng tnenglish_dictation.dbo.audio_quality_reviews, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'dictation.audio_quality_reviews')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [dictation].[audio_quality_reviews] ON;
INSERT [dictation].[audio_quality_reviews]([id],[lesson_id],[report_token],[reviewer],[note],[reviewed_at],[revoked_at],[report_json]) SELECT [id],[lesson_id],[report_token],[reviewer],[note],[reviewed_at],[revoked_at],[report_json] FROM [tnenglish_dictation].[dbo].[audio_quality_reviews] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [dictation].[audio_quality_reviews] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.audio_quality_reviews'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.audio_quality_reviews'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [dictation].[audio_quality_reviews]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''dictation.audio_quality_reviews'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [dictation].[audio_quality_reviews])<>(SELECT COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[audio_quality_reviews])
 OR EXISTS(SELECT [id],[lesson_id],[report_token],[reviewer],[note],[reviewed_at],[revoked_at],[report_json] FROM [dictation].[audio_quality_reviews] EXCEPT SELECT [id],[lesson_id],[report_token],[reviewer],[note],[reviewed_at],[revoked_at],[report_json] FROM [tnenglish_dictation].[dbo].[audio_quality_reviews])
 OR EXISTS(SELECT [id],[lesson_id],[report_token],[reviewer],[note],[reviewed_at],[revoked_at],[report_json] FROM [tnenglish_dictation].[dbo].[audio_quality_reviews] EXCEPT SELECT [id],[lesson_id],[report_token],[reviewer],[note],[reviewed_at],[revoked_at],[report_json] FROM [dictation].[audio_quality_reviews])
 THROW 51195,N'Dữ liệu copy không khớp: dictation.audio_quality_reviews.',1;
GO
-- Copy toàn bộ dòng tnenglish_dictation.dbo.cefr_levels, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'dictation.cefr_levels')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [dictation].[cefr_levels] ON;
INSERT [dictation].[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) SELECT [code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url] FROM [tnenglish_dictation].[dbo].[cefr_levels] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [dictation].[cefr_levels] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.cefr_levels'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.cefr_levels'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [dictation].[cefr_levels]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''dictation.cefr_levels'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [dictation].[cefr_levels])<>(SELECT COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[cefr_levels])
 OR EXISTS(SELECT [code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url] FROM [dictation].[cefr_levels] EXCEPT SELECT [code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url] FROM [tnenglish_dictation].[dbo].[cefr_levels])
 OR EXISTS(SELECT [code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url] FROM [tnenglish_dictation].[dbo].[cefr_levels] EXCEPT SELECT [code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url] FROM [dictation].[cefr_levels])
 THROW 51195,N'Dữ liệu copy không khớp: dictation.cefr_levels.',1;
GO
-- Copy toàn bộ dòng tnenglish_dictation.dbo.content_classification_audit, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'dictation.content_classification_audit')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [dictation].[content_classification_audit] ON;
INSERT [dictation].[content_classification_audit]([id],[content_kind],[content_id],[actor],[goal_codes],[classification_version],[created_at]) SELECT [id],[content_kind],[content_id],[actor],[goal_codes],[classification_version],[created_at] FROM [tnenglish_dictation].[dbo].[content_classification_audit] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [dictation].[content_classification_audit] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.content_classification_audit'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.content_classification_audit'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [dictation].[content_classification_audit]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''dictation.content_classification_audit'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [dictation].[content_classification_audit])<>(SELECT COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[content_classification_audit])
 OR EXISTS(SELECT [id],[content_kind],[content_id],[actor],[goal_codes],[classification_version],[created_at] FROM [dictation].[content_classification_audit] EXCEPT SELECT [id],[content_kind],[content_id],[actor],[goal_codes],[classification_version],[created_at] FROM [tnenglish_dictation].[dbo].[content_classification_audit])
 OR EXISTS(SELECT [id],[content_kind],[content_id],[actor],[goal_codes],[classification_version],[created_at] FROM [tnenglish_dictation].[dbo].[content_classification_audit] EXCEPT SELECT [id],[content_kind],[content_id],[actor],[goal_codes],[classification_version],[created_at] FROM [dictation].[content_classification_audit])
 THROW 51195,N'Dữ liệu copy không khớp: dictation.content_classification_audit.',1;
GO
-- Copy toàn bộ dòng tnenglish_dictation.dbo.content_classifications, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'dictation.content_classifications')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [dictation].[content_classifications] ON;
INSERT [dictation].[content_classifications]([content_kind],[content_id],[level_basis],[evidence],[reviewed_level],[classification_version]) SELECT [content_kind],[content_id],[level_basis],[evidence],[reviewed_level],[classification_version] FROM [tnenglish_dictation].[dbo].[content_classifications] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [dictation].[content_classifications] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.content_classifications'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.content_classifications'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [dictation].[content_classifications]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''dictation.content_classifications'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [dictation].[content_classifications])<>(SELECT COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[content_classifications])
 OR EXISTS(SELECT [content_kind],[content_id],[level_basis],[evidence],[reviewed_level],[classification_version] FROM [dictation].[content_classifications] EXCEPT SELECT [content_kind],[content_id],[level_basis],[evidence],[reviewed_level],[classification_version] FROM [tnenglish_dictation].[dbo].[content_classifications])
 OR EXISTS(SELECT [content_kind],[content_id],[level_basis],[evidence],[reviewed_level],[classification_version] FROM [tnenglish_dictation].[dbo].[content_classifications] EXCEPT SELECT [content_kind],[content_id],[level_basis],[evidence],[reviewed_level],[classification_version] FROM [dictation].[content_classifications])
 THROW 51195,N'Dữ liệu copy không khớp: dictation.content_classifications.',1;
GO
-- Copy toàn bộ dòng tnenglish_dictation.dbo.content_learning_goals, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'dictation.content_learning_goals')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [dictation].[content_learning_goals] ON;
INSERT [dictation].[content_learning_goals]([content_kind],[content_id],[goal_code]) SELECT [content_kind],[content_id],[goal_code] FROM [tnenglish_dictation].[dbo].[content_learning_goals] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [dictation].[content_learning_goals] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.content_learning_goals'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.content_learning_goals'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [dictation].[content_learning_goals]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''dictation.content_learning_goals'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [dictation].[content_learning_goals])<>(SELECT COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[content_learning_goals])
 OR EXISTS(SELECT [content_kind],[content_id],[goal_code] FROM [dictation].[content_learning_goals] EXCEPT SELECT [content_kind],[content_id],[goal_code] FROM [tnenglish_dictation].[dbo].[content_learning_goals])
 OR EXISTS(SELECT [content_kind],[content_id],[goal_code] FROM [tnenglish_dictation].[dbo].[content_learning_goals] EXCEPT SELECT [content_kind],[content_id],[goal_code] FROM [dictation].[content_learning_goals])
 THROW 51195,N'Dữ liệu copy không khớp: dictation.content_learning_goals.',1;
GO
-- Copy toàn bộ dòng tnenglish_dictation.dbo.dictation_lesson_topics, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'dictation.dictation_lesson_topics')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [dictation].[dictation_lesson_topics] ON;
INSERT [dictation].[dictation_lesson_topics]([lesson_id],[topic_id],[version]) SELECT [lesson_id],[topic_id],[version] FROM [tnenglish_dictation].[dbo].[dictation_lesson_topics] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [dictation].[dictation_lesson_topics] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.dictation_lesson_topics'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.dictation_lesson_topics'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [dictation].[dictation_lesson_topics]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''dictation.dictation_lesson_topics'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [dictation].[dictation_lesson_topics])<>(SELECT COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[dictation_lesson_topics])
 OR EXISTS(SELECT [lesson_id],[topic_id],[version] FROM [dictation].[dictation_lesson_topics] EXCEPT SELECT [lesson_id],[topic_id],[version] FROM [tnenglish_dictation].[dbo].[dictation_lesson_topics])
 OR EXISTS(SELECT [lesson_id],[topic_id],[version] FROM [tnenglish_dictation].[dbo].[dictation_lesson_topics] EXCEPT SELECT [lesson_id],[topic_id],[version] FROM [dictation].[dictation_lesson_topics])
 THROW 51195,N'Dữ liệu copy không khớp: dictation.dictation_lesson_topics.',1;
GO
-- Copy toàn bộ dòng tnenglish_dictation.dbo.dictation_lessons, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'dictation.dictation_lessons')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [dictation].[dictation_lessons] ON;
INSERT [dictation].[dictation_lessons]([id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[category_id],[created_by],[created_at],[updated_at],[audio_quality_report]) SELECT [id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[category_id],[created_by],[created_at],[updated_at],[audio_quality_report] FROM [tnenglish_dictation].[dbo].[dictation_lessons] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [dictation].[dictation_lessons] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.dictation_lessons'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.dictation_lessons'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [dictation].[dictation_lessons]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''dictation.dictation_lessons'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [dictation].[dictation_lessons])<>(SELECT COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[dictation_lessons])
 OR EXISTS(SELECT [id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[category_id],[created_by],[created_at],[updated_at],[audio_quality_report] FROM [dictation].[dictation_lessons] EXCEPT SELECT [id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[category_id],[created_by],[created_at],[updated_at],[audio_quality_report] FROM [tnenglish_dictation].[dbo].[dictation_lessons])
 OR EXISTS(SELECT [id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[category_id],[created_by],[created_at],[updated_at],[audio_quality_report] FROM [tnenglish_dictation].[dbo].[dictation_lessons] EXCEPT SELECT [id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[category_id],[created_by],[created_at],[updated_at],[audio_quality_report] FROM [dictation].[dictation_lessons])
 THROW 51195,N'Dữ liệu copy không khớp: dictation.dictation_lessons.',1;
GO
-- Copy toàn bộ dòng tnenglish_dictation.dbo.dictation_results, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'dictation.dictation_results')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [dictation].[dictation_results] ON;
INSERT [dictation].[dictation_results]([id],[user_id],[sentence_id],[user_answer],[accuracy],[assisted],[completed_at]) SELECT [id],[user_id],[sentence_id],[user_answer],[accuracy],[assisted],[completed_at] FROM [tnenglish_dictation].[dbo].[dictation_results] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [dictation].[dictation_results] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.dictation_results'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.dictation_results'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [dictation].[dictation_results]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''dictation.dictation_results'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [dictation].[dictation_results])<>(SELECT COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[dictation_results])
 OR EXISTS(SELECT [id],[user_id],[sentence_id],[user_answer],[accuracy],[assisted],[completed_at] FROM [dictation].[dictation_results] EXCEPT SELECT [id],[user_id],[sentence_id],[user_answer],[accuracy],[assisted],[completed_at] FROM [tnenglish_dictation].[dbo].[dictation_results])
 OR EXISTS(SELECT [id],[user_id],[sentence_id],[user_answer],[accuracy],[assisted],[completed_at] FROM [tnenglish_dictation].[dbo].[dictation_results] EXCEPT SELECT [id],[user_id],[sentence_id],[user_answer],[accuracy],[assisted],[completed_at] FROM [dictation].[dictation_results])
 THROW 51195,N'Dữ liệu copy không khớp: dictation.dictation_results.',1;
GO
-- Copy toàn bộ dòng tnenglish_dictation.dbo.dictation_runtime_settings, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'dictation.dictation_runtime_settings')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [dictation].[dictation_runtime_settings] ON;
INSERT [dictation].[dictation_runtime_settings]([id],[stt_base_url],[stt_model],[stt_api_key],[forced_alignment_enabled],[ytdlp_cookies_file],[ytdlp_cookies_from_browser],[ytdlp_proxy],[ytdlp_pot_provider_url],[ytdlp_player_clients],[ytdlp_force_ipv4],[ytdlp_sleep_requests],[updated_by],[updated_at],[row_version]) SELECT [id],[stt_base_url],[stt_model],[stt_api_key],[forced_alignment_enabled],[ytdlp_cookies_file],[ytdlp_cookies_from_browser],[ytdlp_proxy],[ytdlp_pot_provider_url],[ytdlp_player_clients],[ytdlp_force_ipv4],[ytdlp_sleep_requests],[updated_by],[updated_at],[row_version] FROM [tnenglish_dictation].[dbo].[dictation_runtime_settings] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [dictation].[dictation_runtime_settings] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.dictation_runtime_settings'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.dictation_runtime_settings'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [dictation].[dictation_runtime_settings]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''dictation.dictation_runtime_settings'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [dictation].[dictation_runtime_settings])<>(SELECT COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[dictation_runtime_settings])
 OR EXISTS(SELECT [id],[stt_base_url],[stt_model],[stt_api_key],[forced_alignment_enabled],[ytdlp_cookies_file],[ytdlp_cookies_from_browser],[ytdlp_proxy],[ytdlp_pot_provider_url],[ytdlp_player_clients],[ytdlp_force_ipv4],[ytdlp_sleep_requests],[updated_by],[updated_at],[row_version] FROM [dictation].[dictation_runtime_settings] EXCEPT SELECT [id],[stt_base_url],[stt_model],[stt_api_key],[forced_alignment_enabled],[ytdlp_cookies_file],[ytdlp_cookies_from_browser],[ytdlp_proxy],[ytdlp_pot_provider_url],[ytdlp_player_clients],[ytdlp_force_ipv4],[ytdlp_sleep_requests],[updated_by],[updated_at],[row_version] FROM [tnenglish_dictation].[dbo].[dictation_runtime_settings])
 OR EXISTS(SELECT [id],[stt_base_url],[stt_model],[stt_api_key],[forced_alignment_enabled],[ytdlp_cookies_file],[ytdlp_cookies_from_browser],[ytdlp_proxy],[ytdlp_pot_provider_url],[ytdlp_player_clients],[ytdlp_force_ipv4],[ytdlp_sleep_requests],[updated_by],[updated_at],[row_version] FROM [tnenglish_dictation].[dbo].[dictation_runtime_settings] EXCEPT SELECT [id],[stt_base_url],[stt_model],[stt_api_key],[forced_alignment_enabled],[ytdlp_cookies_file],[ytdlp_cookies_from_browser],[ytdlp_proxy],[ytdlp_pot_provider_url],[ytdlp_player_clients],[ytdlp_force_ipv4],[ytdlp_sleep_requests],[updated_by],[updated_at],[row_version] FROM [dictation].[dictation_runtime_settings])
 THROW 51195,N'Dữ liệu copy không khớp: dictation.dictation_runtime_settings.',1;
GO
-- Copy toàn bộ dòng tnenglish_dictation.dbo.dictation_sentences, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'dictation.dictation_sentences')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [dictation].[dictation_sentences] ON;
INSERT [dictation].[dictation_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at]) SELECT [id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at] FROM [tnenglish_dictation].[dbo].[dictation_sentences] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [dictation].[dictation_sentences] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.dictation_sentences'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.dictation_sentences'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [dictation].[dictation_sentences]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''dictation.dictation_sentences'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [dictation].[dictation_sentences])<>(SELECT COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[dictation_sentences])
 OR EXISTS(SELECT [id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at] FROM [dictation].[dictation_sentences] EXCEPT SELECT [id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at] FROM [tnenglish_dictation].[dbo].[dictation_sentences])
 OR EXISTS(SELECT [id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at] FROM [tnenglish_dictation].[dbo].[dictation_sentences] EXCEPT SELECT [id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[created_at] FROM [dictation].[dictation_sentences])
 THROW 51195,N'Dữ liệu copy không khớp: dictation.dictation_sentences.',1;
GO
-- Copy toàn bộ dòng tnenglish_dictation.dbo.dictation_settings_audit, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'dictation.dictation_settings_audit')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [dictation].[dictation_settings_audit] ON;
INSERT [dictation].[dictation_settings_audit]([id],[actor_id],[action],[detail],[created_at]) SELECT [id],[actor_id],[action],[detail],[created_at] FROM [tnenglish_dictation].[dbo].[dictation_settings_audit] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [dictation].[dictation_settings_audit] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.dictation_settings_audit'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.dictation_settings_audit'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [dictation].[dictation_settings_audit]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''dictation.dictation_settings_audit'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [dictation].[dictation_settings_audit])<>(SELECT COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[dictation_settings_audit])
 OR EXISTS(SELECT [id],[actor_id],[action],[detail],[created_at] FROM [dictation].[dictation_settings_audit] EXCEPT SELECT [id],[actor_id],[action],[detail],[created_at] FROM [tnenglish_dictation].[dbo].[dictation_settings_audit])
 OR EXISTS(SELECT [id],[actor_id],[action],[detail],[created_at] FROM [tnenglish_dictation].[dbo].[dictation_settings_audit] EXCEPT SELECT [id],[actor_id],[action],[detail],[created_at] FROM [dictation].[dictation_settings_audit])
 THROW 51195,N'Dữ liệu copy không khớp: dictation.dictation_settings_audit.',1;
GO
-- Copy toàn bộ dòng tnenglish_dictation.dbo.learning_goals, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'dictation.learning_goals')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [dictation].[learning_goals] ON;
INSERT [dictation].[learning_goals]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en]) SELECT [code],[sort_order],[name_vi],[name_en],[description_vi],[description_en] FROM [tnenglish_dictation].[dbo].[learning_goals] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [dictation].[learning_goals] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.learning_goals'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.learning_goals'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [dictation].[learning_goals]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''dictation.learning_goals'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [dictation].[learning_goals])<>(SELECT COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[learning_goals])
 OR EXISTS(SELECT [code],[sort_order],[name_vi],[name_en],[description_vi],[description_en] FROM [dictation].[learning_goals] EXCEPT SELECT [code],[sort_order],[name_vi],[name_en],[description_vi],[description_en] FROM [tnenglish_dictation].[dbo].[learning_goals])
 OR EXISTS(SELECT [code],[sort_order],[name_vi],[name_en],[description_vi],[description_en] FROM [tnenglish_dictation].[dbo].[learning_goals] EXCEPT SELECT [code],[sort_order],[name_vi],[name_en],[description_vi],[description_en] FROM [dictation].[learning_goals])
 THROW 51195,N'Dữ liệu copy không khớp: dictation.learning_goals.',1;
GO
-- Copy toàn bộ dòng tnenglish_dictation.dbo.module_topic_audit, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'dictation.module_topic_audit')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [dictation].[module_topic_audit] ON;
INSERT [dictation].[module_topic_audit]([id],[topic_id],[actor],[action],[topic_version],[created_at]) SELECT [id],[topic_id],[actor],[action],[topic_version],[created_at] FROM [tnenglish_dictation].[dbo].[module_topic_audit] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [dictation].[module_topic_audit] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.module_topic_audit'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.module_topic_audit'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [dictation].[module_topic_audit]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''dictation.module_topic_audit'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [dictation].[module_topic_audit])<>(SELECT COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[module_topic_audit])
 OR EXISTS(SELECT [id],[topic_id],[actor],[action],[topic_version],[created_at] FROM [dictation].[module_topic_audit] EXCEPT SELECT [id],[topic_id],[actor],[action],[topic_version],[created_at] FROM [tnenglish_dictation].[dbo].[module_topic_audit])
 OR EXISTS(SELECT [id],[topic_id],[actor],[action],[topic_version],[created_at] FROM [tnenglish_dictation].[dbo].[module_topic_audit] EXCEPT SELECT [id],[topic_id],[actor],[action],[topic_version],[created_at] FROM [dictation].[module_topic_audit])
 THROW 51195,N'Dữ liệu copy không khớp: dictation.module_topic_audit.',1;
GO
-- Copy toàn bộ dòng tnenglish_dictation.dbo.module_topics, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'dictation.module_topics')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [dictation].[module_topics] ON;
INSERT [dictation].[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at] FROM [tnenglish_dictation].[dbo].[module_topics] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [dictation].[module_topics] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.module_topics'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.module_topics'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [dictation].[module_topics]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''dictation.module_topics'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [dictation].[module_topics])<>(SELECT COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[module_topics])
 OR EXISTS(SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at] FROM [dictation].[module_topics] EXCEPT SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at] FROM [tnenglish_dictation].[dbo].[module_topics])
 OR EXISTS(SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at] FROM [tnenglish_dictation].[dbo].[module_topics] EXCEPT SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at] FROM [dictation].[module_topics])
 THROW 51195,N'Dữ liệu copy không khớp: dictation.module_topics.',1;
GO
-- Copy toàn bộ dòng tnenglish_dictation.dbo.practice_content_links, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'dictation.practice_content_links')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [dictation].[practice_content_links] ON;
INSERT [dictation].[practice_content_links]([module],[lesson_id],[version_id],[linked_at]) SELECT [module],[lesson_id],[version_id],[linked_at] FROM [tnenglish_dictation].[dbo].[practice_content_links] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [dictation].[practice_content_links] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.practice_content_links'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.practice_content_links'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [dictation].[practice_content_links]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''dictation.practice_content_links'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [dictation].[practice_content_links])<>(SELECT COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[practice_content_links])
 OR EXISTS(SELECT [module],[lesson_id],[version_id],[linked_at] FROM [dictation].[practice_content_links] EXCEPT SELECT [module],[lesson_id],[version_id],[linked_at] FROM [tnenglish_dictation].[dbo].[practice_content_links])
 OR EXISTS(SELECT [module],[lesson_id],[version_id],[linked_at] FROM [tnenglish_dictation].[dbo].[practice_content_links] EXCEPT SELECT [module],[lesson_id],[version_id],[linked_at] FROM [dictation].[practice_content_links])
 THROW 51195,N'Dữ liệu copy không khớp: dictation.practice_content_links.',1;
GO
-- Copy toàn bộ dòng tnenglish_dictation.dbo.practice_content_mutex, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'dictation.practice_content_mutex')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [dictation].[practice_content_mutex] ON;
INSERT [dictation].[practice_content_mutex]([id]) SELECT [id] FROM [tnenglish_dictation].[dbo].[practice_content_mutex] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [dictation].[practice_content_mutex] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.practice_content_mutex'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.practice_content_mutex'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [dictation].[practice_content_mutex]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''dictation.practice_content_mutex'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [dictation].[practice_content_mutex])<>(SELECT COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[practice_content_mutex])
 OR EXISTS(SELECT [id] FROM [dictation].[practice_content_mutex] EXCEPT SELECT [id] FROM [tnenglish_dictation].[dbo].[practice_content_mutex])
 OR EXISTS(SELECT [id] FROM [tnenglish_dictation].[dbo].[practice_content_mutex] EXCEPT SELECT [id] FROM [dictation].[practice_content_mutex])
 THROW 51195,N'Dữ liệu copy không khớp: dictation.practice_content_mutex.',1;
GO
-- Copy toàn bộ dòng tnenglish_dictation.dbo.practice_content_versions, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'dictation.practice_content_versions')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [dictation].[practice_content_versions] ON;
INSERT [dictation].[practice_content_versions]([id],[content_id],[version_number],[fingerprint],[audio_sha256],[payload],[origin_module],[origin_lesson_id],[created_by],[created_at]) SELECT [id],[content_id],[version_number],[fingerprint],[audio_sha256],[payload],[origin_module],[origin_lesson_id],[created_by],[created_at] FROM [tnenglish_dictation].[dbo].[practice_content_versions] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [dictation].[practice_content_versions] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.practice_content_versions'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.practice_content_versions'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [dictation].[practice_content_versions]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''dictation.practice_content_versions'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [dictation].[practice_content_versions])<>(SELECT COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[practice_content_versions])
 OR EXISTS(SELECT [id],[content_id],[version_number],[fingerprint],[audio_sha256],[payload],[origin_module],[origin_lesson_id],[created_by],[created_at] FROM [dictation].[practice_content_versions] EXCEPT SELECT [id],[content_id],[version_number],[fingerprint],[audio_sha256],[payload],[origin_module],[origin_lesson_id],[created_by],[created_at] FROM [tnenglish_dictation].[dbo].[practice_content_versions])
 OR EXISTS(SELECT [id],[content_id],[version_number],[fingerprint],[audio_sha256],[payload],[origin_module],[origin_lesson_id],[created_by],[created_at] FROM [tnenglish_dictation].[dbo].[practice_content_versions] EXCEPT SELECT [id],[content_id],[version_number],[fingerprint],[audio_sha256],[payload],[origin_module],[origin_lesson_id],[created_by],[created_at] FROM [dictation].[practice_content_versions])
 THROW 51195,N'Dữ liệu copy không khớp: dictation.practice_content_versions.',1;
GO
-- Copy toàn bộ dòng tnenglish_dictation.dbo.topic_sync_state, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'dictation.topic_sync_state')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [dictation].[topic_sync_state] ON;
INSERT [dictation].[topic_sync_state]([id],[revision],[last_success]) SELECT [id],[revision],[last_success] FROM [tnenglish_dictation].[dbo].[topic_sync_state] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [dictation].[topic_sync_state] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.topic_sync_state'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.topic_sync_state'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [dictation].[topic_sync_state]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''dictation.topic_sync_state'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [dictation].[topic_sync_state])<>(SELECT COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[topic_sync_state])
 OR EXISTS(SELECT [id],[revision],[last_success] FROM [dictation].[topic_sync_state] EXCEPT SELECT [id],[revision],[last_success] FROM [tnenglish_dictation].[dbo].[topic_sync_state])
 OR EXISTS(SELECT [id],[revision],[last_success] FROM [tnenglish_dictation].[dbo].[topic_sync_state] EXCEPT SELECT [id],[revision],[last_success] FROM [dictation].[topic_sync_state])
 THROW 51195,N'Dữ liệu copy không khớp: dictation.topic_sync_state.',1;
GO
-- Copy toàn bộ dòng tnenglish_dictation.dbo.topics, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'dictation.topics')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [dictation].[topics] ON;
INSERT [dictation].[topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version]) SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version] FROM [tnenglish_dictation].[dbo].[topics] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [dictation].[topics] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.topics'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_dictation].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_dictation.dbo.topics'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [dictation].[topics]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''dictation.topics'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [dictation].[topics])<>(SELECT COUNT_BIG(*) FROM [tnenglish_dictation].[dbo].[topics])
 OR EXISTS(SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version] FROM [dictation].[topics] EXCEPT SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version] FROM [tnenglish_dictation].[dbo].[topics])
 OR EXISTS(SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version] FROM [tnenglish_dictation].[dbo].[topics] EXCEPT SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version] FROM [dictation].[topics])
 THROW 51195,N'Dữ liệu copy không khớp: dictation.topics.',1;
GO
-- Copy toàn bộ dòng tnenglish_shadowing.dbo.audio_quality_reviews, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'shadowing.audio_quality_reviews')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [shadowing].[audio_quality_reviews] ON;
INSERT [shadowing].[audio_quality_reviews]([id],[lesson_id],[report_token],[reviewer],[note],[reviewed_at],[revoked_at],[report_json]) SELECT [id],[lesson_id],[report_token],[reviewer],[note],[reviewed_at],[revoked_at],[report_json] FROM [tnenglish_shadowing].[dbo].[audio_quality_reviews] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [shadowing].[audio_quality_reviews] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.audio_quality_reviews'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.audio_quality_reviews'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [shadowing].[audio_quality_reviews]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''shadowing.audio_quality_reviews'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [shadowing].[audio_quality_reviews])<>(SELECT COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[audio_quality_reviews])
 OR EXISTS(SELECT [id],[lesson_id],[report_token],[reviewer],[note],[reviewed_at],[revoked_at],[report_json] FROM [shadowing].[audio_quality_reviews] EXCEPT SELECT [id],[lesson_id],[report_token],[reviewer],[note],[reviewed_at],[revoked_at],[report_json] FROM [tnenglish_shadowing].[dbo].[audio_quality_reviews])
 OR EXISTS(SELECT [id],[lesson_id],[report_token],[reviewer],[note],[reviewed_at],[revoked_at],[report_json] FROM [tnenglish_shadowing].[dbo].[audio_quality_reviews] EXCEPT SELECT [id],[lesson_id],[report_token],[reviewer],[note],[reviewed_at],[revoked_at],[report_json] FROM [shadowing].[audio_quality_reviews])
 THROW 51195,N'Dữ liệu copy không khớp: shadowing.audio_quality_reviews.',1;
GO
-- Copy toàn bộ dòng tnenglish_shadowing.dbo.cefr_levels, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'shadowing.cefr_levels')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [shadowing].[cefr_levels] ON;
INSERT [shadowing].[cefr_levels]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url]) SELECT [code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url] FROM [tnenglish_shadowing].[dbo].[cefr_levels] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [shadowing].[cefr_levels] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.cefr_levels'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.cefr_levels'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [shadowing].[cefr_levels]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''shadowing.cefr_levels'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [shadowing].[cefr_levels])<>(SELECT COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[cefr_levels])
 OR EXISTS(SELECT [code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url] FROM [shadowing].[cefr_levels] EXCEPT SELECT [code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url] FROM [tnenglish_shadowing].[dbo].[cefr_levels])
 OR EXISTS(SELECT [code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url] FROM [tnenglish_shadowing].[dbo].[cefr_levels] EXCEPT SELECT [code],[sort_order],[name_vi],[name_en],[description_vi],[description_en],[reference_url] FROM [shadowing].[cefr_levels])
 THROW 51195,N'Dữ liệu copy không khớp: shadowing.cefr_levels.',1;
GO
-- Copy toàn bộ dòng tnenglish_shadowing.dbo.content_classification_audit, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'shadowing.content_classification_audit')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [shadowing].[content_classification_audit] ON;
INSERT [shadowing].[content_classification_audit]([id],[content_kind],[content_id],[actor],[goal_codes],[classification_version],[created_at]) SELECT [id],[content_kind],[content_id],[actor],[goal_codes],[classification_version],[created_at] FROM [tnenglish_shadowing].[dbo].[content_classification_audit] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [shadowing].[content_classification_audit] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.content_classification_audit'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.content_classification_audit'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [shadowing].[content_classification_audit]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''shadowing.content_classification_audit'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [shadowing].[content_classification_audit])<>(SELECT COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[content_classification_audit])
 OR EXISTS(SELECT [id],[content_kind],[content_id],[actor],[goal_codes],[classification_version],[created_at] FROM [shadowing].[content_classification_audit] EXCEPT SELECT [id],[content_kind],[content_id],[actor],[goal_codes],[classification_version],[created_at] FROM [tnenglish_shadowing].[dbo].[content_classification_audit])
 OR EXISTS(SELECT [id],[content_kind],[content_id],[actor],[goal_codes],[classification_version],[created_at] FROM [tnenglish_shadowing].[dbo].[content_classification_audit] EXCEPT SELECT [id],[content_kind],[content_id],[actor],[goal_codes],[classification_version],[created_at] FROM [shadowing].[content_classification_audit])
 THROW 51195,N'Dữ liệu copy không khớp: shadowing.content_classification_audit.',1;
GO
-- Copy toàn bộ dòng tnenglish_shadowing.dbo.content_classifications, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'shadowing.content_classifications')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [shadowing].[content_classifications] ON;
INSERT [shadowing].[content_classifications]([content_kind],[content_id],[level_basis],[evidence],[reviewed_level],[classification_version]) SELECT [content_kind],[content_id],[level_basis],[evidence],[reviewed_level],[classification_version] FROM [tnenglish_shadowing].[dbo].[content_classifications] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [shadowing].[content_classifications] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.content_classifications'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.content_classifications'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [shadowing].[content_classifications]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''shadowing.content_classifications'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [shadowing].[content_classifications])<>(SELECT COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[content_classifications])
 OR EXISTS(SELECT [content_kind],[content_id],[level_basis],[evidence],[reviewed_level],[classification_version] FROM [shadowing].[content_classifications] EXCEPT SELECT [content_kind],[content_id],[level_basis],[evidence],[reviewed_level],[classification_version] FROM [tnenglish_shadowing].[dbo].[content_classifications])
 OR EXISTS(SELECT [content_kind],[content_id],[level_basis],[evidence],[reviewed_level],[classification_version] FROM [tnenglish_shadowing].[dbo].[content_classifications] EXCEPT SELECT [content_kind],[content_id],[level_basis],[evidence],[reviewed_level],[classification_version] FROM [shadowing].[content_classifications])
 THROW 51195,N'Dữ liệu copy không khớp: shadowing.content_classifications.',1;
GO
-- Copy toàn bộ dòng tnenglish_shadowing.dbo.content_learning_goals, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'shadowing.content_learning_goals')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [shadowing].[content_learning_goals] ON;
INSERT [shadowing].[content_learning_goals]([content_kind],[content_id],[goal_code]) SELECT [content_kind],[content_id],[goal_code] FROM [tnenglish_shadowing].[dbo].[content_learning_goals] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [shadowing].[content_learning_goals] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.content_learning_goals'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.content_learning_goals'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [shadowing].[content_learning_goals]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''shadowing.content_learning_goals'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [shadowing].[content_learning_goals])<>(SELECT COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[content_learning_goals])
 OR EXISTS(SELECT [content_kind],[content_id],[goal_code] FROM [shadowing].[content_learning_goals] EXCEPT SELECT [content_kind],[content_id],[goal_code] FROM [tnenglish_shadowing].[dbo].[content_learning_goals])
 OR EXISTS(SELECT [content_kind],[content_id],[goal_code] FROM [tnenglish_shadowing].[dbo].[content_learning_goals] EXCEPT SELECT [content_kind],[content_id],[goal_code] FROM [shadowing].[content_learning_goals])
 THROW 51195,N'Dữ liệu copy không khớp: shadowing.content_learning_goals.',1;
GO
-- Copy toàn bộ dòng tnenglish_shadowing.dbo.learning_goals, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'shadowing.learning_goals')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [shadowing].[learning_goals] ON;
INSERT [shadowing].[learning_goals]([code],[sort_order],[name_vi],[name_en],[description_vi],[description_en]) SELECT [code],[sort_order],[name_vi],[name_en],[description_vi],[description_en] FROM [tnenglish_shadowing].[dbo].[learning_goals] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [shadowing].[learning_goals] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.learning_goals'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.learning_goals'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [shadowing].[learning_goals]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''shadowing.learning_goals'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [shadowing].[learning_goals])<>(SELECT COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[learning_goals])
 OR EXISTS(SELECT [code],[sort_order],[name_vi],[name_en],[description_vi],[description_en] FROM [shadowing].[learning_goals] EXCEPT SELECT [code],[sort_order],[name_vi],[name_en],[description_vi],[description_en] FROM [tnenglish_shadowing].[dbo].[learning_goals])
 OR EXISTS(SELECT [code],[sort_order],[name_vi],[name_en],[description_vi],[description_en] FROM [tnenglish_shadowing].[dbo].[learning_goals] EXCEPT SELECT [code],[sort_order],[name_vi],[name_en],[description_vi],[description_en] FROM [shadowing].[learning_goals])
 THROW 51195,N'Dữ liệu copy không khớp: shadowing.learning_goals.',1;
GO
-- Copy toàn bộ dòng tnenglish_shadowing.dbo.module_topic_audit, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'shadowing.module_topic_audit')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [shadowing].[module_topic_audit] ON;
INSERT [shadowing].[module_topic_audit]([id],[topic_id],[actor],[action],[topic_version],[created_at]) SELECT [id],[topic_id],[actor],[action],[topic_version],[created_at] FROM [tnenglish_shadowing].[dbo].[module_topic_audit] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [shadowing].[module_topic_audit] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.module_topic_audit'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.module_topic_audit'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [shadowing].[module_topic_audit]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''shadowing.module_topic_audit'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [shadowing].[module_topic_audit])<>(SELECT COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[module_topic_audit])
 OR EXISTS(SELECT [id],[topic_id],[actor],[action],[topic_version],[created_at] FROM [shadowing].[module_topic_audit] EXCEPT SELECT [id],[topic_id],[actor],[action],[topic_version],[created_at] FROM [tnenglish_shadowing].[dbo].[module_topic_audit])
 OR EXISTS(SELECT [id],[topic_id],[actor],[action],[topic_version],[created_at] FROM [tnenglish_shadowing].[dbo].[module_topic_audit] EXCEPT SELECT [id],[topic_id],[actor],[action],[topic_version],[created_at] FROM [shadowing].[module_topic_audit])
 THROW 51195,N'Dữ liệu copy không khớp: shadowing.module_topic_audit.',1;
GO
-- Copy toàn bộ dòng tnenglish_shadowing.dbo.module_topics, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'shadowing.module_topics')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [shadowing].[module_topics] ON;
INSERT [shadowing].[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at]) SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at] FROM [tnenglish_shadowing].[dbo].[module_topics] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [shadowing].[module_topics] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.module_topics'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.module_topics'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [shadowing].[module_topics]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''shadowing.module_topics'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [shadowing].[module_topics])<>(SELECT COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[module_topics])
 OR EXISTS(SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at] FROM [shadowing].[module_topics] EXCEPT SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at] FROM [tnenglish_shadowing].[dbo].[module_topics])
 OR EXISTS(SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at] FROM [tnenglish_shadowing].[dbo].[module_topics] EXCEPT SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version],[created_at] FROM [shadowing].[module_topics])
 THROW 51195,N'Dữ liệu copy không khớp: shadowing.module_topics.',1;
GO
-- Copy toàn bộ dòng tnenglish_shadowing.dbo.personal_media, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'shadowing.personal_media')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [shadowing].[personal_media] ON;
INSERT [shadowing].[personal_media]([id],[user_id],[title],[source_kind],[youtube_id],[state],[source_name],[source_type],[source_bytes],[storage_bytes],[duration_seconds],[version],[revision],[error_code],[lease_token],[lease_until],[created_at],[updated_at],[cover_name],[cover_auto_attempted]) SELECT [id],[user_id],[title],[source_kind],[youtube_id],[state],[source_name],[source_type],[source_bytes],[storage_bytes],[duration_seconds],[version],[revision],[error_code],[lease_token],[lease_until],[created_at],[updated_at],[cover_name],[cover_auto_attempted] FROM [tnenglish_shadowing].[dbo].[personal_media] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [shadowing].[personal_media] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.personal_media'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.personal_media'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [shadowing].[personal_media]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''shadowing.personal_media'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [shadowing].[personal_media])<>(SELECT COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[personal_media])
 OR EXISTS(SELECT [id],[user_id],[title],[source_kind],[youtube_id],[state],[source_name],[source_type],[source_bytes],[storage_bytes],[duration_seconds],[version],[revision],[error_code],[lease_token],[lease_until],[created_at],[updated_at],[cover_name],[cover_auto_attempted] FROM [shadowing].[personal_media] EXCEPT SELECT [id],[user_id],[title],[source_kind],[youtube_id],[state],[source_name],[source_type],[source_bytes],[storage_bytes],[duration_seconds],[version],[revision],[error_code],[lease_token],[lease_until],[created_at],[updated_at],[cover_name],[cover_auto_attempted] FROM [tnenglish_shadowing].[dbo].[personal_media])
 OR EXISTS(SELECT [id],[user_id],[title],[source_kind],[youtube_id],[state],[source_name],[source_type],[source_bytes],[storage_bytes],[duration_seconds],[version],[revision],[error_code],[lease_token],[lease_until],[created_at],[updated_at],[cover_name],[cover_auto_attempted] FROM [tnenglish_shadowing].[dbo].[personal_media] EXCEPT SELECT [id],[user_id],[title],[source_kind],[youtube_id],[state],[source_name],[source_type],[source_bytes],[storage_bytes],[duration_seconds],[version],[revision],[error_code],[lease_token],[lease_until],[created_at],[updated_at],[cover_name],[cover_auto_attempted] FROM [shadowing].[personal_media])
 THROW 51195,N'Dữ liệu copy không khớp: shadowing.personal_media.',1;
GO
-- Copy toàn bộ dòng tnenglish_shadowing.dbo.personal_media_attempts, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'shadowing.personal_media_attempts')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [shadowing].[personal_media_attempts] ON;
INSERT [shadowing].[personal_media_attempts]([id],[media_id],[user_id],[version],[sentence_index],[mode],[state],[answer],[scorer],[audio_name],[result_json],[created_at],[updated_at]) SELECT [id],[media_id],[user_id],[version],[sentence_index],[mode],[state],[answer],[scorer],[audio_name],[result_json],[created_at],[updated_at] FROM [tnenglish_shadowing].[dbo].[personal_media_attempts] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [shadowing].[personal_media_attempts] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.personal_media_attempts'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.personal_media_attempts'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [shadowing].[personal_media_attempts]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''shadowing.personal_media_attempts'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [shadowing].[personal_media_attempts])<>(SELECT COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[personal_media_attempts])
 OR EXISTS(SELECT [id],[media_id],[user_id],[version],[sentence_index],[mode],[state],[answer],[scorer],[audio_name],[result_json],[created_at],[updated_at] FROM [shadowing].[personal_media_attempts] EXCEPT SELECT [id],[media_id],[user_id],[version],[sentence_index],[mode],[state],[answer],[scorer],[audio_name],[result_json],[created_at],[updated_at] FROM [tnenglish_shadowing].[dbo].[personal_media_attempts])
 OR EXISTS(SELECT [id],[media_id],[user_id],[version],[sentence_index],[mode],[state],[answer],[scorer],[audio_name],[result_json],[created_at],[updated_at] FROM [tnenglish_shadowing].[dbo].[personal_media_attempts] EXCEPT SELECT [id],[media_id],[user_id],[version],[sentence_index],[mode],[state],[answer],[scorer],[audio_name],[result_json],[created_at],[updated_at] FROM [shadowing].[personal_media_attempts])
 THROW 51195,N'Dữ liệu copy không khớp: shadowing.personal_media_attempts.',1;
GO
-- Copy toàn bộ dòng tnenglish_shadowing.dbo.personal_media_operations, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'shadowing.personal_media_operations')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [shadowing].[personal_media_operations] ON;
INSERT [shadowing].[personal_media_operations]([user_id],[operation_key],[action],[body_hash],[receipt_json],[created_at],[media_id]) SELECT [user_id],[operation_key],[action],[body_hash],[receipt_json],[created_at],[media_id] FROM [tnenglish_shadowing].[dbo].[personal_media_operations] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [shadowing].[personal_media_operations] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.personal_media_operations'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.personal_media_operations'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [shadowing].[personal_media_operations]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''shadowing.personal_media_operations'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [shadowing].[personal_media_operations])<>(SELECT COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[personal_media_operations])
 OR EXISTS(SELECT [user_id],[operation_key],[action],[body_hash],[receipt_json],[created_at],[media_id] FROM [shadowing].[personal_media_operations] EXCEPT SELECT [user_id],[operation_key],[action],[body_hash],[receipt_json],[created_at],[media_id] FROM [tnenglish_shadowing].[dbo].[personal_media_operations])
 OR EXISTS(SELECT [user_id],[operation_key],[action],[body_hash],[receipt_json],[created_at],[media_id] FROM [tnenglish_shadowing].[dbo].[personal_media_operations] EXCEPT SELECT [user_id],[operation_key],[action],[body_hash],[receipt_json],[created_at],[media_id] FROM [shadowing].[personal_media_operations])
 THROW 51195,N'Dữ liệu copy không khớp: shadowing.personal_media_operations.',1;
GO
-- Copy toàn bộ dòng tnenglish_shadowing.dbo.personal_media_progress, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'shadowing.personal_media_progress')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [shadowing].[personal_media_progress] ON;
INSERT [shadowing].[personal_media_progress]([media_id],[version],[mode],[sentence_index],[completed_json],[updated_at]) SELECT [media_id],[version],[mode],[sentence_index],[completed_json],[updated_at] FROM [tnenglish_shadowing].[dbo].[personal_media_progress] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [shadowing].[personal_media_progress] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.personal_media_progress'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.personal_media_progress'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [shadowing].[personal_media_progress]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''shadowing.personal_media_progress'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [shadowing].[personal_media_progress])<>(SELECT COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[personal_media_progress])
 OR EXISTS(SELECT [media_id],[version],[mode],[sentence_index],[completed_json],[updated_at] FROM [shadowing].[personal_media_progress] EXCEPT SELECT [media_id],[version],[mode],[sentence_index],[completed_json],[updated_at] FROM [tnenglish_shadowing].[dbo].[personal_media_progress])
 OR EXISTS(SELECT [media_id],[version],[mode],[sentence_index],[completed_json],[updated_at] FROM [tnenglish_shadowing].[dbo].[personal_media_progress] EXCEPT SELECT [media_id],[version],[mode],[sentence_index],[completed_json],[updated_at] FROM [shadowing].[personal_media_progress])
 THROW 51195,N'Dữ liệu copy không khớp: shadowing.personal_media_progress.',1;
GO
-- Copy toàn bộ dòng tnenglish_shadowing.dbo.personal_media_tickets, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'shadowing.personal_media_tickets')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [shadowing].[personal_media_tickets] ON;
INSERT [shadowing].[personal_media_tickets]([token_hash],[media_id],[user_id],[asset],[expires_at]) SELECT [token_hash],[media_id],[user_id],[asset],[expires_at] FROM [tnenglish_shadowing].[dbo].[personal_media_tickets] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [shadowing].[personal_media_tickets] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.personal_media_tickets'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.personal_media_tickets'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [shadowing].[personal_media_tickets]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''shadowing.personal_media_tickets'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [shadowing].[personal_media_tickets])<>(SELECT COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[personal_media_tickets])
 OR EXISTS(SELECT [token_hash],[media_id],[user_id],[asset],[expires_at] FROM [shadowing].[personal_media_tickets] EXCEPT SELECT [token_hash],[media_id],[user_id],[asset],[expires_at] FROM [tnenglish_shadowing].[dbo].[personal_media_tickets])
 OR EXISTS(SELECT [token_hash],[media_id],[user_id],[asset],[expires_at] FROM [tnenglish_shadowing].[dbo].[personal_media_tickets] EXCEPT SELECT [token_hash],[media_id],[user_id],[asset],[expires_at] FROM [shadowing].[personal_media_tickets])
 THROW 51195,N'Dữ liệu copy không khớp: shadowing.personal_media_tickets.',1;
GO
-- Copy toàn bộ dòng tnenglish_shadowing.dbo.personal_media_usage, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'shadowing.personal_media_usage')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [shadowing].[personal_media_usage] ON;
INSERT [shadowing].[personal_media_usage]([id],[user_id],[media_id],[month_utc],[seconds],[state],[created_at]) SELECT [id],[user_id],[media_id],[month_utc],[seconds],[state],[created_at] FROM [tnenglish_shadowing].[dbo].[personal_media_usage] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [shadowing].[personal_media_usage] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.personal_media_usage'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.personal_media_usage'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [shadowing].[personal_media_usage]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''shadowing.personal_media_usage'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [shadowing].[personal_media_usage])<>(SELECT COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[personal_media_usage])
 OR EXISTS(SELECT [id],[user_id],[media_id],[month_utc],[seconds],[state],[created_at] FROM [shadowing].[personal_media_usage] EXCEPT SELECT [id],[user_id],[media_id],[month_utc],[seconds],[state],[created_at] FROM [tnenglish_shadowing].[dbo].[personal_media_usage])
 OR EXISTS(SELECT [id],[user_id],[media_id],[month_utc],[seconds],[state],[created_at] FROM [tnenglish_shadowing].[dbo].[personal_media_usage] EXCEPT SELECT [id],[user_id],[media_id],[month_utc],[seconds],[state],[created_at] FROM [shadowing].[personal_media_usage])
 THROW 51195,N'Dữ liệu copy không khớp: shadowing.personal_media_usage.',1;
GO
-- Copy toàn bộ dòng tnenglish_shadowing.dbo.personal_media_versions, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'shadowing.personal_media_versions')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [shadowing].[personal_media_versions] ON;
INSERT [shadowing].[personal_media_versions]([media_id],[version],[sentences_json],[origin],[created_at]) SELECT [media_id],[version],[sentences_json],[origin],[created_at] FROM [tnenglish_shadowing].[dbo].[personal_media_versions] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [shadowing].[personal_media_versions] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.personal_media_versions'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.personal_media_versions'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [shadowing].[personal_media_versions]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''shadowing.personal_media_versions'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [shadowing].[personal_media_versions])<>(SELECT COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[personal_media_versions])
 OR EXISTS(SELECT [media_id],[version],[sentences_json],[origin],[created_at] FROM [shadowing].[personal_media_versions] EXCEPT SELECT [media_id],[version],[sentences_json],[origin],[created_at] FROM [tnenglish_shadowing].[dbo].[personal_media_versions])
 OR EXISTS(SELECT [media_id],[version],[sentences_json],[origin],[created_at] FROM [tnenglish_shadowing].[dbo].[personal_media_versions] EXCEPT SELECT [media_id],[version],[sentences_json],[origin],[created_at] FROM [shadowing].[personal_media_versions])
 THROW 51195,N'Dữ liệu copy không khớp: shadowing.personal_media_versions.',1;
GO
-- Copy toàn bộ dòng tnenglish_shadowing.dbo.shadowing_attempts, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'shadowing.shadowing_attempts')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [shadowing].[shadowing_attempts] ON;
INSERT [shadowing].[shadowing_attempts]([id],[accuracy_score],[audio_url],[completeness_score],[created_at],[duration_ms],[error_message],[fluency_score],[lesson_id],[mime_type],[prosody_score],[scored_at],[scorer],[sentence_id],[status],[transcribed_text],[updated_at],[user_id],[word_details]) SELECT [id],[accuracy_score],[audio_url],[completeness_score],[created_at],[duration_ms],[error_message],[fluency_score],[lesson_id],[mime_type],[prosody_score],[scored_at],[scorer],[sentence_id],[status],[transcribed_text],[updated_at],[user_id],[word_details] FROM [tnenglish_shadowing].[dbo].[shadowing_attempts] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [shadowing].[shadowing_attempts] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_attempts'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_attempts'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [shadowing].[shadowing_attempts]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''shadowing.shadowing_attempts'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [shadowing].[shadowing_attempts])<>(SELECT COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[shadowing_attempts])
 OR EXISTS(SELECT [id],[accuracy_score],[audio_url],[completeness_score],[created_at],[duration_ms],[error_message],[fluency_score],[lesson_id],[mime_type],[prosody_score],[scored_at],[scorer],[sentence_id],[status],[transcribed_text],[updated_at],[user_id],[word_details] FROM [shadowing].[shadowing_attempts] EXCEPT SELECT [id],[accuracy_score],[audio_url],[completeness_score],[created_at],[duration_ms],[error_message],[fluency_score],[lesson_id],[mime_type],[prosody_score],[scored_at],[scorer],[sentence_id],[status],[transcribed_text],[updated_at],[user_id],[word_details] FROM [tnenglish_shadowing].[dbo].[shadowing_attempts])
 OR EXISTS(SELECT [id],[accuracy_score],[audio_url],[completeness_score],[created_at],[duration_ms],[error_message],[fluency_score],[lesson_id],[mime_type],[prosody_score],[scored_at],[scorer],[sentence_id],[status],[transcribed_text],[updated_at],[user_id],[word_details] FROM [tnenglish_shadowing].[dbo].[shadowing_attempts] EXCEPT SELECT [id],[accuracy_score],[audio_url],[completeness_score],[created_at],[duration_ms],[error_message],[fluency_score],[lesson_id],[mime_type],[prosody_score],[scored_at],[scorer],[sentence_id],[status],[transcribed_text],[updated_at],[user_id],[word_details] FROM [shadowing].[shadowing_attempts])
 THROW 51195,N'Dữ liệu copy không khớp: shadowing.shadowing_attempts.',1;
GO
-- Copy toàn bộ dòng tnenglish_shadowing.dbo.shadowing_catalog_audit, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'shadowing.shadowing_catalog_audit')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [shadowing].[shadowing_catalog_audit] ON;
INSERT [shadowing].[shadowing_catalog_audit]([id],[lesson_id],[actor],[action],[content_version],[created_at]) SELECT [id],[lesson_id],[actor],[action],[content_version],[created_at] FROM [tnenglish_shadowing].[dbo].[shadowing_catalog_audit] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [shadowing].[shadowing_catalog_audit] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_catalog_audit'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_catalog_audit'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [shadowing].[shadowing_catalog_audit]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''shadowing.shadowing_catalog_audit'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [shadowing].[shadowing_catalog_audit])<>(SELECT COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[shadowing_catalog_audit])
 OR EXISTS(SELECT [id],[lesson_id],[actor],[action],[content_version],[created_at] FROM [shadowing].[shadowing_catalog_audit] EXCEPT SELECT [id],[lesson_id],[actor],[action],[content_version],[created_at] FROM [tnenglish_shadowing].[dbo].[shadowing_catalog_audit])
 OR EXISTS(SELECT [id],[lesson_id],[actor],[action],[content_version],[created_at] FROM [tnenglish_shadowing].[dbo].[shadowing_catalog_audit] EXCEPT SELECT [id],[lesson_id],[actor],[action],[content_version],[created_at] FROM [shadowing].[shadowing_catalog_audit])
 THROW 51195,N'Dữ liệu copy không khớp: shadowing.shadowing_catalog_audit.',1;
GO
-- Copy toàn bộ dòng tnenglish_shadowing.dbo.shadowing_lessons, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'shadowing.shadowing_lessons')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [shadowing].[shadowing_lessons] ON;
INSERT [shadowing].[shadowing_lessons]([id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[topic_id],[content_version],[source_dictation_id],[created_at],[updated_at],[error_message],[audio_quality_report]) SELECT [id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[topic_id],[content_version],[source_dictation_id],[created_at],[updated_at],[error_message],[audio_quality_report] FROM [tnenglish_shadowing].[dbo].[shadowing_lessons] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [shadowing].[shadowing_lessons] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_lessons'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_lessons'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [shadowing].[shadowing_lessons]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''shadowing.shadowing_lessons'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [shadowing].[shadowing_lessons])<>(SELECT COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[shadowing_lessons])
 OR EXISTS(SELECT [id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[topic_id],[content_version],[source_dictation_id],[created_at],[updated_at],[error_message],[audio_quality_report] FROM [shadowing].[shadowing_lessons] EXCEPT SELECT [id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[topic_id],[content_version],[source_dictation_id],[created_at],[updated_at],[error_message],[audio_quality_report] FROM [tnenglish_shadowing].[dbo].[shadowing_lessons])
 OR EXISTS(SELECT [id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[topic_id],[content_version],[source_dictation_id],[created_at],[updated_at],[error_message],[audio_quality_report] FROM [tnenglish_shadowing].[dbo].[shadowing_lessons] EXCEPT SELECT [id],[title],[description],[youtube_url],[audio_url],[thumbnail_url],[level],[status],[topic_id],[content_version],[source_dictation_id],[created_at],[updated_at],[error_message],[audio_quality_report] FROM [shadowing].[shadowing_lessons])
 THROW 51195,N'Dữ liệu copy không khớp: shadowing.shadowing_lessons.',1;
GO
-- Copy toàn bộ dòng tnenglish_shadowing.dbo.shadowing_runtime_settings, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'shadowing.shadowing_runtime_settings')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [shadowing].[shadowing_runtime_settings] ON;
INSERT [shadowing].[shadowing_runtime_settings]([id],[azure_region],[azure_speech_key],[stt_base_url],[stt_model],[stt_api_key],[forced_alignment_enabled],[ytdlp_cookies_file],[ytdlp_cookies_from_browser],[ytdlp_proxy],[ytdlp_pot_provider_url],[ytdlp_force_ipv4],[updated_by],[updated_at],[row_version]) SELECT [id],[azure_region],[azure_speech_key],[stt_base_url],[stt_model],[stt_api_key],[forced_alignment_enabled],[ytdlp_cookies_file],[ytdlp_cookies_from_browser],[ytdlp_proxy],[ytdlp_pot_provider_url],[ytdlp_force_ipv4],[updated_by],[updated_at],[row_version] FROM [tnenglish_shadowing].[dbo].[shadowing_runtime_settings] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [shadowing].[shadowing_runtime_settings] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_runtime_settings'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_runtime_settings'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [shadowing].[shadowing_runtime_settings]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''shadowing.shadowing_runtime_settings'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [shadowing].[shadowing_runtime_settings])<>(SELECT COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[shadowing_runtime_settings])
 OR EXISTS(SELECT [id],[azure_region],[azure_speech_key],[stt_base_url],[stt_model],[stt_api_key],[forced_alignment_enabled],[ytdlp_cookies_file],[ytdlp_cookies_from_browser],[ytdlp_proxy],[ytdlp_pot_provider_url],[ytdlp_force_ipv4],[updated_by],[updated_at],[row_version] FROM [shadowing].[shadowing_runtime_settings] EXCEPT SELECT [id],[azure_region],[azure_speech_key],[stt_base_url],[stt_model],[stt_api_key],[forced_alignment_enabled],[ytdlp_cookies_file],[ytdlp_cookies_from_browser],[ytdlp_proxy],[ytdlp_pot_provider_url],[ytdlp_force_ipv4],[updated_by],[updated_at],[row_version] FROM [tnenglish_shadowing].[dbo].[shadowing_runtime_settings])
 OR EXISTS(SELECT [id],[azure_region],[azure_speech_key],[stt_base_url],[stt_model],[stt_api_key],[forced_alignment_enabled],[ytdlp_cookies_file],[ytdlp_cookies_from_browser],[ytdlp_proxy],[ytdlp_pot_provider_url],[ytdlp_force_ipv4],[updated_by],[updated_at],[row_version] FROM [tnenglish_shadowing].[dbo].[shadowing_runtime_settings] EXCEPT SELECT [id],[azure_region],[azure_speech_key],[stt_base_url],[stt_model],[stt_api_key],[forced_alignment_enabled],[ytdlp_cookies_file],[ytdlp_cookies_from_browser],[ytdlp_proxy],[ytdlp_pot_provider_url],[ytdlp_force_ipv4],[updated_by],[updated_at],[row_version] FROM [shadowing].[shadowing_runtime_settings])
 THROW 51195,N'Dữ liệu copy không khớp: shadowing.shadowing_runtime_settings.',1;
GO
-- Copy toàn bộ dòng tnenglish_shadowing.dbo.shadowing_sentences, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'shadowing.shadowing_sentences')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [shadowing].[shadowing_sentences] ON;
INSERT [shadowing].[shadowing_sentences]([id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at]) SELECT [id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at] FROM [tnenglish_shadowing].[dbo].[shadowing_sentences] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [shadowing].[shadowing_sentences] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_sentences'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_sentences'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [shadowing].[shadowing_sentences]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''shadowing.shadowing_sentences'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [shadowing].[shadowing_sentences])<>(SELECT COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[shadowing_sentences])
 OR EXISTS(SELECT [id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at] FROM [shadowing].[shadowing_sentences] EXCEPT SELECT [id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at] FROM [tnenglish_shadowing].[dbo].[shadowing_sentences])
 OR EXISTS(SELECT [id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at] FROM [tnenglish_shadowing].[dbo].[shadowing_sentences] EXCEPT SELECT [id],[lesson_id],[order_index],[start_time],[end_time],[audio_url],[transcript],[word_timings],[archived],[created_at] FROM [shadowing].[shadowing_sentences])
 THROW 51195,N'Dữ liệu copy không khớp: shadowing.shadowing_sentences.',1;
GO
-- Copy toàn bộ dòng tnenglish_shadowing.dbo.shadowing_settings_audit, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'shadowing.shadowing_settings_audit')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [shadowing].[shadowing_settings_audit] ON;
INSERT [shadowing].[shadowing_settings_audit]([id],[actor_id],[action],[detail],[created_at]) SELECT [id],[actor_id],[action],[detail],[created_at] FROM [tnenglish_shadowing].[dbo].[shadowing_settings_audit] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [shadowing].[shadowing_settings_audit] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_settings_audit'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_shadowing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_shadowing.dbo.shadowing_settings_audit'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [shadowing].[shadowing_settings_audit]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''shadowing.shadowing_settings_audit'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [shadowing].[shadowing_settings_audit])<>(SELECT COUNT_BIG(*) FROM [tnenglish_shadowing].[dbo].[shadowing_settings_audit])
 OR EXISTS(SELECT [id],[actor_id],[action],[detail],[created_at] FROM [shadowing].[shadowing_settings_audit] EXCEPT SELECT [id],[actor_id],[action],[detail],[created_at] FROM [tnenglish_shadowing].[dbo].[shadowing_settings_audit])
 OR EXISTS(SELECT [id],[actor_id],[action],[detail],[created_at] FROM [tnenglish_shadowing].[dbo].[shadowing_settings_audit] EXCEPT SELECT [id],[actor_id],[action],[detail],[created_at] FROM [shadowing].[shadowing_settings_audit])
 THROW 51195,N'Dữ liệu copy không khớp: shadowing.shadowing_settings_audit.',1;
GO
-- Khôi phục và xác minh FK/CHECK target dictation.audio_quality_reviews.
ALTER TABLE [dictation].[audio_quality_reviews] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target dictation.cefr_levels.
ALTER TABLE [dictation].[cefr_levels] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target dictation.content_classification_audit.
ALTER TABLE [dictation].[content_classification_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target dictation.content_classifications.
ALTER TABLE [dictation].[content_classifications] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target dictation.content_learning_goals.
ALTER TABLE [dictation].[content_learning_goals] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target dictation.dictation_lesson_topics.
ALTER TABLE [dictation].[dictation_lesson_topics] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target dictation.dictation_lessons.
ALTER TABLE [dictation].[dictation_lessons] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target dictation.dictation_results.
ALTER TABLE [dictation].[dictation_results] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target dictation.dictation_runtime_settings.
ALTER TABLE [dictation].[dictation_runtime_settings] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target dictation.dictation_sentences.
ALTER TABLE [dictation].[dictation_sentences] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target dictation.dictation_settings_audit.
ALTER TABLE [dictation].[dictation_settings_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target dictation.learning_goals.
ALTER TABLE [dictation].[learning_goals] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target dictation.module_topic_audit.
ALTER TABLE [dictation].[module_topic_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target dictation.module_topics.
ALTER TABLE [dictation].[module_topics] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target dictation.practice_content_links.
ALTER TABLE [dictation].[practice_content_links] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target dictation.practice_content_mutex.
ALTER TABLE [dictation].[practice_content_mutex] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target dictation.practice_content_versions.
ALTER TABLE [dictation].[practice_content_versions] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target dictation.topic_sync_state.
ALTER TABLE [dictation].[topic_sync_state] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target dictation.topics.
ALTER TABLE [dictation].[topics] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target shadowing.audio_quality_reviews.
ALTER TABLE [shadowing].[audio_quality_reviews] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target shadowing.cefr_levels.
ALTER TABLE [shadowing].[cefr_levels] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target shadowing.content_classification_audit.
ALTER TABLE [shadowing].[content_classification_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target shadowing.content_classifications.
ALTER TABLE [shadowing].[content_classifications] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target shadowing.content_learning_goals.
ALTER TABLE [shadowing].[content_learning_goals] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target shadowing.learning_goals.
ALTER TABLE [shadowing].[learning_goals] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target shadowing.module_topic_audit.
ALTER TABLE [shadowing].[module_topic_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target shadowing.module_topics.
ALTER TABLE [shadowing].[module_topics] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target shadowing.personal_media.
ALTER TABLE [shadowing].[personal_media] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target shadowing.personal_media_attempts.
ALTER TABLE [shadowing].[personal_media_attempts] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target shadowing.personal_media_operations.
ALTER TABLE [shadowing].[personal_media_operations] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target shadowing.personal_media_progress.
ALTER TABLE [shadowing].[personal_media_progress] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target shadowing.personal_media_tickets.
ALTER TABLE [shadowing].[personal_media_tickets] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target shadowing.personal_media_usage.
ALTER TABLE [shadowing].[personal_media_usage] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target shadowing.personal_media_versions.
ALTER TABLE [shadowing].[personal_media_versions] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target shadowing.shadowing_attempts.
ALTER TABLE [shadowing].[shadowing_attempts] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target shadowing.shadowing_catalog_audit.
ALTER TABLE [shadowing].[shadowing_catalog_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target shadowing.shadowing_lessons.
ALTER TABLE [shadowing].[shadowing_lessons] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target shadowing.shadowing_runtime_settings.
ALTER TABLE [shadowing].[shadowing_runtime_settings] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target shadowing.shadowing_sentences.
ALTER TABLE [shadowing].[shadowing_sentences] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target shadowing.shadowing_settings_audit.
ALTER TABLE [shadowing].[shadowing_settings_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Marker migration riêng, KHÔNG giả danh clean bootstrap v5.
CREATE TABLE dbo.service_database_migration(migration_id int NOT NULL PRIMARY KEY,status varchar(20) NOT NULL,completed_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME());
INSERT dbo.service_database_migration(migration_id,status) VALUES(195,'COPIED_VERIFIED');
GO
USE [tnenglish_literacy];
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_reading].sys.columns c JOIN [tnenglish_reading].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_reading].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'module_topic_audit'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'reading.module_topic_audit'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'reading.module_topic_audit')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_reading].sys.columns c JOIN [tnenglish_reading].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_reading].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'module_topic_audit')
 THROW 51195,N'Metadata nguồn/đích không khớp: reading.module_topic_audit.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [reading].[module_topic_audit] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_reading].sys.columns c JOIN [tnenglish_reading].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_reading].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'module_topics'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'reading.module_topics'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'reading.module_topics')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_reading].sys.columns c JOIN [tnenglish_reading].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_reading].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'module_topics')
 THROW 51195,N'Metadata nguồn/đích không khớp: reading.module_topics.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [reading].[module_topics] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_reading].sys.columns c JOIN [tnenglish_reading].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_reading].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'reading_ai_explanations'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'reading.reading_ai_explanations'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'reading.reading_ai_explanations')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_reading].sys.columns c JOIN [tnenglish_reading].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_reading].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'reading_ai_explanations')
 THROW 51195,N'Metadata nguồn/đích không khớp: reading.reading_ai_explanations.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [reading].[reading_ai_explanations] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_reading].sys.columns c JOIN [tnenglish_reading].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_reading].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'reading_ai_usage'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'reading.reading_ai_usage'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'reading.reading_ai_usage')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_reading].sys.columns c JOIN [tnenglish_reading].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_reading].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'reading_ai_usage')
 THROW 51195,N'Metadata nguồn/đích không khớp: reading.reading_ai_usage.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [reading].[reading_ai_usage] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_reading].sys.columns c JOIN [tnenglish_reading].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_reading].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'reading_attempt_answers'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'reading.reading_attempt_answers'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'reading.reading_attempt_answers')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_reading].sys.columns c JOIN [tnenglish_reading].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_reading].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'reading_attempt_answers')
 THROW 51195,N'Metadata nguồn/đích không khớp: reading.reading_attempt_answers.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [reading].[reading_attempt_answers] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_reading].sys.columns c JOIN [tnenglish_reading].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_reading].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'reading_attempt_results'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'reading.reading_attempt_results'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'reading.reading_attempt_results')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_reading].sys.columns c JOIN [tnenglish_reading].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_reading].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'reading_attempt_results')
 THROW 51195,N'Metadata nguồn/đích không khớp: reading.reading_attempt_results.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [reading].[reading_attempt_results] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_reading].sys.columns c JOIN [tnenglish_reading].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_reading].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'reading_attempts'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'reading.reading_attempts'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'reading.reading_attempts')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_reading].sys.columns c JOIN [tnenglish_reading].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_reading].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'reading_attempts')
 THROW 51195,N'Metadata nguồn/đích không khớp: reading.reading_attempts.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [reading].[reading_attempts] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_reading].sys.columns c JOIN [tnenglish_reading].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_reading].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'reading_content_audit'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'reading.reading_content_audit'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'reading.reading_content_audit')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_reading].sys.columns c JOIN [tnenglish_reading].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_reading].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'reading_content_audit')
 THROW 51195,N'Metadata nguồn/đích không khớp: reading.reading_content_audit.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [reading].[reading_content_audit] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_reading].sys.columns c JOIN [tnenglish_reading].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_reading].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'reading_lesson_versions'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'reading.reading_lesson_versions'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'reading.reading_lesson_versions')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_reading].sys.columns c JOIN [tnenglish_reading].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_reading].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'reading_lesson_versions')
 THROW 51195,N'Metadata nguồn/đích không khớp: reading.reading_lesson_versions.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [reading].[reading_lesson_versions] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_reading].sys.columns c JOIN [tnenglish_reading].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_reading].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'reading_lessons'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'reading.reading_lessons'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'reading.reading_lessons')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_reading].sys.columns c JOIN [tnenglish_reading].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_reading].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'reading_lessons')
 THROW 51195,N'Metadata nguồn/đích không khớp: reading.reading_lessons.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [reading].[reading_lessons] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_reading].sys.columns c JOIN [tnenglish_reading].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_reading].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'reading_operations'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'reading.reading_operations'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'reading.reading_operations')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_reading].sys.columns c JOIN [tnenglish_reading].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_reading].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'reading_operations')
 THROW 51195,N'Metadata nguồn/đích không khớp: reading.reading_operations.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [reading].[reading_operations] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_writing].sys.columns c JOIN [tnenglish_writing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'module_topic_audit'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'writing.module_topic_audit'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'writing.module_topic_audit')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_writing].sys.columns c JOIN [tnenglish_writing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'module_topic_audit')
 THROW 51195,N'Metadata nguồn/đích không khớp: writing.module_topic_audit.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [writing].[module_topic_audit] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_writing].sys.columns c JOIN [tnenglish_writing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'module_topics'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'writing.module_topics'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'writing.module_topics')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_writing].sys.columns c JOIN [tnenglish_writing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'module_topics')
 THROW 51195,N'Metadata nguồn/đích không khớp: writing.module_topics.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [writing].[module_topics] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_writing].sys.columns c JOIN [tnenglish_writing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'writing_content_audit'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'writing.writing_content_audit'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'writing.writing_content_audit')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_writing].sys.columns c JOIN [tnenglish_writing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'writing_content_audit')
 THROW 51195,N'Metadata nguồn/đích không khớp: writing.writing_content_audit.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [writing].[writing_content_audit] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_writing].sys.columns c JOIN [tnenglish_writing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'writing_evaluation_results'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'writing.writing_evaluation_results'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'writing.writing_evaluation_results')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_writing].sys.columns c JOIN [tnenglish_writing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'writing_evaluation_results')
 THROW 51195,N'Metadata nguồn/đích không khớp: writing.writing_evaluation_results.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [writing].[writing_evaluation_results] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_writing].sys.columns c JOIN [tnenglish_writing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'writing_evaluations'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'writing.writing_evaluations'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'writing.writing_evaluations')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_writing].sys.columns c JOIN [tnenglish_writing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'writing_evaluations')
 THROW 51195,N'Metadata nguồn/đích không khớp: writing.writing_evaluations.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [writing].[writing_evaluations] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_writing].sys.columns c JOIN [tnenglish_writing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'writing_lesson_versions'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'writing.writing_lesson_versions'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'writing.writing_lesson_versions')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_writing].sys.columns c JOIN [tnenglish_writing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'writing_lesson_versions')
 THROW 51195,N'Metadata nguồn/đích không khớp: writing.writing_lesson_versions.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [writing].[writing_lesson_versions] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_writing].sys.columns c JOIN [tnenglish_writing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'writing_lessons'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'writing.writing_lessons'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'writing.writing_lessons')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_writing].sys.columns c JOIN [tnenglish_writing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'writing_lessons')
 THROW 51195,N'Metadata nguồn/đích không khớp: writing.writing_lessons.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [writing].[writing_lessons] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_writing].sys.columns c JOIN [tnenglish_writing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'writing_operations'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'writing.writing_operations'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'writing.writing_operations')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_writing].sys.columns c JOIN [tnenglish_writing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'writing_operations')
 THROW 51195,N'Metadata nguồn/đích không khớp: writing.writing_operations.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [writing].[writing_operations] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_writing].sys.columns c JOIN [tnenglish_writing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'writing_submissions'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'writing.writing_submissions'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'writing.writing_submissions')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_writing].sys.columns c JOIN [tnenglish_writing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'writing_submissions')
 THROW 51195,N'Metadata nguồn/đích không khớp: writing.writing_submissions.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [writing].[writing_submissions] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_writing].sys.columns c JOIN [tnenglish_writing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'writing_task_type_audit'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'writing.writing_task_type_audit'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'writing.writing_task_type_audit')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_writing].sys.columns c JOIN [tnenglish_writing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'writing_task_type_audit')
 THROW 51195,N'Metadata nguồn/đích không khớp: writing.writing_task_type_audit.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [writing].[writing_task_type_audit] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_writing].sys.columns c JOIN [tnenglish_writing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'writing_task_types'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'writing.writing_task_types'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'writing.writing_task_types')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_writing].sys.columns c JOIN [tnenglish_writing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'writing_task_types')
 THROW 51195,N'Metadata nguồn/đích không khớp: writing.writing_task_types.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [writing].[writing_task_types] NOCHECK CONSTRAINT ALL;
GO
-- So sánh metadata cột chính xác; từ chối truncate, computed/rowversion hoặc kiểu dữ liệu lạ.
IF EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name
 FROM [tnenglish_writing].sys.columns c JOIN [tnenglish_writing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'writing_works'
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'writing.writing_works'))
 OR EXISTS(SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM sys.columns c WHERE c.object_id=OBJECT_ID(N'writing.writing_works')
 EXCEPT SELECT c.column_id,c.name,c.system_type_id,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,c.collation_name FROM [tnenglish_writing].sys.columns c JOIN [tnenglish_writing].sys.tables t ON t.object_id=c.object_id JOIN [tnenglish_writing].sys.schemas s ON s.schema_id=t.schema_id WHERE s.name=N'dbo' AND t.name=N'writing_works')
 THROW 51195,N'Metadata nguồn/đích không khớp: writing.writing_works.',1;
-- Tạm tắt FK/CHECK đích để nạp đúng ID, không sửa constraint nguồn.
ALTER TABLE [writing].[writing_works] NOCHECK CONSTRAINT ALL;
GO
-- Copy toàn bộ dòng tnenglish_reading.dbo.module_topic_audit, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'reading.module_topic_audit')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [reading].[module_topic_audit] ON;
INSERT [reading].[module_topic_audit]([id],[topic_id],[actor],[action],[topic_version],[created_at]) SELECT [id],[topic_id],[actor],[action],[topic_version],[created_at] FROM [tnenglish_reading].[dbo].[module_topic_audit] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [reading].[module_topic_audit] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_reading].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_reading.dbo.module_topic_audit'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_reading].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_reading.dbo.module_topic_audit'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [reading].[module_topic_audit]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''reading.module_topic_audit'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [reading].[module_topic_audit])<>(SELECT COUNT_BIG(*) FROM [tnenglish_reading].[dbo].[module_topic_audit])
 OR EXISTS(SELECT [id],[topic_id],[actor],[action],[topic_version],[created_at] FROM [reading].[module_topic_audit] EXCEPT SELECT [id],[topic_id],[actor],[action],[topic_version],[created_at] FROM [tnenglish_reading].[dbo].[module_topic_audit])
 OR EXISTS(SELECT [id],[topic_id],[actor],[action],[topic_version],[created_at] FROM [tnenglish_reading].[dbo].[module_topic_audit] EXCEPT SELECT [id],[topic_id],[actor],[action],[topic_version],[created_at] FROM [reading].[module_topic_audit])
 THROW 51195,N'Dữ liệu copy không khớp: reading.module_topic_audit.',1;
GO
-- Copy toàn bộ dòng tnenglish_reading.dbo.module_topics, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'reading.module_topics')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [reading].[module_topics] ON;
INSERT [reading].[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version]) SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version] FROM [tnenglish_reading].[dbo].[module_topics] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [reading].[module_topics] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_reading].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_reading.dbo.module_topics'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_reading].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_reading.dbo.module_topics'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [reading].[module_topics]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''reading.module_topics'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [reading].[module_topics])<>(SELECT COUNT_BIG(*) FROM [tnenglish_reading].[dbo].[module_topics])
 OR EXISTS(SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version] FROM [reading].[module_topics] EXCEPT SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version] FROM [tnenglish_reading].[dbo].[module_topics])
 OR EXISTS(SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version] FROM [tnenglish_reading].[dbo].[module_topics] EXCEPT SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version] FROM [reading].[module_topics])
 THROW 51195,N'Dữ liệu copy không khớp: reading.module_topics.',1;
GO
-- Copy toàn bộ dòng tnenglish_reading.dbo.reading_ai_explanations, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'reading.reading_ai_explanations')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [reading].[reading_ai_explanations] ON;
INSERT [reading].[reading_ai_explanations]([attempt_id],[slot_id],[language],[prompt_version],[state],[lease_id],[lease_until],[payload_json],[expires_at],[feedback],[updated_at]) SELECT [attempt_id],[slot_id],[language],[prompt_version],[state],[lease_id],[lease_until],[payload_json],[expires_at],[feedback],[updated_at] FROM [tnenglish_reading].[dbo].[reading_ai_explanations] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [reading].[reading_ai_explanations] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_reading].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_reading.dbo.reading_ai_explanations'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_reading].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_reading.dbo.reading_ai_explanations'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [reading].[reading_ai_explanations]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''reading.reading_ai_explanations'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_ai_explanations])<>(SELECT COUNT_BIG(*) FROM [tnenglish_reading].[dbo].[reading_ai_explanations])
 OR EXISTS(SELECT [attempt_id],[slot_id],[language],[prompt_version],[state],[lease_id],[lease_until],[payload_json],[expires_at],[feedback],[updated_at] FROM [reading].[reading_ai_explanations] EXCEPT SELECT [attempt_id],[slot_id],[language],[prompt_version],[state],[lease_id],[lease_until],[payload_json],[expires_at],[feedback],[updated_at] FROM [tnenglish_reading].[dbo].[reading_ai_explanations])
 OR EXISTS(SELECT [attempt_id],[slot_id],[language],[prompt_version],[state],[lease_id],[lease_until],[payload_json],[expires_at],[feedback],[updated_at] FROM [tnenglish_reading].[dbo].[reading_ai_explanations] EXCEPT SELECT [attempt_id],[slot_id],[language],[prompt_version],[state],[lease_id],[lease_until],[payload_json],[expires_at],[feedback],[updated_at] FROM [reading].[reading_ai_explanations])
 THROW 51195,N'Dữ liệu copy không khớp: reading.reading_ai_explanations.',1;
GO
-- Copy toàn bộ dòng tnenglish_reading.dbo.reading_ai_usage, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'reading.reading_ai_usage')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [reading].[reading_ai_usage] ON;
INSERT [reading].[reading_ai_usage]([id],[user_id],[created_at]) SELECT [id],[user_id],[created_at] FROM [tnenglish_reading].[dbo].[reading_ai_usage] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [reading].[reading_ai_usage] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_reading].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_reading.dbo.reading_ai_usage'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_reading].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_reading.dbo.reading_ai_usage'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [reading].[reading_ai_usage]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''reading.reading_ai_usage'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_ai_usage])<>(SELECT COUNT_BIG(*) FROM [tnenglish_reading].[dbo].[reading_ai_usage])
 OR EXISTS(SELECT [id],[user_id],[created_at] FROM [reading].[reading_ai_usage] EXCEPT SELECT [id],[user_id],[created_at] FROM [tnenglish_reading].[dbo].[reading_ai_usage])
 OR EXISTS(SELECT [id],[user_id],[created_at] FROM [tnenglish_reading].[dbo].[reading_ai_usage] EXCEPT SELECT [id],[user_id],[created_at] FROM [reading].[reading_ai_usage])
 THROW 51195,N'Dữ liệu copy không khớp: reading.reading_ai_usage.',1;
GO
-- Copy toàn bộ dòng tnenglish_reading.dbo.reading_attempt_answers, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'reading.reading_attempt_answers')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [reading].[reading_attempt_answers] ON;
INSERT [reading].[reading_attempt_answers]([attempt_id],[slot_id],[answer_json],[review_flag],[answer_state],[updated_at]) SELECT [attempt_id],[slot_id],[answer_json],[review_flag],[answer_state],[updated_at] FROM [tnenglish_reading].[dbo].[reading_attempt_answers] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [reading].[reading_attempt_answers] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_reading].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_reading.dbo.reading_attempt_answers'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_reading].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_reading.dbo.reading_attempt_answers'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [reading].[reading_attempt_answers]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''reading.reading_attempt_answers'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_attempt_answers])<>(SELECT COUNT_BIG(*) FROM [tnenglish_reading].[dbo].[reading_attempt_answers])
 OR EXISTS(SELECT [attempt_id],[slot_id],[answer_json],[review_flag],[answer_state],[updated_at] FROM [reading].[reading_attempt_answers] EXCEPT SELECT [attempt_id],[slot_id],[answer_json],[review_flag],[answer_state],[updated_at] FROM [tnenglish_reading].[dbo].[reading_attempt_answers])
 OR EXISTS(SELECT [attempt_id],[slot_id],[answer_json],[review_flag],[answer_state],[updated_at] FROM [tnenglish_reading].[dbo].[reading_attempt_answers] EXCEPT SELECT [attempt_id],[slot_id],[answer_json],[review_flag],[answer_state],[updated_at] FROM [reading].[reading_attempt_answers])
 THROW 51195,N'Dữ liệu copy không khớp: reading.reading_attempt_answers.',1;
GO
-- Copy toàn bộ dòng tnenglish_reading.dbo.reading_attempt_results, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'reading.reading_attempt_results')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [reading].[reading_attempt_results] ON;
INSERT [reading].[reading_attempt_results]([attempt_id],[slot_id],[result_json]) SELECT [attempt_id],[slot_id],[result_json] FROM [tnenglish_reading].[dbo].[reading_attempt_results] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [reading].[reading_attempt_results] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_reading].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_reading.dbo.reading_attempt_results'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_reading].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_reading.dbo.reading_attempt_results'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [reading].[reading_attempt_results]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''reading.reading_attempt_results'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_attempt_results])<>(SELECT COUNT_BIG(*) FROM [tnenglish_reading].[dbo].[reading_attempt_results])
 OR EXISTS(SELECT [attempt_id],[slot_id],[result_json] FROM [reading].[reading_attempt_results] EXCEPT SELECT [attempt_id],[slot_id],[result_json] FROM [tnenglish_reading].[dbo].[reading_attempt_results])
 OR EXISTS(SELECT [attempt_id],[slot_id],[result_json] FROM [tnenglish_reading].[dbo].[reading_attempt_results] EXCEPT SELECT [attempt_id],[slot_id],[result_json] FROM [reading].[reading_attempt_results])
 THROW 51195,N'Dữ liệu copy không khớp: reading.reading_attempt_results.',1;
GO
-- Copy toàn bộ dòng tnenglish_reading.dbo.reading_attempts, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'reading.reading_attempts')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [reading].[reading_attempts] ON;
INSERT [reading].[reading_attempts]([id],[user_id],[lesson_id],[version_id],[status],[attempt_revision],[started_at],[updated_at],[submitted_at],[correct_count],[total],[percentage],[scoring_policy_version],[seen_feedback_before_start],[closed_reason],[last_operation_id]) SELECT [id],[user_id],[lesson_id],[version_id],[status],[attempt_revision],[started_at],[updated_at],[submitted_at],[correct_count],[total],[percentage],[scoring_policy_version],[seen_feedback_before_start],[closed_reason],[last_operation_id] FROM [tnenglish_reading].[dbo].[reading_attempts] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [reading].[reading_attempts] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_reading].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_reading.dbo.reading_attempts'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_reading].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_reading.dbo.reading_attempts'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [reading].[reading_attempts]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''reading.reading_attempts'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_attempts])<>(SELECT COUNT_BIG(*) FROM [tnenglish_reading].[dbo].[reading_attempts])
 OR EXISTS(SELECT [id],[user_id],[lesson_id],[version_id],[status],[attempt_revision],[started_at],[updated_at],[submitted_at],[correct_count],[total],[percentage],[scoring_policy_version],[seen_feedback_before_start],[closed_reason],[last_operation_id] FROM [reading].[reading_attempts] EXCEPT SELECT [id],[user_id],[lesson_id],[version_id],[status],[attempt_revision],[started_at],[updated_at],[submitted_at],[correct_count],[total],[percentage],[scoring_policy_version],[seen_feedback_before_start],[closed_reason],[last_operation_id] FROM [tnenglish_reading].[dbo].[reading_attempts])
 OR EXISTS(SELECT [id],[user_id],[lesson_id],[version_id],[status],[attempt_revision],[started_at],[updated_at],[submitted_at],[correct_count],[total],[percentage],[scoring_policy_version],[seen_feedback_before_start],[closed_reason],[last_operation_id] FROM [tnenglish_reading].[dbo].[reading_attempts] EXCEPT SELECT [id],[user_id],[lesson_id],[version_id],[status],[attempt_revision],[started_at],[updated_at],[submitted_at],[correct_count],[total],[percentage],[scoring_policy_version],[seen_feedback_before_start],[closed_reason],[last_operation_id] FROM [reading].[reading_attempts])
 THROW 51195,N'Dữ liệu copy không khớp: reading.reading_attempts.',1;
GO
-- Copy toàn bộ dòng tnenglish_reading.dbo.reading_content_audit, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'reading.reading_content_audit')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [reading].[reading_content_audit] ON;
INSERT [reading].[reading_content_audit]([id],[actor],[action],[lesson_id],[version_id],[revision],[reason],[created_at]) SELECT [id],[actor],[action],[lesson_id],[version_id],[revision],[reason],[created_at] FROM [tnenglish_reading].[dbo].[reading_content_audit] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [reading].[reading_content_audit] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_reading].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_reading.dbo.reading_content_audit'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_reading].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_reading.dbo.reading_content_audit'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [reading].[reading_content_audit]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''reading.reading_content_audit'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_content_audit])<>(SELECT COUNT_BIG(*) FROM [tnenglish_reading].[dbo].[reading_content_audit])
 OR EXISTS(SELECT [id],[actor],[action],[lesson_id],[version_id],[revision],[reason],[created_at] FROM [reading].[reading_content_audit] EXCEPT SELECT [id],[actor],[action],[lesson_id],[version_id],[revision],[reason],[created_at] FROM [tnenglish_reading].[dbo].[reading_content_audit])
 OR EXISTS(SELECT [id],[actor],[action],[lesson_id],[version_id],[revision],[reason],[created_at] FROM [tnenglish_reading].[dbo].[reading_content_audit] EXCEPT SELECT [id],[actor],[action],[lesson_id],[version_id],[revision],[reason],[created_at] FROM [reading].[reading_content_audit])
 THROW 51195,N'Dữ liệu copy không khớp: reading.reading_content_audit.',1;
GO
-- Copy toàn bộ dòng tnenglish_reading.dbo.reading_lesson_versions, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'reading.reading_lesson_versions')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [reading].[reading_lesson_versions] ON;
INSERT [reading].[reading_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[category_id],[metadata_json],[public_content_json],[private_key_json],[word_count],[slot_count],[schema_version],[normalizer_version],[row_revision],[published_at]) SELECT [id],[lesson_id],[version_number],[state],[title],[level],[category_id],[metadata_json],[public_content_json],[private_key_json],[word_count],[slot_count],[schema_version],[normalizer_version],[row_revision],[published_at] FROM [tnenglish_reading].[dbo].[reading_lesson_versions] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [reading].[reading_lesson_versions] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_reading].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_reading.dbo.reading_lesson_versions'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_reading].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_reading.dbo.reading_lesson_versions'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [reading].[reading_lesson_versions]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''reading.reading_lesson_versions'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_lesson_versions])<>(SELECT COUNT_BIG(*) FROM [tnenglish_reading].[dbo].[reading_lesson_versions])
 OR EXISTS(SELECT [id],[lesson_id],[version_number],[state],[title],[level],[category_id],[metadata_json],[public_content_json],[private_key_json],[word_count],[slot_count],[schema_version],[normalizer_version],[row_revision],[published_at] FROM [reading].[reading_lesson_versions] EXCEPT SELECT [id],[lesson_id],[version_number],[state],[title],[level],[category_id],[metadata_json],[public_content_json],[private_key_json],[word_count],[slot_count],[schema_version],[normalizer_version],[row_revision],[published_at] FROM [tnenglish_reading].[dbo].[reading_lesson_versions])
 OR EXISTS(SELECT [id],[lesson_id],[version_number],[state],[title],[level],[category_id],[metadata_json],[public_content_json],[private_key_json],[word_count],[slot_count],[schema_version],[normalizer_version],[row_revision],[published_at] FROM [tnenglish_reading].[dbo].[reading_lesson_versions] EXCEPT SELECT [id],[lesson_id],[version_number],[state],[title],[level],[category_id],[metadata_json],[public_content_json],[private_key_json],[word_count],[slot_count],[schema_version],[normalizer_version],[row_revision],[published_at] FROM [reading].[reading_lesson_versions])
 THROW 51195,N'Dữ liệu copy không khớp: reading.reading_lesson_versions.',1;
GO
-- Copy toàn bộ dòng tnenglish_reading.dbo.reading_lessons, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'reading.reading_lessons')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [reading].[reading_lessons] ON;
INSERT [reading].[reading_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at],[actor]) SELECT [id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at],[actor] FROM [tnenglish_reading].[dbo].[reading_lessons] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [reading].[reading_lessons] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_reading].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_reading.dbo.reading_lessons'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_reading].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_reading.dbo.reading_lessons'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [reading].[reading_lessons]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''reading.reading_lessons'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_lessons])<>(SELECT COUNT_BIG(*) FROM [tnenglish_reading].[dbo].[reading_lessons])
 OR EXISTS(SELECT [id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at],[actor] FROM [reading].[reading_lessons] EXCEPT SELECT [id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at],[actor] FROM [tnenglish_reading].[dbo].[reading_lessons])
 OR EXISTS(SELECT [id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at],[actor] FROM [tnenglish_reading].[dbo].[reading_lessons] EXCEPT SELECT [id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at],[actor] FROM [reading].[reading_lessons])
 THROW 51195,N'Dữ liệu copy không khớp: reading.reading_lessons.',1;
GO
-- Copy toàn bộ dòng tnenglish_reading.dbo.reading_operations, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'reading.reading_operations')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [reading].[reading_operations] ON;
INSERT [reading].[reading_operations]([user_id],[action],[resource_id],[operation_key],[request_hash],[receipt_json],[created_at]) SELECT [user_id],[action],[resource_id],[operation_key],[request_hash],[receipt_json],[created_at] FROM [tnenglish_reading].[dbo].[reading_operations] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [reading].[reading_operations] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_reading].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_reading.dbo.reading_operations'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_reading].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_reading.dbo.reading_operations'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [reading].[reading_operations]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''reading.reading_operations'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_operations])<>(SELECT COUNT_BIG(*) FROM [tnenglish_reading].[dbo].[reading_operations])
 OR EXISTS(SELECT [user_id],[action],[resource_id],[operation_key],[request_hash],[receipt_json],[created_at] FROM [reading].[reading_operations] EXCEPT SELECT [user_id],[action],[resource_id],[operation_key],[request_hash],[receipt_json],[created_at] FROM [tnenglish_reading].[dbo].[reading_operations])
 OR EXISTS(SELECT [user_id],[action],[resource_id],[operation_key],[request_hash],[receipt_json],[created_at] FROM [tnenglish_reading].[dbo].[reading_operations] EXCEPT SELECT [user_id],[action],[resource_id],[operation_key],[request_hash],[receipt_json],[created_at] FROM [reading].[reading_operations])
 THROW 51195,N'Dữ liệu copy không khớp: reading.reading_operations.',1;
GO
-- Copy toàn bộ dòng tnenglish_writing.dbo.module_topic_audit, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'writing.module_topic_audit')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [writing].[module_topic_audit] ON;
INSERT [writing].[module_topic_audit]([id],[topic_id],[actor],[action],[topic_version],[created_at]) SELECT [id],[topic_id],[actor],[action],[topic_version],[created_at] FROM [tnenglish_writing].[dbo].[module_topic_audit] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [writing].[module_topic_audit] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_writing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_writing.dbo.module_topic_audit'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_writing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_writing.dbo.module_topic_audit'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [writing].[module_topic_audit]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''writing.module_topic_audit'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [writing].[module_topic_audit])<>(SELECT COUNT_BIG(*) FROM [tnenglish_writing].[dbo].[module_topic_audit])
 OR EXISTS(SELECT [id],[topic_id],[actor],[action],[topic_version],[created_at] FROM [writing].[module_topic_audit] EXCEPT SELECT [id],[topic_id],[actor],[action],[topic_version],[created_at] FROM [tnenglish_writing].[dbo].[module_topic_audit])
 OR EXISTS(SELECT [id],[topic_id],[actor],[action],[topic_version],[created_at] FROM [tnenglish_writing].[dbo].[module_topic_audit] EXCEPT SELECT [id],[topic_id],[actor],[action],[topic_version],[created_at] FROM [writing].[module_topic_audit])
 THROW 51195,N'Dữ liệu copy không khớp: writing.module_topic_audit.',1;
GO
-- Copy toàn bộ dòng tnenglish_writing.dbo.module_topics, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'writing.module_topics')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [writing].[module_topics] ON;
INSERT [writing].[module_topics]([id],[name],[name_en],[slug],[description],[is_active],[topic_version]) SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version] FROM [tnenglish_writing].[dbo].[module_topics] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [writing].[module_topics] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_writing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_writing.dbo.module_topics'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_writing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_writing.dbo.module_topics'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [writing].[module_topics]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''writing.module_topics'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [writing].[module_topics])<>(SELECT COUNT_BIG(*) FROM [tnenglish_writing].[dbo].[module_topics])
 OR EXISTS(SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version] FROM [writing].[module_topics] EXCEPT SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version] FROM [tnenglish_writing].[dbo].[module_topics])
 OR EXISTS(SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version] FROM [tnenglish_writing].[dbo].[module_topics] EXCEPT SELECT [id],[name],[name_en],[slug],[description],[is_active],[topic_version] FROM [writing].[module_topics])
 THROW 51195,N'Dữ liệu copy không khớp: writing.module_topics.',1;
GO
-- Copy toàn bộ dòng tnenglish_writing.dbo.writing_content_audit, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'writing.writing_content_audit')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [writing].[writing_content_audit] ON;
INSERT [writing].[writing_content_audit]([id],[actor],[lesson_id],[action],[revision],[reason],[created_at]) SELECT [id],[actor],[lesson_id],[action],[revision],[reason],[created_at] FROM [tnenglish_writing].[dbo].[writing_content_audit] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [writing].[writing_content_audit] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_writing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_writing.dbo.writing_content_audit'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_writing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_writing.dbo.writing_content_audit'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [writing].[writing_content_audit]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''writing.writing_content_audit'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_content_audit])<>(SELECT COUNT_BIG(*) FROM [tnenglish_writing].[dbo].[writing_content_audit])
 OR EXISTS(SELECT [id],[actor],[lesson_id],[action],[revision],[reason],[created_at] FROM [writing].[writing_content_audit] EXCEPT SELECT [id],[actor],[lesson_id],[action],[revision],[reason],[created_at] FROM [tnenglish_writing].[dbo].[writing_content_audit])
 OR EXISTS(SELECT [id],[actor],[lesson_id],[action],[revision],[reason],[created_at] FROM [tnenglish_writing].[dbo].[writing_content_audit] EXCEPT SELECT [id],[actor],[lesson_id],[action],[revision],[reason],[created_at] FROM [writing].[writing_content_audit])
 THROW 51195,N'Dữ liệu copy không khớp: writing.writing_content_audit.',1;
GO
-- Copy toàn bộ dòng tnenglish_writing.dbo.writing_evaluation_results, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'writing.writing_evaluation_results')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [writing].[writing_evaluation_results] ON;
INSERT [writing].[writing_evaluation_results]([evaluation_id],[outcome],[task_score],[organisation_score],[vocabulary_score],[grammar_score],[practice_score],[report_json],[created_at]) SELECT [evaluation_id],[outcome],[task_score],[organisation_score],[vocabulary_score],[grammar_score],[practice_score],[report_json],[created_at] FROM [tnenglish_writing].[dbo].[writing_evaluation_results] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [writing].[writing_evaluation_results] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_writing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_writing.dbo.writing_evaluation_results'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_writing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_writing.dbo.writing_evaluation_results'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [writing].[writing_evaluation_results]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''writing.writing_evaluation_results'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_evaluation_results])<>(SELECT COUNT_BIG(*) FROM [tnenglish_writing].[dbo].[writing_evaluation_results])
 OR EXISTS(SELECT [evaluation_id],[outcome],[task_score],[organisation_score],[vocabulary_score],[grammar_score],[practice_score],[report_json],[created_at] FROM [writing].[writing_evaluation_results] EXCEPT SELECT [evaluation_id],[outcome],[task_score],[organisation_score],[vocabulary_score],[grammar_score],[practice_score],[report_json],[created_at] FROM [tnenglish_writing].[dbo].[writing_evaluation_results])
 OR EXISTS(SELECT [evaluation_id],[outcome],[task_score],[organisation_score],[vocabulary_score],[grammar_score],[practice_score],[report_json],[created_at] FROM [tnenglish_writing].[dbo].[writing_evaluation_results] EXCEPT SELECT [evaluation_id],[outcome],[task_score],[organisation_score],[vocabulary_score],[grammar_score],[practice_score],[report_json],[created_at] FROM [writing].[writing_evaluation_results])
 THROW 51195,N'Dữ liệu copy không khớp: writing.writing_evaluation_results.',1;
GO
-- Copy toàn bộ dòng tnenglish_writing.dbo.writing_evaluations, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'writing.writing_evaluations')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [writing].[writing_evaluations] ON;
INSERT [writing].[writing_evaluations]([id],[submission_id],[user_id],[sequence],[state],[is_retry],[quota_date],[config_hash],[model],[prompt_version],[claim_token],[lease_until],[dispatched_at],[completed_at],[error_code],[reservation_state],[usage_state],[input_tokens],[output_tokens],[created_at],[ai_connection_id]) SELECT [id],[submission_id],[user_id],[sequence],[state],[is_retry],[quota_date],[config_hash],[model],[prompt_version],[claim_token],[lease_until],[dispatched_at],[completed_at],[error_code],[reservation_state],[usage_state],[input_tokens],[output_tokens],[created_at],[ai_connection_id] FROM [tnenglish_writing].[dbo].[writing_evaluations] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [writing].[writing_evaluations] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_writing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_writing.dbo.writing_evaluations'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_writing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_writing.dbo.writing_evaluations'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [writing].[writing_evaluations]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''writing.writing_evaluations'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_evaluations])<>(SELECT COUNT_BIG(*) FROM [tnenglish_writing].[dbo].[writing_evaluations])
 OR EXISTS(SELECT [id],[submission_id],[user_id],[sequence],[state],[is_retry],[quota_date],[config_hash],[model],[prompt_version],[claim_token],[lease_until],[dispatched_at],[completed_at],[error_code],[reservation_state],[usage_state],[input_tokens],[output_tokens],[created_at],[ai_connection_id] FROM [writing].[writing_evaluations] EXCEPT SELECT [id],[submission_id],[user_id],[sequence],[state],[is_retry],[quota_date],[config_hash],[model],[prompt_version],[claim_token],[lease_until],[dispatched_at],[completed_at],[error_code],[reservation_state],[usage_state],[input_tokens],[output_tokens],[created_at],[ai_connection_id] FROM [tnenglish_writing].[dbo].[writing_evaluations])
 OR EXISTS(SELECT [id],[submission_id],[user_id],[sequence],[state],[is_retry],[quota_date],[config_hash],[model],[prompt_version],[claim_token],[lease_until],[dispatched_at],[completed_at],[error_code],[reservation_state],[usage_state],[input_tokens],[output_tokens],[created_at],[ai_connection_id] FROM [tnenglish_writing].[dbo].[writing_evaluations] EXCEPT SELECT [id],[submission_id],[user_id],[sequence],[state],[is_retry],[quota_date],[config_hash],[model],[prompt_version],[claim_token],[lease_until],[dispatched_at],[completed_at],[error_code],[reservation_state],[usage_state],[input_tokens],[output_tokens],[created_at],[ai_connection_id] FROM [writing].[writing_evaluations])
 THROW 51195,N'Dữ liệu copy không khớp: writing.writing_evaluations.',1;
GO
-- Copy toàn bộ dòng tnenglish_writing.dbo.writing_lesson_versions, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'writing.writing_lesson_versions')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [writing].[writing_lesson_versions] ON;
INSERT [writing].[writing_lesson_versions]([id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at]) SELECT [id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at] FROM [tnenglish_writing].[dbo].[writing_lesson_versions] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [writing].[writing_lesson_versions] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_writing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_writing.dbo.writing_lesson_versions'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_writing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_writing.dbo.writing_lesson_versions'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [writing].[writing_lesson_versions]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''writing.writing_lesson_versions'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_lesson_versions])<>(SELECT COUNT_BIG(*) FROM [tnenglish_writing].[dbo].[writing_lesson_versions])
 OR EXISTS(SELECT [id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at] FROM [writing].[writing_lesson_versions] EXCEPT SELECT [id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at] FROM [tnenglish_writing].[dbo].[writing_lesson_versions])
 OR EXISTS(SELECT [id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at] FROM [tnenglish_writing].[dbo].[writing_lesson_versions] EXCEPT SELECT [id],[lesson_id],[version_number],[state],[title],[level],[task_type],[category_id],[document_json],[row_revision],[published_at] FROM [writing].[writing_lesson_versions])
 THROW 51195,N'Dữ liệu copy không khớp: writing.writing_lesson_versions.',1;
GO
-- Copy toàn bộ dòng tnenglish_writing.dbo.writing_lessons, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'writing.writing_lessons')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [writing].[writing_lessons] ON;
INSERT [writing].[writing_lessons]([id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at]) SELECT [id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at] FROM [tnenglish_writing].[dbo].[writing_lessons] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [writing].[writing_lessons] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_writing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_writing.dbo.writing_lessons'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_writing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_writing.dbo.writing_lessons'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [writing].[writing_lessons]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''writing.writing_lessons'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_lessons])<>(SELECT COUNT_BIG(*) FROM [tnenglish_writing].[dbo].[writing_lessons])
 OR EXISTS(SELECT [id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at] FROM [writing].[writing_lessons] EXCEPT SELECT [id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at] FROM [tnenglish_writing].[dbo].[writing_lessons])
 OR EXISTS(SELECT [id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at] FROM [tnenglish_writing].[dbo].[writing_lessons] EXCEPT SELECT [id],[lifecycle],[published_version_id],[access_blocked],[row_revision],[created_at],[updated_at] FROM [writing].[writing_lessons])
 THROW 51195,N'Dữ liệu copy không khớp: writing.writing_lessons.',1;
GO
-- Copy toàn bộ dòng tnenglish_writing.dbo.writing_operations, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'writing.writing_operations')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [writing].[writing_operations] ON;
INSERT [writing].[writing_operations]([user_id],[action],[resource_id],[operation_key],[request_hash],[receipt_json],[created_at]) SELECT [user_id],[action],[resource_id],[operation_key],[request_hash],[receipt_json],[created_at] FROM [tnenglish_writing].[dbo].[writing_operations] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [writing].[writing_operations] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_writing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_writing.dbo.writing_operations'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_writing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_writing.dbo.writing_operations'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [writing].[writing_operations]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''writing.writing_operations'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_operations])<>(SELECT COUNT_BIG(*) FROM [tnenglish_writing].[dbo].[writing_operations])
 OR EXISTS(SELECT [user_id],[action],[resource_id],[operation_key],[request_hash],[receipt_json],[created_at] FROM [writing].[writing_operations] EXCEPT SELECT [user_id],[action],[resource_id],[operation_key],[request_hash],[receipt_json],[created_at] FROM [tnenglish_writing].[dbo].[writing_operations])
 OR EXISTS(SELECT [user_id],[action],[resource_id],[operation_key],[request_hash],[receipt_json],[created_at] FROM [tnenglish_writing].[dbo].[writing_operations] EXCEPT SELECT [user_id],[action],[resource_id],[operation_key],[request_hash],[receipt_json],[created_at] FROM [writing].[writing_operations])
 THROW 51195,N'Dữ liệu copy không khớp: writing.writing_operations.',1;
GO
-- Copy toàn bộ dòng tnenglish_writing.dbo.writing_submissions, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'writing.writing_submissions')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [writing].[writing_submissions] ON;
INSERT [writing].[writing_submissions]([id],[work_id],[sequence],[submitted_text],[text_hash],[word_count],[segments_json],[policy_version],[submitted_at]) SELECT [id],[work_id],[sequence],[submitted_text],[text_hash],[word_count],[segments_json],[policy_version],[submitted_at] FROM [tnenglish_writing].[dbo].[writing_submissions] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [writing].[writing_submissions] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_writing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_writing.dbo.writing_submissions'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_writing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_writing.dbo.writing_submissions'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [writing].[writing_submissions]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''writing.writing_submissions'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_submissions])<>(SELECT COUNT_BIG(*) FROM [tnenglish_writing].[dbo].[writing_submissions])
 OR EXISTS(SELECT [id],[work_id],[sequence],[submitted_text],[text_hash],[word_count],[segments_json],[policy_version],[submitted_at] FROM [writing].[writing_submissions] EXCEPT SELECT [id],[work_id],[sequence],[submitted_text],[text_hash],[word_count],[segments_json],[policy_version],[submitted_at] FROM [tnenglish_writing].[dbo].[writing_submissions])
 OR EXISTS(SELECT [id],[work_id],[sequence],[submitted_text],[text_hash],[word_count],[segments_json],[policy_version],[submitted_at] FROM [tnenglish_writing].[dbo].[writing_submissions] EXCEPT SELECT [id],[work_id],[sequence],[submitted_text],[text_hash],[word_count],[segments_json],[policy_version],[submitted_at] FROM [writing].[writing_submissions])
 THROW 51195,N'Dữ liệu copy không khớp: writing.writing_submissions.',1;
GO
-- Copy toàn bộ dòng tnenglish_writing.dbo.writing_task_type_audit, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'writing.writing_task_type_audit')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [writing].[writing_task_type_audit] ON;
INSERT [writing].[writing_task_type_audit]([id],[type_id],[actor],[action],[revision],[document_json],[created_at]) SELECT [id],[type_id],[actor],[action],[revision],[document_json],[created_at] FROM [tnenglish_writing].[dbo].[writing_task_type_audit] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [writing].[writing_task_type_audit] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_writing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_writing.dbo.writing_task_type_audit'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_writing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_writing.dbo.writing_task_type_audit'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [writing].[writing_task_type_audit]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''writing.writing_task_type_audit'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_task_type_audit])<>(SELECT COUNT_BIG(*) FROM [tnenglish_writing].[dbo].[writing_task_type_audit])
 OR EXISTS(SELECT [id],[type_id],[actor],[action],[revision],[document_json],[created_at] FROM [writing].[writing_task_type_audit] EXCEPT SELECT [id],[type_id],[actor],[action],[revision],[document_json],[created_at] FROM [tnenglish_writing].[dbo].[writing_task_type_audit])
 OR EXISTS(SELECT [id],[type_id],[actor],[action],[revision],[document_json],[created_at] FROM [tnenglish_writing].[dbo].[writing_task_type_audit] EXCEPT SELECT [id],[type_id],[actor],[action],[revision],[document_json],[created_at] FROM [writing].[writing_task_type_audit])
 THROW 51195,N'Dữ liệu copy không khớp: writing.writing_task_type_audit.',1;
GO
-- Copy toàn bộ dòng tnenglish_writing.dbo.writing_task_types, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'writing.writing_task_types')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [writing].[writing_task_types] ON;
INSERT [writing].[writing_task_types]([id],[code],[name_vi],[name_en],[description_vi],[description_en],[sort_order],[active],[row_revision],[created_at],[updated_at]) SELECT [id],[code],[name_vi],[name_en],[description_vi],[description_en],[sort_order],[active],[row_revision],[created_at],[updated_at] FROM [tnenglish_writing].[dbo].[writing_task_types] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [writing].[writing_task_types] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_writing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_writing.dbo.writing_task_types'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_writing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_writing.dbo.writing_task_types'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [writing].[writing_task_types]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''writing.writing_task_types'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_task_types])<>(SELECT COUNT_BIG(*) FROM [tnenglish_writing].[dbo].[writing_task_types])
 OR EXISTS(SELECT [id],[code],[name_vi],[name_en],[description_vi],[description_en],[sort_order],[active],[row_revision],[created_at],[updated_at] FROM [writing].[writing_task_types] EXCEPT SELECT [id],[code],[name_vi],[name_en],[description_vi],[description_en],[sort_order],[active],[row_revision],[created_at],[updated_at] FROM [tnenglish_writing].[dbo].[writing_task_types])
 OR EXISTS(SELECT [id],[code],[name_vi],[name_en],[description_vi],[description_en],[sort_order],[active],[row_revision],[created_at],[updated_at] FROM [tnenglish_writing].[dbo].[writing_task_types] EXCEPT SELECT [id],[code],[name_vi],[name_en],[description_vi],[description_en],[sort_order],[active],[row_revision],[created_at],[updated_at] FROM [writing].[writing_task_types])
 THROW 51195,N'Dữ liệu copy không khớp: writing.writing_task_types.',1;
GO
-- Copy toàn bộ dòng tnenglish_writing.dbo.writing_works, không lọc lịch sử/người dùng hoặc tự sinh ID mới.
DECLARE @identity bit=CASE WHEN EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(N'writing.writing_works')) THEN 1 ELSE 0 END;
IF @identity=1 SET IDENTITY_INSERT [writing].[writing_works] ON;
INSERT [writing].[writing_works]([id],[user_id],[lesson_id],[version_id],[lifecycle],[mode],[active_edit_ref],[draft_text],[draft_hash],[row_revision],[created_at],[updated_at]) SELECT [id],[user_id],[lesson_id],[version_id],[lifecycle],[mode],[active_edit_ref],[draft_text],[draft_hash],[row_revision],[created_at],[updated_at] FROM [tnenglish_writing].[dbo].[writing_works] WITH(HOLDLOCK);
IF @identity=1
BEGIN
 SET IDENTITY_INSERT [writing].[writing_works] OFF;
 DECLARE @last numeric(38,0)=(SELECT CONVERT(numeric(38,0),last_value) FROM [tnenglish_writing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_writing.dbo.writing_works'));
 -- Giữ identity high-water và next value, kể cả bảng nguồn đã xóa hết dòng.
 IF @last IS NOT NULL
 BEGIN
  DECLARE @increment numeric(38,0)=(SELECT CONVERT(numeric(38,0),increment_value) FROM [tnenglish_writing].sys.identity_columns WHERE object_id=OBJECT_ID(N'tnenglish_writing.dbo.writing_works'));
  -- Target mới chưa từng có dòng dùng reseed làm giá trị đầu tiên, không tự cộng increment.
  DECLARE @nextBase numeric(38,0)=CASE WHEN EXISTS(SELECT 1 FROM [writing].[writing_works]) THEN @last ELSE @last+@increment END;
  DECLARE @reseed nvarchar(max)=N'DBCC CHECKIDENT (N''writing.writing_works'', RESEED, '+CONVERT(nvarchar(50),@nextBase)+N') WITH NO_INFOMSGS';
  EXEC sys.sp_executesql @reseed;
 END;
END;
-- Đếm và đối chiếu hai chiều từng giá trị trước khi công nhận copy thành công.
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_works])<>(SELECT COUNT_BIG(*) FROM [tnenglish_writing].[dbo].[writing_works])
 OR EXISTS(SELECT [id],[user_id],[lesson_id],[version_id],[lifecycle],[mode],[active_edit_ref],[draft_text],[draft_hash],[row_revision],[created_at],[updated_at] FROM [writing].[writing_works] EXCEPT SELECT [id],[user_id],[lesson_id],[version_id],[lifecycle],[mode],[active_edit_ref],[draft_text],[draft_hash],[row_revision],[created_at],[updated_at] FROM [tnenglish_writing].[dbo].[writing_works])
 OR EXISTS(SELECT [id],[user_id],[lesson_id],[version_id],[lifecycle],[mode],[active_edit_ref],[draft_text],[draft_hash],[row_revision],[created_at],[updated_at] FROM [tnenglish_writing].[dbo].[writing_works] EXCEPT SELECT [id],[user_id],[lesson_id],[version_id],[lifecycle],[mode],[active_edit_ref],[draft_text],[draft_hash],[row_revision],[created_at],[updated_at] FROM [writing].[writing_works])
 THROW 51195,N'Dữ liệu copy không khớp: writing.writing_works.',1;
GO
-- Khôi phục và xác minh FK/CHECK target reading.module_topic_audit.
ALTER TABLE [reading].[module_topic_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target reading.module_topics.
ALTER TABLE [reading].[module_topics] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target reading.reading_ai_explanations.
ALTER TABLE [reading].[reading_ai_explanations] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target reading.reading_ai_usage.
ALTER TABLE [reading].[reading_ai_usage] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target reading.reading_attempt_answers.
ALTER TABLE [reading].[reading_attempt_answers] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target reading.reading_attempt_results.
ALTER TABLE [reading].[reading_attempt_results] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target reading.reading_attempts.
ALTER TABLE [reading].[reading_attempts] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target reading.reading_content_audit.
ALTER TABLE [reading].[reading_content_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target reading.reading_lesson_versions.
ALTER TABLE [reading].[reading_lesson_versions] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target reading.reading_lessons.
ALTER TABLE [reading].[reading_lessons] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target reading.reading_operations.
ALTER TABLE [reading].[reading_operations] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target writing.module_topic_audit.
ALTER TABLE [writing].[module_topic_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target writing.module_topics.
ALTER TABLE [writing].[module_topics] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target writing.writing_content_audit.
ALTER TABLE [writing].[writing_content_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target writing.writing_evaluation_results.
ALTER TABLE [writing].[writing_evaluation_results] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target writing.writing_evaluations.
ALTER TABLE [writing].[writing_evaluations] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target writing.writing_lesson_versions.
ALTER TABLE [writing].[writing_lesson_versions] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target writing.writing_lessons.
ALTER TABLE [writing].[writing_lessons] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target writing.writing_operations.
ALTER TABLE [writing].[writing_operations] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target writing.writing_submissions.
ALTER TABLE [writing].[writing_submissions] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target writing.writing_task_type_audit.
ALTER TABLE [writing].[writing_task_type_audit] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target writing.writing_task_types.
ALTER TABLE [writing].[writing_task_types] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Khôi phục và xác minh FK/CHECK target writing.writing_works.
ALTER TABLE [writing].[writing_works] WITH CHECK CHECK CONSTRAINT ALL;
GO
-- Marker migration riêng, KHÔNG giả danh clean bootstrap v5.
CREATE TABLE dbo.service_database_migration(migration_id int NOT NULL PRIMARY KEY,status varchar(20) NOT NULL,completed_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME());
INSERT dbo.service_database_migration(migration_id,status) VALUES(195,'COPIED_VERIFIED');
GO
-- Kiểm tra trạng thái constraint/index cuối trên cả hai target trước COMMIT.
IF EXISTS(SELECT 1 FROM [tnenglish_listening].sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1)
 OR EXISTS(SELECT 1 FROM [tnenglish_listening].sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1)
 OR EXISTS(SELECT 1 FROM [tnenglish_listening].sys.indexes WHERE is_disabled=1 OR is_hypothetical=1)
 OR EXISTS(SELECT 1 FROM [tnenglish_literacy].sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1)
 OR EXISTS(SELECT 1 FROM [tnenglish_literacy].sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1)
 OR EXISTS(SELECT 1 FROM [tnenglish_literacy].sys.indexes WHERE is_disabled=1 OR is_hypothetical=1)
 THROW 51195,N'Constraint/index target không hợp lệ; rollback copy.',1;
-- Hai trigger Writing phải đang bật trước COMMIT, không bỏ protection của DB nguồn.
IF (SELECT COUNT(*) FROM [tnenglish_literacy].sys.triggers t
 JOIN [tnenglish_literacy].sys.objects o ON o.object_id=t.object_id
 JOIN [tnenglish_literacy].sys.schemas s ON s.schema_id=o.schema_id
 WHERE s.name=N'writing' AND t.name IN(N'writing_submission_immutable',N'writing_version_immutable') AND t.is_disabled=0)<>2
 THROW 51195,N'Thiếu trigger Writing bất biến ở target.',1;
DROP TABLE #local_migration_tables;
-- Chốt copy hai DB cùng transaction, không tự đổi cấu hình/deploy hay xóa bốn DB nguồn.
COMMIT TRANSACTION;
USE [master];
SELECT N'LOCAL_195_COPIED_VERIFIED_NOT_CUT_OVER' AS migration_status,
 N'Giữ nguồn ngừng ghi cho đến quyết định cutover hoặc rollback riêng của operator.' AS next_action;
GO
