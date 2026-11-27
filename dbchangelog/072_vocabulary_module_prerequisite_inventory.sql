-- 072: Kiểm kê tiền đề danh mục riêng Vocabulary trước khi phục hồi backend local.
-- CHỈ ĐỌC tnenglish_vocabulary, không thay đổi schema/dữ liệu, không động DB dịch vụ khác.
-- Xác minh: các kết quả SELECT bên dưới. Rollback: không cần vì không có lệnh ghi.
SET NOCOUNT ON;
IF DB_NAME() <> N'tnenglish_vocabulary' THROW 51720, N'Sai CSDL Vocabulary.', 1;
-- Xác nhận phiên SQL và nguồn backup trên chính SQL Server.
SELECT DB_NAME() AS database_name, SERVERPROPERTY('InstanceDefaultBackupPath') AS backup_directory;
-- Xác nhận bảng nguồn/đích và cấu trúc thật, không tự suy đoán schema.
SELECT name FROM sys.tables WHERE name IN (N'topics',N'module_topics',N'module_topic_audit',N'vocabulary_collection_topics');
SELECT OBJECT_NAME(c.object_id) AS table_name,c.name,TYPE_NAME(c.user_type_id) AS type_name,c.max_length,c.is_nullable,c.is_identity
FROM sys.columns c WHERE c.object_id IN (OBJECT_ID(N'dbo.topics'),OBJECT_ID(N'dbo.module_topics')) ORDER BY table_name,c.column_id;
-- Chỉ xuất metadata danh mục, không chứa nội dung học tập/tài khoản.
IF OBJECT_ID(N'dbo.topics',N'U') IS NOT NULL EXEC(N'SELECT id,name,slug,is_active,topic_version FROM dbo.topics ORDER BY id;');
IF OBJECT_ID(N'dbo.module_topics',N'U') IS NOT NULL EXEC(N'SELECT id,name,slug,is_active,topic_version FROM dbo.module_topics ORDER BY id;');
-- Xác nhận mọi ID liên kết đều tồn tại trong nguồn và chụp số liên kết để đối chiếu.
SELECT COUNT_BIG(*) AS collection_topic_links FROM dbo.vocabulary_collection_topics;
SELECT COUNT_BIG(*) AS orphan_source_links FROM dbo.vocabulary_collection_topics l LEFT JOIN dbo.topics t ON t.id=l.topic_id WHERE t.id IS NULL;
SELECT f.name,OBJECT_NAME(f.parent_object_id) AS parent_table,OBJECT_NAME(f.referenced_object_id) AS target_table,f.is_disabled,f.is_not_trusted
FROM sys.foreign_keys f WHERE f.parent_object_id=OBJECT_ID(N'dbo.vocabulary_collection_topics');
-- Chụp số lượng và tiến độ dạng tổng hợp, không tiết lộ nội dung cá nhân.
SELECT COUNT_BIG(*) AS saved_words,SUM(CONVERT(bigint,mastered)) AS mastered_words FROM dbo.user_saved_words;
