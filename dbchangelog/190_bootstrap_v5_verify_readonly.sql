-- 190 - Xác minh CHỈ ĐỌC bootstrap v5 trên SQL Server mới, trước khi bật writer.
-- Không áp dụng cho DB đã học/nhập dữ liệu. Không xuất nội dung người dùng/secret.
-- Rollback: không cần, chỉ SELECT/biến/con trỏ của phiên.
:on error exit
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) AS server_name,
 CONVERT(nvarchar(128),SERVERPROPERTY('ProductVersion')) AS sql_version;
IF EXISTS(SELECT 1 FROM sys.databases WHERE name IN(N'tnenglish_dictation',N'tnenglish_shadowing',N'tnenglish_reading',N'tnenglish_writing'))
 THROW 51190,N'Fresh v5 không được có bốn DB kỹ năng cũ.',1;
GO
-- Kiểm tra tnenglish, không thay đổi trạng thái hoặc schema.
USE [tnenglish];
GO
IF (SELECT COUNT(*) FROM dbo.bootstrap_installation WHERE package_id=N'tnenglish-clean-20261203_v5' AND status=N'READY')<>1 THROW 51190,N'Marker v5 không đúng.',1;
IF (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation')<>22 THROW 51190,N'Số bảng v5 sai.',1;
IF (SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id WHERE t.is_ms_shipped=0 AND t.name<>N'bootstrap_installation')<>148 THROW 51190,N'Số cột v5 sai.',1;
-- Xác minh đúng schema và số seed bảng dbo.ai_allowance_adjustments.
IF OBJECT_ID(N'dbo.ai_allowance_adjustments',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_allowance_adjustments])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.ai_allowance_audit.
IF OBJECT_ID(N'dbo.ai_allowance_audit',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_allowance_audit])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.ai_allowance_baselines.
IF OBJECT_ID(N'dbo.ai_allowance_baselines',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_allowance_baselines])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.ai_allowance_policies.
IF OBJECT_ID(N'dbo.ai_allowance_policies',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_allowance_policies])<>10 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.ai_call_events.
IF OBJECT_ID(N'dbo.ai_call_events',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_call_events])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.ai_connection_versions.
IF OBJECT_ID(N'dbo.ai_connection_versions',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_connection_versions])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.ai_registry_audit.
IF OBJECT_ID(N'dbo.ai_registry_audit',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_registry_audit])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.ai_registry_mutex.
IF OBJECT_ID(N'dbo.ai_registry_mutex',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_registry_mutex])<>1 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.ai_runtime_heartbeats.
IF OBJECT_ID(N'dbo.ai_runtime_heartbeats',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_runtime_heartbeats])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.ai_task_bindings.
IF OBJECT_ID(N'dbo.ai_task_bindings',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_task_bindings])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.ai_voice_policies.
IF OBJECT_ID(N'dbo.ai_voice_policies',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_voice_policies])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.ai_voice_policy_audit.
IF OBJECT_ID(N'dbo.ai_voice_policy_audit',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_voice_policy_audit])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.ai_voice_samples.
IF OBJECT_ID(N'dbo.ai_voice_samples',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_voice_samples])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.categories.
IF OBJECT_ID(N'dbo.categories',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[categories])<>4 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.learning_active_sessions.
IF OBJECT_ID(N'dbo.learning_active_sessions',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[learning_active_sessions])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.learning_activity_cursors.
IF OBJECT_ID(N'dbo.learning_activity_cursors',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[learning_activity_cursors])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.learning_activity_windows.
IF OBJECT_ID(N'dbo.learning_activity_windows',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[learning_activity_windows])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.premium_payments.
IF OBJECT_ID(N'dbo.premium_payments',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[premium_payments])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.topic_audit.
IF OBJECT_ID(N'dbo.topic_audit',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[topic_audit])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.topic_revision.
IF OBJECT_ID(N'dbo.topic_revision',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[topic_revision])<>1 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.topics.
IF OBJECT_ID(N'dbo.topics',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[topics])<>5 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.user_daily_activities.
IF OBJECT_ID(N'dbo.user_daily_activities',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[user_daily_activities])<>0 THROW 51190,N'Seed không khớp v5.',1;
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.indexes WHERE is_disabled=1 OR is_hypothetical=1) THROW 51190,N'Constraint/index không hợp lệ.',1;
SELECT DB_NAME() AS database_name,22 AS application_tables,148 AS application_columns,21 AS seed_rows;
GO
-- Kiểm tra tnenglish_auth, không thay đổi trạng thái hoặc schema.
USE [tnenglish_auth];
GO
IF (SELECT COUNT(*) FROM dbo.bootstrap_installation WHERE package_id=N'tnenglish-clean-20261203_v5' AND status=N'READY')<>1 THROW 51190,N'Marker v5 không đúng.',1;
IF (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation')<>2 THROW 51190,N'Số bảng v5 sai.',1;
IF (SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id WHERE t.is_ms_shipped=0 AND t.name<>N'bootstrap_installation')<>28 THROW 51190,N'Số cột v5 sai.',1;
-- Xác minh đúng schema và số seed bảng dbo.refresh_token.
IF OBJECT_ID(N'dbo.refresh_token',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[refresh_token])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.users.
IF OBJECT_ID(N'dbo.users',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[users])<>0 THROW 51190,N'Seed không khớp v5.',1;
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.indexes WHERE is_disabled=1 OR is_hypothetical=1) THROW 51190,N'Constraint/index không hợp lệ.',1;
SELECT DB_NAME() AS database_name,2 AS application_tables,28 AS application_columns,0 AS seed_rows;
GO
-- Kiểm tra tnenglish_listening, không thay đổi trạng thái hoặc schema.
USE [tnenglish_listening];
GO
IF (SELECT COUNT(*) FROM dbo.bootstrap_installation WHERE package_id=N'tnenglish-clean-20261203_v5' AND status=N'READY')<>1 THROW 51190,N'Marker v5 không đúng.',1;
IF (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation')<>40 THROW 51190,N'Số bảng v5 sai.',1;
IF (SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id WHERE t.is_ms_shipped=0 AND t.name<>N'bootstrap_installation')<>312 THROW 51190,N'Số cột v5 sai.',1;
-- Xác minh đúng schema và số seed bảng dictation.audio_quality_reviews.
IF OBJECT_ID(N'dictation.audio_quality_reviews',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[audio_quality_reviews])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dictation.cefr_levels.
IF OBJECT_ID(N'dictation.cefr_levels',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[cefr_levels])<>6 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dictation.content_classification_audit.
IF OBJECT_ID(N'dictation.content_classification_audit',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[content_classification_audit])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dictation.content_classifications.
IF OBJECT_ID(N'dictation.content_classifications',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[content_classifications])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dictation.content_learning_goals.
IF OBJECT_ID(N'dictation.content_learning_goals',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[content_learning_goals])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dictation.dictation_lesson_topics.
IF OBJECT_ID(N'dictation.dictation_lesson_topics',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[dictation_lesson_topics])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dictation.dictation_lessons.
IF OBJECT_ID(N'dictation.dictation_lessons',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[dictation_lessons])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dictation.dictation_results.
IF OBJECT_ID(N'dictation.dictation_results',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[dictation_results])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dictation.dictation_runtime_settings.
IF OBJECT_ID(N'dictation.dictation_runtime_settings',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[dictation_runtime_settings])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dictation.dictation_sentences.
IF OBJECT_ID(N'dictation.dictation_sentences',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[dictation_sentences])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dictation.dictation_settings_audit.
IF OBJECT_ID(N'dictation.dictation_settings_audit',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[dictation_settings_audit])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dictation.learning_goals.
IF OBJECT_ID(N'dictation.learning_goals',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[learning_goals])<>5 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dictation.module_topic_audit.
IF OBJECT_ID(N'dictation.module_topic_audit',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[module_topic_audit])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dictation.module_topics.
IF OBJECT_ID(N'dictation.module_topics',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[module_topics])<>3 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dictation.practice_content_links.
IF OBJECT_ID(N'dictation.practice_content_links',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[practice_content_links])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dictation.practice_content_mutex.
IF OBJECT_ID(N'dictation.practice_content_mutex',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[practice_content_mutex])<>1 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dictation.practice_content_versions.
IF OBJECT_ID(N'dictation.practice_content_versions',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[practice_content_versions])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dictation.topic_sync_state.
IF OBJECT_ID(N'dictation.topic_sync_state',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[topic_sync_state])<>1 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dictation.topics.
IF OBJECT_ID(N'dictation.topics',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[topics])<>1 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng shadowing.audio_quality_reviews.
IF OBJECT_ID(N'shadowing.audio_quality_reviews',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[audio_quality_reviews])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng shadowing.cefr_levels.
IF OBJECT_ID(N'shadowing.cefr_levels',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[cefr_levels])<>6 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng shadowing.content_classification_audit.
IF OBJECT_ID(N'shadowing.content_classification_audit',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[content_classification_audit])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng shadowing.content_classifications.
IF OBJECT_ID(N'shadowing.content_classifications',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[content_classifications])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng shadowing.content_learning_goals.
IF OBJECT_ID(N'shadowing.content_learning_goals',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[content_learning_goals])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng shadowing.learning_goals.
IF OBJECT_ID(N'shadowing.learning_goals',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[learning_goals])<>5 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng shadowing.module_topic_audit.
IF OBJECT_ID(N'shadowing.module_topic_audit',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[module_topic_audit])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng shadowing.module_topics.
IF OBJECT_ID(N'shadowing.module_topics',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[module_topics])<>2 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng shadowing.personal_media.
IF OBJECT_ID(N'shadowing.personal_media',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[personal_media])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng shadowing.personal_media_attempts.
IF OBJECT_ID(N'shadowing.personal_media_attempts',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[personal_media_attempts])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng shadowing.personal_media_operations.
IF OBJECT_ID(N'shadowing.personal_media_operations',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[personal_media_operations])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng shadowing.personal_media_progress.
IF OBJECT_ID(N'shadowing.personal_media_progress',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[personal_media_progress])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng shadowing.personal_media_tickets.
IF OBJECT_ID(N'shadowing.personal_media_tickets',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[personal_media_tickets])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng shadowing.personal_media_usage.
IF OBJECT_ID(N'shadowing.personal_media_usage',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[personal_media_usage])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng shadowing.personal_media_versions.
IF OBJECT_ID(N'shadowing.personal_media_versions',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[personal_media_versions])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng shadowing.shadowing_attempts.
IF OBJECT_ID(N'shadowing.shadowing_attempts',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[shadowing_attempts])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng shadowing.shadowing_catalog_audit.
IF OBJECT_ID(N'shadowing.shadowing_catalog_audit',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[shadowing_catalog_audit])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng shadowing.shadowing_lessons.
IF OBJECT_ID(N'shadowing.shadowing_lessons',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[shadowing_lessons])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng shadowing.shadowing_runtime_settings.
IF OBJECT_ID(N'shadowing.shadowing_runtime_settings',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[shadowing_runtime_settings])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng shadowing.shadowing_sentences.
IF OBJECT_ID(N'shadowing.shadowing_sentences',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[shadowing_sentences])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng shadowing.shadowing_settings_audit.
IF OBJECT_ID(N'shadowing.shadowing_settings_audit',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[shadowing_settings_audit])<>0 THROW 51190,N'Seed không khớp v5.',1;
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.indexes WHERE is_disabled=1 OR is_hypothetical=1) THROW 51190,N'Constraint/index không hợp lệ.',1;
SELECT DB_NAME() AS database_name,40 AS application_tables,312 AS application_columns,30 AS seed_rows;
GO
-- Kiểm tra tnenglish_vocabulary, không thay đổi trạng thái hoặc schema.
USE [tnenglish_vocabulary];
GO
IF (SELECT COUNT(*) FROM dbo.bootstrap_installation WHERE package_id=N'tnenglish-clean-20261203_v5' AND status=N'READY')<>1 THROW 51190,N'Marker v5 không đúng.',1;
IF (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation')<>29 THROW 51190,N'Số bảng v5 sai.',1;
IF (SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id WHERE t.is_ms_shipped=0 AND t.name<>N'bootstrap_installation')<>263 THROW 51190,N'Số cột v5 sai.',1;
-- Xác minh đúng schema và số seed bảng dbo.categories.
IF OBJECT_ID(N'dbo.categories',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[categories])<>8 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.cefr_levels.
IF OBJECT_ID(N'dbo.cefr_levels',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[cefr_levels])<>6 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.content_classification_audit.
IF OBJECT_ID(N'dbo.content_classification_audit',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[content_classification_audit])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.content_classifications.
IF OBJECT_ID(N'dbo.content_classifications',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[content_classifications])<>8 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.content_learning_goals.
IF OBJECT_ID(N'dbo.content_learning_goals',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[content_learning_goals])<>9 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.learning_goals.
IF OBJECT_ID(N'dbo.learning_goals',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[learning_goals])<>5 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.module_topic_audit.
IF OBJECT_ID(N'dbo.module_topic_audit',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[module_topic_audit])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.module_topics.
IF OBJECT_ID(N'dbo.module_topics',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[module_topics])<>2 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.topic_sync_state.
IF OBJECT_ID(N'dbo.topic_sync_state',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[topic_sync_state])<>1 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.topics.
IF OBJECT_ID(N'dbo.topics',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[topics])<>1 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.user_saved_words.
IF OBJECT_ID(N'dbo.user_saved_words',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[user_saved_words])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.user_vocabulary_progress.
IF OBJECT_ID(N'dbo.user_vocabulary_progress',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[user_vocabulary_progress])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.user_word_set_members.
IF OBJECT_ID(N'dbo.user_word_set_members',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[user_word_set_members])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.user_word_sets.
IF OBJECT_ID(N'dbo.user_word_sets',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[user_word_sets])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.vocabularies.
IF OBJECT_ID(N'dbo.vocabularies',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabularies])<>8223 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.vocabulary_category_source_map.
IF OBJECT_ID(N'dbo.vocabulary_category_source_map',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_category_source_map])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.vocabulary_collection_topics.
IF OBJECT_ID(N'dbo.vocabulary_collection_topics',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_collection_topics])<>1 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.vocabulary_context_reading.
IF OBJECT_ID(N'dbo.vocabulary_context_reading',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_context_reading])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.vocabulary_context_reading_guard.
IF OBJECT_ID(N'dbo.vocabulary_context_reading_guard',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_context_reading_guard])<>1 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.vocabulary_context_reading_settings.
IF OBJECT_ID(N'dbo.vocabulary_context_reading_settings',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_context_reading_settings])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.vocabulary_media_assets.
IF OBJECT_ID(N'dbo.vocabulary_media_assets',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_media_assets])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.vocabulary_outbox.
IF OBJECT_ID(N'dbo.vocabulary_outbox',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_outbox])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.vocabulary_practice_events.
IF OBJECT_ID(N'dbo.vocabulary_practice_events',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_practice_events])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.vocabulary_practice_sessions.
IF OBJECT_ID(N'dbo.vocabulary_practice_sessions',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_practice_sessions])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.vocabulary_review_logs.
IF OBJECT_ID(N'dbo.vocabulary_review_logs',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_review_logs])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.vocabulary_session_items.
IF OBJECT_ID(N'dbo.vocabulary_session_items',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_session_items])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.vocabulary_set_categories.
IF OBJECT_ID(N'dbo.vocabulary_set_categories',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_set_categories])<>8 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.vocabulary_sets.
IF OBJECT_ID(N'dbo.vocabulary_sets',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_sets])<>8 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.word_sets.
IF OBJECT_ID(N'dbo.word_sets',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[word_sets])<>443 THROW 51190,N'Seed không khớp v5.',1;
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.indexes WHERE is_disabled=1 OR is_hypothetical=1) THROW 51190,N'Constraint/index không hợp lệ.',1;
SELECT DB_NAME() AS database_name,29 AS application_tables,263 AS application_columns,8724 AS seed_rows;
GO
-- Kiểm tra tnenglish_speaking, không thay đổi trạng thái hoặc schema.
USE [tnenglish_speaking];
GO
IF (SELECT COUNT(*) FROM dbo.bootstrap_installation WHERE package_id=N'tnenglish-clean-20261203_v5' AND status=N'READY')<>1 THROW 51190,N'Marker v5 không đúng.',1;
IF (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation')<>23 THROW 51190,N'Số bảng v5 sai.',1;
IF (SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id WHERE t.is_ms_shipped=0 AND t.name<>N'bootstrap_installation')<>240 THROW 51190,N'Số cột v5 sai.',1;
-- Xác minh đúng schema và số seed bảng dbo.cefr_levels.
IF OBJECT_ID(N'dbo.cefr_levels',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[cefr_levels])<>6 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.content_classification_audit.
IF OBJECT_ID(N'dbo.content_classification_audit',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[content_classification_audit])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.content_classifications.
IF OBJECT_ID(N'dbo.content_classifications',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[content_classifications])<>8 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.content_learning_goals.
IF OBJECT_ID(N'dbo.content_learning_goals',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[content_learning_goals])<>11 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.learning_goals.
IF OBJECT_ID(N'dbo.learning_goals',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[learning_goals])<>5 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.module_topic_audit.
IF OBJECT_ID(N'dbo.module_topic_audit',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[module_topic_audit])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.module_topics.
IF OBJECT_ID(N'dbo.module_topics',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[module_topics])<>5 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.speaking_active_slots.
IF OBJECT_ID(N'dbo.speaking_active_slots',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_active_slots])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.speaking_admin_audit.
IF OBJECT_ID(N'dbo.speaking_admin_audit',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_admin_audit])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.speaking_answer_claims.
IF OBJECT_ID(N'dbo.speaking_answer_claims',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_answer_claims])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.speaking_connections.
IF OBJECT_ID(N'dbo.speaking_connections',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_connections])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.speaking_event_receipts.
IF OBJECT_ID(N'dbo.speaking_event_receipts',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_event_receipts])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.speaking_outbox.
IF OBJECT_ID(N'dbo.speaking_outbox',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_outbox])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.speaking_provider_ledger.
IF OBJECT_ID(N'dbo.speaking_provider_ledger',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_provider_ledger])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.speaking_reports.
IF OBJECT_ID(N'dbo.speaking_reports',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_reports])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.speaking_reservations.
IF OBJECT_ID(N'dbo.speaking_reservations',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_reservations])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.speaking_runtime_settings.
IF OBJECT_ID(N'dbo.speaking_runtime_settings',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_runtime_settings])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.speaking_scenario_versions.
IF OBJECT_ID(N'dbo.speaking_scenario_versions',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_scenario_versions])<>8 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.speaking_scenarios.
IF OBJECT_ID(N'dbo.speaking_scenarios',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_scenarios])<>8 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.speaking_sessions.
IF OBJECT_ID(N'dbo.speaking_sessions',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_sessions])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.speaking_transcriptions.
IF OBJECT_ID(N'dbo.speaking_transcriptions',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_transcriptions])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.speaking_turns.
IF OBJECT_ID(N'dbo.speaking_turns',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_turns])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng dbo.speaking_usage_logs.
IF OBJECT_ID(N'dbo.speaking_usage_logs',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_usage_logs])<>0 THROW 51190,N'Seed không khớp v5.',1;
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.indexes WHERE is_disabled=1 OR is_hypothetical=1) THROW 51190,N'Constraint/index không hợp lệ.',1;
SELECT DB_NAME() AS database_name,23 AS application_tables,240 AS application_columns,51 AS seed_rows;
GO
-- Kiểm tra tnenglish_literacy, không thay đổi trạng thái hoặc schema.
USE [tnenglish_literacy];
GO
IF (SELECT COUNT(*) FROM dbo.bootstrap_installation WHERE package_id=N'tnenglish-clean-20261203_v5' AND status=N'READY')<>1 THROW 51190,N'Marker v5 không đúng.',1;
IF (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation')<>23 THROW 51190,N'Số bảng v5 sai.',1;
IF (SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id WHERE t.is_ms_shipped=0 AND t.name<>N'bootstrap_installation')<>205 THROW 51190,N'Số cột v5 sai.',1;
-- Xác minh đúng schema và số seed bảng reading.module_topic_audit.
IF OBJECT_ID(N'reading.module_topic_audit',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[module_topic_audit])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng reading.module_topics.
IF OBJECT_ID(N'reading.module_topics',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[module_topics])<>5 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng reading.reading_ai_explanations.
IF OBJECT_ID(N'reading.reading_ai_explanations',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_ai_explanations])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng reading.reading_ai_usage.
IF OBJECT_ID(N'reading.reading_ai_usage',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_ai_usage])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng reading.reading_attempt_answers.
IF OBJECT_ID(N'reading.reading_attempt_answers',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_attempt_answers])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng reading.reading_attempt_results.
IF OBJECT_ID(N'reading.reading_attempt_results',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_attempt_results])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng reading.reading_attempts.
IF OBJECT_ID(N'reading.reading_attempts',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_attempts])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng reading.reading_content_audit.
IF OBJECT_ID(N'reading.reading_content_audit',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_content_audit])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng reading.reading_lesson_versions.
IF OBJECT_ID(N'reading.reading_lesson_versions',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_lesson_versions])<>14 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng reading.reading_lessons.
IF OBJECT_ID(N'reading.reading_lessons',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_lessons])<>12 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng reading.reading_operations.
IF OBJECT_ID(N'reading.reading_operations',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_operations])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng writing.module_topic_audit.
IF OBJECT_ID(N'writing.module_topic_audit',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[module_topic_audit])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng writing.module_topics.
IF OBJECT_ID(N'writing.module_topics',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[module_topics])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng writing.writing_content_audit.
IF OBJECT_ID(N'writing.writing_content_audit',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_content_audit])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng writing.writing_evaluation_results.
IF OBJECT_ID(N'writing.writing_evaluation_results',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_evaluation_results])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng writing.writing_evaluations.
IF OBJECT_ID(N'writing.writing_evaluations',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_evaluations])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng writing.writing_lesson_versions.
IF OBJECT_ID(N'writing.writing_lesson_versions',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_lesson_versions])<>15 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng writing.writing_lessons.
IF OBJECT_ID(N'writing.writing_lessons',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_lessons])<>12 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng writing.writing_operations.
IF OBJECT_ID(N'writing.writing_operations',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_operations])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng writing.writing_submissions.
IF OBJECT_ID(N'writing.writing_submissions',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_submissions])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng writing.writing_task_type_audit.
IF OBJECT_ID(N'writing.writing_task_type_audit',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_task_type_audit])<>0 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng writing.writing_task_types.
IF OBJECT_ID(N'writing.writing_task_types',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_task_types])<>4 THROW 51190,N'Seed không khớp v5.',1;
-- Xác minh đúng schema và số seed bảng writing.writing_works.
IF OBJECT_ID(N'writing.writing_works',N'U') IS NULL THROW 51190,N'Thiếu bảng v5.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_works])<>0 THROW 51190,N'Seed không khớp v5.',1;
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.indexes WHERE is_disabled=1 OR is_hypothetical=1) THROW 51190,N'Constraint/index không hợp lệ.',1;
SELECT DB_NAME() AS database_name,23 AS application_tables,205 AS application_columns,62 AS seed_rows;
GO
SELECT N'VERIFIED_FRESH_V5' AS verification,N'6 databases / 139 tables / 1196 columns / 8888 seed rows' AS manifest_totals;
GO
