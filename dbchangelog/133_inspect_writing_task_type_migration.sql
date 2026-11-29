-- 133: Kiểm tra CHỈ ĐỌC trước/sau migration 132 trên DB Writing local.
-- Không sửa schema/dữ liệu; không xuất nội dung bài, bài nộp hoặc thông tin đăng nhập.
USE [tnenglish_writing];
GO
SET NOCOUNT ON;
-- Bảo vệ đích local; kiểm tra trạng thái DB và collation thực tế của cột FK.
IF CONVERT(nvarchar(128),SERVERPROPERTY('MachineName'))<>HOST_NAME()
 THROW 50133,N'Chỉ cho phép SQL Server cùng máy.',1;
SELECT DB_NAME() AS database_name,state_desc,collation_name FROM sys.databases WHERE database_id=DB_ID();
SELECT name,TYPE_NAME(user_type_id) AS data_type,max_length,collation_name FROM sys.columns
 WHERE object_id=OBJECT_ID(N'dbo.writing_lesson_versions') AND name='task_type';
-- Số lượng nội dung/người học và phân bố mã, không hiển thị bài viết.
SELECT (SELECT COUNT_BIG(*) FROM dbo.writing_lessons) AS lessons,
 (SELECT COUNT_BIG(*) FROM dbo.writing_lesson_versions) AS versions,
 (SELECT COUNT_BIG(*) FROM dbo.writing_works) AS works,
 (SELECT COUNT_BIG(*) FROM dbo.writing_submissions) AS submissions,
 (SELECT COUNT_BIG(*) FROM dbo.writing_evaluations) AS evaluations,
 (SELECT COUNT_BIG(*) FROM dbo.writing_operations) AS operations;
SELECT task_type,COUNT_BIG(*) AS versions FROM dbo.writing_lesson_versions GROUP BY task_type;
SELECT state,COUNT_BIG(*) AS jobs FROM dbo.writing_evaluations WHERE state IN('QUEUED','RUNNING') GROUP BY state;
-- Hash toàn bộ các bảng nghiệp vụ bất biến/nháp, dùng JSON chỉ bên trong SQL để so sánh pre/post.
-- Kết quả chỉ trả digest; không trả JSON, transcript hoặc nội dung cá nhân ra ngoài.
SELECT 'lessons' AS scope,CONVERT(varchar(64),HASHBYTES('SHA2_256',(SELECT * FROM dbo.writing_lessons ORDER BY id FOR JSON PATH,INCLUDE_NULL_VALUES)),2) AS digest
UNION ALL SELECT 'versions',CONVERT(varchar(64),HASHBYTES('SHA2_256',(SELECT * FROM dbo.writing_lesson_versions ORDER BY id FOR JSON PATH,INCLUDE_NULL_VALUES)),2)
UNION ALL SELECT 'works',CONVERT(varchar(64),HASHBYTES('SHA2_256',(SELECT * FROM dbo.writing_works ORDER BY id FOR JSON PATH,INCLUDE_NULL_VALUES)),2)
UNION ALL SELECT 'submissions',CONVERT(varchar(64),HASHBYTES('SHA2_256',(SELECT * FROM dbo.writing_submissions ORDER BY id FOR JSON PATH,INCLUDE_NULL_VALUES)),2)
UNION ALL SELECT 'evaluations',CONVERT(varchar(64),HASHBYTES('SHA2_256',(SELECT * FROM dbo.writing_evaluations ORDER BY id FOR JSON PATH,INCLUDE_NULL_VALUES)),2);
-- Xác minh catalog và CHECK/FK/trigger, dùng dynamic SQL chỉ để đọc bảng có thể chưa tồn tại.
SELECT name,is_disabled,is_not_trusted FROM sys.check_constraints WHERE name='ck_writing_type';
SELECT name,is_disabled,is_not_trusted FROM sys.foreign_keys WHERE name='fk_writing_version_type';
SELECT name,is_disabled FROM sys.triggers WHERE name IN('writing_version_immutable','writing_submission_immutable');
IF OBJECT_ID(N'dbo.writing_task_types',N'U') IS NOT NULL
 EXEC(N'SELECT code,name_vi,name_en,sort_order,active,row_revision FROM dbo.writing_task_types ORDER BY sort_order,code;
 SELECT COUNT_BIG(*) AS missing_type_references FROM dbo.writing_lesson_versions v LEFT JOIN dbo.writing_task_types t ON t.code=v.task_type WHERE t.id IS NULL;');
IF OBJECT_ID(N'dbo.writing_task_type_audit',N'U') IS NOT NULL
 EXEC(N'SELECT COUNT_BIG(*) AS task_type_audit_rows FROM dbo.writing_task_type_audit;');
-- Rollback: không cần; script chỉ SELECT và tính digest trong bộ nhớ, không ghi dữ liệu.
