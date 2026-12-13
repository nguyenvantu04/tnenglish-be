-- 238 - Xác minh CHỈ ĐỌC fresh bootstrap v8 trước mọi writer.
-- Không dùng để xác nhận DB đã hoạt động. Không xuất secret/nội dung người dùng.
-- Rollback: không cần, chỉ đọc metadata và số dòng.
:on error exit
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
-- Kiểm tra metadata, constraint và seed sạch của tnenglish.
USE [tnenglish];
GO
IF NOT EXISTS(SELECT 1 FROM dbo.bootstrap_installation WHERE package_id=N'tnenglish-clean-20261210_v8' AND status=N'READY') THROW 51238,N'Marker v8 sai.',1;
IF (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation')<>22 THROW 51238,N'Số bảng v8 sai.',1;
IF (SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id WHERE t.is_ms_shipped=0 AND t.name<>N'bootstrap_installation')<>150 THROW 51238,N'Số cột v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[ai_allowance_adjustments].
IF OBJECT_ID(N'[dbo].[ai_allowance_adjustments]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_allowance_adjustments])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[ai_allowance_audit].
IF OBJECT_ID(N'[dbo].[ai_allowance_audit]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_allowance_audit])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[ai_allowance_baselines].
IF OBJECT_ID(N'[dbo].[ai_allowance_baselines]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_allowance_baselines])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[ai_allowance_policies].
IF OBJECT_ID(N'[dbo].[ai_allowance_policies]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_allowance_policies])<>10 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh chính xác năm seed Premium đã duyệt; Free vẫn kế thừa runtime.
IF EXISTS(SELECT 1 FROM (VALUES('speaking.practice',3600),('writing.grading',15),('reading.explanation',90),('vocabulary.context-reading',15),('vocabulary.word-lookup',60)) t(feature,daily_limit)
 LEFT JOIN dbo.ai_allowance_policies p ON p.feature=t.feature AND p.[plan]='PREMIUM'
 WHERE p.feature IS NULL OR p.daily_limit IS NULL OR p.daily_limit<>t.daily_limit OR p.revision<>1)
 THROW 51238,N'Seed hạn mức Premium v8 sai.',1;
IF (SELECT COUNT(*) FROM dbo.ai_allowance_policies WHERE [plan]='FREE' AND daily_limit IS NULL AND revision=0)<>5
 THROW 51238,N'Seed Free bị thay đổi.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[ai_call_events].
IF OBJECT_ID(N'[dbo].[ai_call_events]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_call_events])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[ai_connection_versions].
IF OBJECT_ID(N'[dbo].[ai_connection_versions]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_connection_versions])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[ai_registry_audit].
IF OBJECT_ID(N'[dbo].[ai_registry_audit]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_registry_audit])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[ai_registry_mutex].
IF OBJECT_ID(N'[dbo].[ai_registry_mutex]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_registry_mutex])<>1 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[ai_runtime_heartbeats].
IF OBJECT_ID(N'[dbo].[ai_runtime_heartbeats]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_runtime_heartbeats])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[ai_task_bindings].
IF OBJECT_ID(N'[dbo].[ai_task_bindings]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_task_bindings])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[ai_voice_policies].
IF OBJECT_ID(N'[dbo].[ai_voice_policies]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_voice_policies])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[ai_voice_policy_audit].
IF OBJECT_ID(N'[dbo].[ai_voice_policy_audit]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_voice_policy_audit])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[ai_voice_samples].
IF OBJECT_ID(N'[dbo].[ai_voice_samples]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[ai_voice_samples])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[categories].
IF OBJECT_ID(N'[dbo].[categories]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[categories])<>4 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[learning_active_sessions].
IF OBJECT_ID(N'[dbo].[learning_active_sessions]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[learning_active_sessions])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[learning_activity_cursors].
IF OBJECT_ID(N'[dbo].[learning_activity_cursors]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[learning_activity_cursors])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[learning_activity_windows].
IF OBJECT_ID(N'[dbo].[learning_activity_windows]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[learning_activity_windows])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[premium_payments].
IF OBJECT_ID(N'[dbo].[premium_payments]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[premium_payments])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[topic_audit].
IF OBJECT_ID(N'[dbo].[topic_audit]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[topic_audit])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[topic_revision].
IF OBJECT_ID(N'[dbo].[topic_revision]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[topic_revision])<>1 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[topics].
IF OBJECT_ID(N'[dbo].[topics]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[topics])<>5 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[user_daily_activities].
IF OBJECT_ID(N'[dbo].[user_daily_activities]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[user_daily_activities])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.indexes WHERE is_disabled=1 OR is_hypothetical=1) THROW 51238,N'Constraint/index chưa hợp lệ.',1;
SELECT DB_NAME() AS database_name,22 AS application_tables,150 AS application_columns,21 AS seed_rows;
GO
-- Kiểm tra metadata, constraint và seed sạch của tnenglish_auth.
USE [tnenglish_auth];
GO
IF NOT EXISTS(SELECT 1 FROM dbo.bootstrap_installation WHERE package_id=N'tnenglish-clean-20261210_v8' AND status=N'READY') THROW 51238,N'Marker v8 sai.',1;
IF (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation')<>3 THROW 51238,N'Số bảng v8 sai.',1;
IF (SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id WHERE t.is_ms_shipped=0 AND t.name<>N'bootstrap_installation')<>33 THROW 51238,N'Số cột v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[refresh_token].
IF OBJECT_ID(N'[dbo].[refresh_token]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[refresh_token])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[users].
IF OBJECT_ID(N'[dbo].[users]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[users])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[premium_grant_receipts].
IF OBJECT_ID(N'[dbo].[premium_grant_receipts]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[premium_grant_receipts])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.indexes WHERE is_disabled=1 OR is_hypothetical=1) THROW 51238,N'Constraint/index chưa hợp lệ.',1;
SELECT DB_NAME() AS database_name,3 AS application_tables,33 AS application_columns,0 AS seed_rows;
GO
-- Kiểm tra metadata, constraint và seed sạch của tnenglish_listening.
USE [tnenglish_listening];
GO
IF NOT EXISTS(SELECT 1 FROM dbo.bootstrap_installation WHERE package_id=N'tnenglish-clean-20261210_v8' AND status=N'READY') THROW 51238,N'Marker v8 sai.',1;
IF (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation')<>41 THROW 51238,N'Số bảng v8 sai.',1;
IF (SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id WHERE t.is_ms_shipped=0 AND t.name<>N'bootstrap_installation')<>316 THROW 51238,N'Số cột v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dictation].[audio_quality_reviews].
IF OBJECT_ID(N'[dictation].[audio_quality_reviews]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[audio_quality_reviews])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dictation].[cefr_levels].
IF OBJECT_ID(N'[dictation].[cefr_levels]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[cefr_levels])<>6 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dictation].[content_classification_audit].
IF OBJECT_ID(N'[dictation].[content_classification_audit]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[content_classification_audit])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dictation].[content_classifications].
IF OBJECT_ID(N'[dictation].[content_classifications]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[content_classifications])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dictation].[content_learning_goals].
IF OBJECT_ID(N'[dictation].[content_learning_goals]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[content_learning_goals])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dictation].[dictation_lesson_topics].
IF OBJECT_ID(N'[dictation].[dictation_lesson_topics]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[dictation_lesson_topics])<>9 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dictation].[dictation_lessons].
IF OBJECT_ID(N'[dictation].[dictation_lessons]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[dictation_lessons])<>9 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dictation].[dictation_results].
IF OBJECT_ID(N'[dictation].[dictation_results]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[dictation_results])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dictation].[dictation_runtime_settings].
IF OBJECT_ID(N'[dictation].[dictation_runtime_settings]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[dictation_runtime_settings])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dictation].[dictation_sentences].
IF OBJECT_ID(N'[dictation].[dictation_sentences]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[dictation_sentences])<>144 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dictation].[dictation_settings_audit].
IF OBJECT_ID(N'[dictation].[dictation_settings_audit]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[dictation_settings_audit])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dictation].[learning_goals].
IF OBJECT_ID(N'[dictation].[learning_goals]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[learning_goals])<>5 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dictation].[module_topic_audit].
IF OBJECT_ID(N'[dictation].[module_topic_audit]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[module_topic_audit])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dictation].[module_topics].
IF OBJECT_ID(N'[dictation].[module_topics]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[module_topics])<>4 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dictation].[practice_content_links].
IF OBJECT_ID(N'[dictation].[practice_content_links]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[practice_content_links])<>18 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dictation].[practice_content_mutex].
IF OBJECT_ID(N'[dictation].[practice_content_mutex]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[practice_content_mutex])<>1 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dictation].[practice_content_versions].
IF OBJECT_ID(N'[dictation].[practice_content_versions]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[practice_content_versions])<>9 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dictation].[topic_sync_state].
IF OBJECT_ID(N'[dictation].[topic_sync_state]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[topic_sync_state])<>1 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dictation].[topics].
IF OBJECT_ID(N'[dictation].[topics]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dictation].[topics])<>1 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [shadowing].[audio_quality_reviews].
IF OBJECT_ID(N'[shadowing].[audio_quality_reviews]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[audio_quality_reviews])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [shadowing].[cefr_levels].
IF OBJECT_ID(N'[shadowing].[cefr_levels]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[cefr_levels])<>6 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [shadowing].[content_classification_audit].
IF OBJECT_ID(N'[shadowing].[content_classification_audit]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[content_classification_audit])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [shadowing].[content_classifications].
IF OBJECT_ID(N'[shadowing].[content_classifications]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[content_classifications])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [shadowing].[content_learning_goals].
IF OBJECT_ID(N'[shadowing].[content_learning_goals]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[content_learning_goals])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [shadowing].[learning_goals].
IF OBJECT_ID(N'[shadowing].[learning_goals]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[learning_goals])<>5 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [shadowing].[module_topic_audit].
IF OBJECT_ID(N'[shadowing].[module_topic_audit]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[module_topic_audit])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [shadowing].[module_topics].
IF OBJECT_ID(N'[shadowing].[module_topics]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[module_topics])<>3 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [shadowing].[personal_media].
IF OBJECT_ID(N'[shadowing].[personal_media]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[personal_media])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [shadowing].[personal_media_attempts].
IF OBJECT_ID(N'[shadowing].[personal_media_attempts]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[personal_media_attempts])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [shadowing].[personal_media_operations].
IF OBJECT_ID(N'[shadowing].[personal_media_operations]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[personal_media_operations])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [shadowing].[personal_media_progress].
IF OBJECT_ID(N'[shadowing].[personal_media_progress]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[personal_media_progress])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [shadowing].[personal_media_tickets].
IF OBJECT_ID(N'[shadowing].[personal_media_tickets]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[personal_media_tickets])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [shadowing].[personal_media_usage].
IF OBJECT_ID(N'[shadowing].[personal_media_usage]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[personal_media_usage])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [shadowing].[personal_media_versions].
IF OBJECT_ID(N'[shadowing].[personal_media_versions]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[personal_media_versions])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [shadowing].[shadowing_attempts].
IF OBJECT_ID(N'[shadowing].[shadowing_attempts]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[shadowing_attempts])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [shadowing].[shadowing_catalog_audit].
IF OBJECT_ID(N'[shadowing].[shadowing_catalog_audit]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[shadowing_catalog_audit])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [shadowing].[shadowing_lessons].
IF OBJECT_ID(N'[shadowing].[shadowing_lessons]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[shadowing_lessons])<>9 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [shadowing].[shadowing_runtime_settings].
IF OBJECT_ID(N'[shadowing].[shadowing_runtime_settings]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[shadowing_runtime_settings])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [shadowing].[shadowing_sentences].
IF OBJECT_ID(N'[shadowing].[shadowing_sentences]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[shadowing_sentences])<>144 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [shadowing].[shadowing_settings_audit].
IF OBJECT_ID(N'[shadowing].[shadowing_settings_audit]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[shadowing_settings_audit])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [shadowing].[scoring_usage].
IF OBJECT_ID(N'[shadowing].[scoring_usage]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [shadowing].[scoring_usage])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.indexes WHERE is_disabled=1 OR is_hypothetical=1) THROW 51238,N'Constraint/index chưa hợp lệ.',1;
SELECT DB_NAME() AS database_name,41 AS application_tables,316 AS application_columns,374 AS seed_rows;
GO
-- Kiểm tra metadata, constraint và seed sạch của tnenglish_vocabulary.
USE [tnenglish_vocabulary];
GO
IF NOT EXISTS(SELECT 1 FROM dbo.bootstrap_installation WHERE package_id=N'tnenglish-clean-20261210_v8' AND status=N'READY') THROW 51238,N'Marker v8 sai.',1;
IF (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation')<>31 THROW 51238,N'Số bảng v8 sai.',1;
IF (SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id WHERE t.is_ms_shipped=0 AND t.name<>N'bootstrap_installation')<>274 THROW 51238,N'Số cột v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[categories].
IF OBJECT_ID(N'[dbo].[categories]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[categories])<>8 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[cefr_levels].
IF OBJECT_ID(N'[dbo].[cefr_levels]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[cefr_levels])<>6 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[content_classification_audit].
IF OBJECT_ID(N'[dbo].[content_classification_audit]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[content_classification_audit])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[content_classifications].
IF OBJECT_ID(N'[dbo].[content_classifications]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[content_classifications])<>8 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[content_learning_goals].
IF OBJECT_ID(N'[dbo].[content_learning_goals]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[content_learning_goals])<>9 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[learning_goals].
IF OBJECT_ID(N'[dbo].[learning_goals]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[learning_goals])<>5 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[module_topic_audit].
IF OBJECT_ID(N'[dbo].[module_topic_audit]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[module_topic_audit])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[module_topics].
IF OBJECT_ID(N'[dbo].[module_topics]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[module_topics])<>2 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[topic_sync_state].
IF OBJECT_ID(N'[dbo].[topic_sync_state]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[topic_sync_state])<>1 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[topics].
IF OBJECT_ID(N'[dbo].[topics]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[topics])<>1 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[user_saved_words].
IF OBJECT_ID(N'[dbo].[user_saved_words]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[user_saved_words])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[user_vocabulary_progress].
IF OBJECT_ID(N'[dbo].[user_vocabulary_progress]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[user_vocabulary_progress])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[user_word_set_members].
IF OBJECT_ID(N'[dbo].[user_word_set_members]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[user_word_set_members])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[user_word_sets].
IF OBJECT_ID(N'[dbo].[user_word_sets]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[user_word_sets])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[vocabularies].
IF OBJECT_ID(N'[dbo].[vocabularies]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabularies])<>8223 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[vocabulary_category_source_map].
IF OBJECT_ID(N'[dbo].[vocabulary_category_source_map]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_category_source_map])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[vocabulary_collection_topics].
IF OBJECT_ID(N'[dbo].[vocabulary_collection_topics]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_collection_topics])<>1 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[vocabulary_context_reading].
IF OBJECT_ID(N'[dbo].[vocabulary_context_reading]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_context_reading])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[vocabulary_context_reading_guard].
IF OBJECT_ID(N'[dbo].[vocabulary_context_reading_guard]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_context_reading_guard])<>1 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[vocabulary_context_reading_settings].
IF OBJECT_ID(N'[dbo].[vocabulary_context_reading_settings]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_context_reading_settings])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[vocabulary_media_assets].
IF OBJECT_ID(N'[dbo].[vocabulary_media_assets]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_media_assets])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[vocabulary_outbox].
IF OBJECT_ID(N'[dbo].[vocabulary_outbox]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_outbox])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[vocabulary_practice_events].
IF OBJECT_ID(N'[dbo].[vocabulary_practice_events]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_practice_events])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[vocabulary_practice_sessions].
IF OBJECT_ID(N'[dbo].[vocabulary_practice_sessions]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_practice_sessions])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[vocabulary_review_logs].
IF OBJECT_ID(N'[dbo].[vocabulary_review_logs]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_review_logs])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[vocabulary_session_items].
IF OBJECT_ID(N'[dbo].[vocabulary_session_items]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_session_items])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[vocabulary_set_categories].
IF OBJECT_ID(N'[dbo].[vocabulary_set_categories]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_set_categories])<>8 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[vocabulary_sets].
IF OBJECT_ID(N'[dbo].[vocabulary_sets]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[vocabulary_sets])<>8 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[word_sets].
IF OBJECT_ID(N'[dbo].[word_sets]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[word_sets])<>443 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[word_lookup_usage].
IF OBJECT_ID(N'[dbo].[word_lookup_usage]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[word_lookup_usage])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[word_lookup_tracking].
IF OBJECT_ID(N'[dbo].[word_lookup_tracking]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[word_lookup_tracking])<>1 THROW 51238,N'Số dòng seed v8 sai.',1;
-- DB mới phải có đúng marker coverage sạch; không suy ra từ số dòng là đủ.
IF NOT EXISTS(SELECT 1 FROM dbo.word_lookup_tracking WHERE id=1 AND complete_from=CONVERT(date,'20000101'))
 THROW 51238,N'Mốc coverage lookup của fresh v8 sai.',1;
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.indexes WHERE is_disabled=1 OR is_hypothetical=1) THROW 51238,N'Constraint/index chưa hợp lệ.',1;
SELECT DB_NAME() AS database_name,31 AS application_tables,274 AS application_columns,8725 AS seed_rows;
GO
-- Kiểm tra metadata, constraint và seed sạch của tnenglish_speaking.
USE [tnenglish_speaking];
GO
IF NOT EXISTS(SELECT 1 FROM dbo.bootstrap_installation WHERE package_id=N'tnenglish-clean-20261210_v8' AND status=N'READY') THROW 51238,N'Marker v8 sai.',1;
IF (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation')<>23 THROW 51238,N'Số bảng v8 sai.',1;
IF (SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id WHERE t.is_ms_shipped=0 AND t.name<>N'bootstrap_installation')<>240 THROW 51238,N'Số cột v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[cefr_levels].
IF OBJECT_ID(N'[dbo].[cefr_levels]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[cefr_levels])<>6 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[content_classification_audit].
IF OBJECT_ID(N'[dbo].[content_classification_audit]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[content_classification_audit])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[content_classifications].
IF OBJECT_ID(N'[dbo].[content_classifications]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[content_classifications])<>8 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[content_learning_goals].
IF OBJECT_ID(N'[dbo].[content_learning_goals]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[content_learning_goals])<>11 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[learning_goals].
IF OBJECT_ID(N'[dbo].[learning_goals]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[learning_goals])<>5 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[module_topic_audit].
IF OBJECT_ID(N'[dbo].[module_topic_audit]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[module_topic_audit])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[module_topics].
IF OBJECT_ID(N'[dbo].[module_topics]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[module_topics])<>5 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[speaking_active_slots].
IF OBJECT_ID(N'[dbo].[speaking_active_slots]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_active_slots])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[speaking_admin_audit].
IF OBJECT_ID(N'[dbo].[speaking_admin_audit]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_admin_audit])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[speaking_answer_claims].
IF OBJECT_ID(N'[dbo].[speaking_answer_claims]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_answer_claims])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[speaking_connections].
IF OBJECT_ID(N'[dbo].[speaking_connections]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_connections])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[speaking_event_receipts].
IF OBJECT_ID(N'[dbo].[speaking_event_receipts]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_event_receipts])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[speaking_outbox].
IF OBJECT_ID(N'[dbo].[speaking_outbox]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_outbox])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[speaking_provider_ledger].
IF OBJECT_ID(N'[dbo].[speaking_provider_ledger]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_provider_ledger])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[speaking_reports].
IF OBJECT_ID(N'[dbo].[speaking_reports]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_reports])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[speaking_reservations].
IF OBJECT_ID(N'[dbo].[speaking_reservations]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_reservations])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[speaking_runtime_settings].
IF OBJECT_ID(N'[dbo].[speaking_runtime_settings]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_runtime_settings])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[speaking_scenario_versions].
IF OBJECT_ID(N'[dbo].[speaking_scenario_versions]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_scenario_versions])<>8 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[speaking_scenarios].
IF OBJECT_ID(N'[dbo].[speaking_scenarios]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_scenarios])<>8 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[speaking_sessions].
IF OBJECT_ID(N'[dbo].[speaking_sessions]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_sessions])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[speaking_transcriptions].
IF OBJECT_ID(N'[dbo].[speaking_transcriptions]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_transcriptions])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[speaking_turns].
IF OBJECT_ID(N'[dbo].[speaking_turns]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_turns])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [dbo].[speaking_usage_logs].
IF OBJECT_ID(N'[dbo].[speaking_usage_logs]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [dbo].[speaking_usage_logs])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.indexes WHERE is_disabled=1 OR is_hypothetical=1) THROW 51238,N'Constraint/index chưa hợp lệ.',1;
SELECT DB_NAME() AS database_name,23 AS application_tables,240 AS application_columns,51 AS seed_rows;
GO
-- Kiểm tra metadata, constraint và seed sạch của tnenglish_literacy.
USE [tnenglish_literacy];
GO
IF NOT EXISTS(SELECT 1 FROM dbo.bootstrap_installation WHERE package_id=N'tnenglish-clean-20261210_v8' AND status=N'READY') THROW 51238,N'Marker v8 sai.',1;
IF (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation')<>23 THROW 51238,N'Số bảng v8 sai.',1;
IF (SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id WHERE t.is_ms_shipped=0 AND t.name<>N'bootstrap_installation')<>205 THROW 51238,N'Số cột v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [reading].[module_topic_audit].
IF OBJECT_ID(N'[reading].[module_topic_audit]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[module_topic_audit])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [reading].[module_topics].
IF OBJECT_ID(N'[reading].[module_topics]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[module_topics])<>5 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [reading].[reading_ai_explanations].
IF OBJECT_ID(N'[reading].[reading_ai_explanations]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_ai_explanations])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [reading].[reading_ai_usage].
IF OBJECT_ID(N'[reading].[reading_ai_usage]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_ai_usage])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [reading].[reading_attempt_answers].
IF OBJECT_ID(N'[reading].[reading_attempt_answers]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_attempt_answers])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [reading].[reading_attempt_results].
IF OBJECT_ID(N'[reading].[reading_attempt_results]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_attempt_results])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [reading].[reading_attempts].
IF OBJECT_ID(N'[reading].[reading_attempts]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_attempts])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [reading].[reading_content_audit].
IF OBJECT_ID(N'[reading].[reading_content_audit]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_content_audit])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [reading].[reading_lesson_versions].
IF OBJECT_ID(N'[reading].[reading_lesson_versions]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_lesson_versions])<>14 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [reading].[reading_lessons].
IF OBJECT_ID(N'[reading].[reading_lessons]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_lessons])<>12 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [reading].[reading_operations].
IF OBJECT_ID(N'[reading].[reading_operations]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [reading].[reading_operations])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [writing].[module_topic_audit].
IF OBJECT_ID(N'[writing].[module_topic_audit]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[module_topic_audit])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [writing].[module_topics].
IF OBJECT_ID(N'[writing].[module_topics]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[module_topics])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [writing].[writing_content_audit].
IF OBJECT_ID(N'[writing].[writing_content_audit]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_content_audit])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [writing].[writing_evaluation_results].
IF OBJECT_ID(N'[writing].[writing_evaluation_results]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_evaluation_results])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [writing].[writing_evaluations].
IF OBJECT_ID(N'[writing].[writing_evaluations]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_evaluations])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [writing].[writing_lesson_versions].
IF OBJECT_ID(N'[writing].[writing_lesson_versions]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_lesson_versions])<>15 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [writing].[writing_lessons].
IF OBJECT_ID(N'[writing].[writing_lessons]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_lessons])<>12 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [writing].[writing_operations].
IF OBJECT_ID(N'[writing].[writing_operations]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_operations])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [writing].[writing_submissions].
IF OBJECT_ID(N'[writing].[writing_submissions]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_submissions])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [writing].[writing_task_type_audit].
IF OBJECT_ID(N'[writing].[writing_task_type_audit]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_task_type_audit])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [writing].[writing_task_types].
IF OBJECT_ID(N'[writing].[writing_task_types]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_task_types])<>4 THROW 51238,N'Số dòng seed v8 sai.',1;
-- Xác minh số dòng allowlist/rỗng của [writing].[writing_works].
IF OBJECT_ID(N'[writing].[writing_works]',N'U') IS NULL THROW 51238,N'Thiếu bảng v8.',1;
IF (SELECT COUNT_BIG(*) FROM [writing].[writing_works])<>0 THROW 51238,N'Số dòng seed v8 sai.',1;
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) OR EXISTS(SELECT 1 FROM sys.indexes WHERE is_disabled=1 OR is_hypothetical=1) THROW 51238,N'Constraint/index chưa hợp lệ.',1;
SELECT DB_NAME() AS database_name,23 AS application_tables,205 AS application_columns,62 AS seed_rows;
GO
