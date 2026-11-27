-- Xác minh sau migration052–055 trên SQL Server local, chỉ đọc metadata và số lượng.
SET NOCOUNT ON;
GO
USE tnenglish_speaking;
GO
-- Chặn nhầm server trước khi đối chiếu cấu trúc local.
IF CAST(SERVERPROPERTY(N'ServerName') AS nvarchar(128)) <> N'MyPC_Tu'
    THROW 51057, N'Chỉ xác minh trên MyPC_Tu.', 1;
-- Kiểm tra đủ tám cột additive trên các bảng Speaking hiện hữu.
DECLARE @expected TABLE(table_name sysname,column_name sysname);
INSERT INTO @expected VALUES
(N'speaking_scenarios',N'content_json'),(N'speaking_scenarios',N'draft_revision'),
(N'speaking_scenarios',N'published_revision'),(N'speaking_scenario_versions',N'content_json'),
(N'speaking_connections',N'worker_id'),(N'speaking_turns',N'feedback_json'),
(N'speaking_sessions',N'hint_count'),(N'speaking_sessions',N'last_hint_at');
IF EXISTS (SELECT 1 FROM @expected e WHERE COL_LENGTH(N'dbo.'+e.table_name,e.column_name) IS NULL)
    THROW 51057, N'Thiếu cột migration Speaking.', 1;
SELECT e.table_name,c.name AS column_name,TYPE_NAME(c.user_type_id) AS type_name,c.is_nullable
FROM @expected e JOIN sys.columns c ON c.object_id=OBJECT_ID(N'dbo.'+e.table_name) AND c.name=e.column_name;
-- Đảm bảo cả năm CHECK mới/cập nhật được bật và trusted.
DECLARE @checks TABLE(name sysname);
INSERT INTO @checks VALUES (N'CK_speaking_content_json'),(N'CK_speaking_version_content_json'),
(N'CK_speaking_scenarios_level'),(N'CK_speaking_turn_feedback'),(N'CK_speaking_hint_count');
IF EXISTS (SELECT 1 FROM @checks e LEFT JOIN sys.check_constraints c ON c.name=e.name
    WHERE c.object_id IS NULL OR c.is_disabled=1 OR c.is_not_trusted=1)
    THROW 51057, N'CHECK thiếu, disabled hoặc chưa trusted.', 1;
SELECT c.name,c.is_disabled,c.is_not_trusted FROM sys.check_constraints c JOIN @checks e ON e.name=c.name;
-- Đối chiếu pre-image1bài/1version/0session mà không đọc nội dung learner.
SELECT COUNT_BIG(*) AS scenario_count FROM dbo.speaking_scenarios;
SELECT COUNT_BIG(*) AS version_count FROM dbo.speaking_scenario_versions;
SELECT COUNT_BIG(*) AS session_count FROM dbo.speaking_sessions;
-- Kiểm tra dữ liệu additive không vi phạm ràng buộc đã áp dụng.
DBCC CHECKCONSTRAINTS(N'dbo.speaking_scenarios') WITH ALL_CONSTRAINTS;
DBCC CHECKCONSTRAINTS(N'dbo.speaking_scenario_versions') WITH ALL_CONSTRAINTS;
DBCC CHECKCONSTRAINTS(N'dbo.speaking_turns') WITH ALL_CONSTRAINTS;
DBCC CHECKCONSTRAINTS(N'dbo.speaking_sessions') WITH ALL_CONSTRAINTS;
GO
-- ROLLBACK: script chỉ đọc/xác minh, không cần rollback.
-- Nếu xác minh thất bại, không khởi động source mới; dùng pre-image và hướng dẫn từng migration để review.
