-- 132: Quản lý dạng bài riêng Luyện viết; không sửa JSON/rubric/bài nộp đã xuất bản.
-- Triển khai: sao lưu DB Writing, áp dụng script rồi triển khai writing-service và frontend mới.
-- Tương thích đọc mã cũ; rollback ứng dụng cũ không hỗ trợ biên tập dạng mới (xem cuối file).
USE tnenglish_writing;
GO
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
BEGIN TRY
 BEGIN TRAN;
 -- Kiểm tra tiền đề để tránh tạo catalog ở DB chưa cài dịch vụ Writing.
 IF OBJECT_ID(N'dbo.writing_lesson_versions',N'U') IS NULL
  THROW 51000,N'Chưa có schema Writing; cần áp dụng 109 trước.',1;
 -- Catalog giữ mã bất biến varchar(16), khớp task_type hiện có; metadata không tham gia chấm AI.
 IF OBJECT_ID(N'dbo.writing_task_types',N'U') IS NULL
 CREATE TABLE dbo.writing_task_types(
  id uniqueidentifier NOT NULL CONSTRAINT pk_writing_task_types PRIMARY KEY,
  code varchar(16) NOT NULL CONSTRAINT uq_writing_task_type_code UNIQUE,
  name_vi nvarchar(100) NOT NULL, name_en nvarchar(100) NOT NULL,
  description_vi nvarchar(600) NOT NULL DEFAULT N'', description_en nvarchar(600) NOT NULL DEFAULT N'',
  sort_order int NOT NULL DEFAULT 0, active bit NOT NULL DEFAULT 1,
  row_revision bigint NOT NULL DEFAULT 0,
  created_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME(), updated_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),
  CONSTRAINT ck_writing_task_type_code CHECK(code NOT LIKE '%[^A-Z0-9_]%' COLLATE Latin1_General_100_BIN2 AND code LIKE '[A-Z]%' COLLATE Latin1_General_100_BIN2),
  CONSTRAINT ck_writing_task_type_fields CHECK(LEN(LTRIM(RTRIM(name_vi)))>0 AND LEN(LTRIM(RTRIM(name_en)))>0 AND sort_order BETWEEN 0 AND 9999 AND row_revision>=0)
 );
 -- Khởi tạo ba dạng hiện tại khi thiếu; chạy lại không ghi đè tên/trạng thái quản trị viên đã sửa.
 INSERT dbo.writing_task_types(id,code,name_vi,name_en,sort_order)
 SELECT NEWID(),s.code,s.vi,s.en,s.position FROM (VALUES
  ('EMAIL',N'Email và lời nhắn',N'Email and messages',10),
  ('DESCRIPTION',N'Miêu tả và kể chuyện',N'Description and narrative',20),
  ('OPINION',N'Trình bày quan điểm',N'Opinion',30)
 )s(code,vi,en,position) WHERE NOT EXISTS(SELECT 1 FROM dbo.writing_task_types t WHERE t.code=s.code);
 -- Đảm bảo mọi tham chiếu hiện tại tồn tại; không tự đoán tên cho mã lạ.
 IF EXISTS(SELECT 1 FROM dbo.writing_lesson_versions v WHERE NOT EXISTS(SELECT 1 FROM dbo.writing_task_types t WHERE t.code=v.task_type))
  THROW 51001,N'Có mã dạng bài chưa được đăng ký; dừng migration để kiểm tra dữ liệu.',1;
 -- Thay CHECK danh sách cố định bằng FK catalog, dùng collation mặc định giống schema 109.
 -- Mã hoa được kiểm tra bằng CHECK BIN2; không ALTER task_type hoặc snapshot bất biến.
 -- FK có WITH CHECK để xác minh dữ liệu cũ; chỉ bỏ CHECK cũ sau khi FK đã sẵn sàng.
 IF NOT EXISTS(SELECT 1 FROM sys.foreign_keys WHERE parent_object_id=OBJECT_ID(N'dbo.writing_lesson_versions') AND name='fk_writing_version_type')
  ALTER TABLE dbo.writing_lesson_versions WITH CHECK ADD CONSTRAINT fk_writing_version_type FOREIGN KEY(task_type) REFERENCES dbo.writing_task_types(code);
 IF EXISTS(SELECT 1 FROM sys.check_constraints WHERE parent_object_id=OBJECT_ID(N'dbo.writing_lesson_versions') AND name='ck_writing_type')
  ALTER TABLE dbo.writing_lesson_versions DROP CONSTRAINT ck_writing_type;
 -- Nhật ký riêng cho loại bài: actor, revision và metadata; không lưu nội dung người học.
 IF OBJECT_ID(N'dbo.writing_task_type_audit',N'U') IS NULL
 CREATE TABLE dbo.writing_task_type_audit(
  id bigint IDENTITY PRIMARY KEY, type_id uniqueidentifier NOT NULL REFERENCES dbo.writing_task_types(id),
  actor nvarchar(36) NOT NULL, action varchar(16) NOT NULL, revision bigint NOT NULL,
  document_json nvarchar(max) NOT NULL, created_at datetime2 NOT NULL DEFAULT SYSUTCDATETIME(),
  CONSTRAINT ck_writing_type_audit_json CHECK(ISJSON(document_json)=1)
 );
 COMMIT TRAN;
END TRY
BEGIN CATCH
 IF @@TRANCOUNT>0 ROLLBACK TRAN;
 THROW;
END CATCH;
GO
-- Xác minh catalog, FK đáng tin cậy và số tham chiếu lỗi; không đọc bài viết cá nhân.
SELECT code,name_vi,name_en,sort_order,active,row_revision FROM dbo.writing_task_types ORDER BY sort_order,code;
SELECT name,is_disabled,is_not_trusted FROM sys.foreign_keys WHERE name='fk_writing_version_type';
SELECT COUNT_BIG(*) AS missing_type_references FROM dbo.writing_lesson_versions v LEFT JOIN dbo.writing_task_types t ON t.code=v.task_type WHERE t.id IS NULL;
-- Rollback an toàn: dừng ghi Admin và dịch vụ mới, sao lưu DB. Nếu đã có dạng mới được dùng,
-- KHÔNG xóa/đổi task_type của phiên bản hay bài nộp; giữ migration và rollback app về chỉ đọc.
-- Nếu mọi task_type vẫn thuộc EMAIL/DESCRIPTION/OPINION: owner có thể tạo script rollback mới
-- để thêm lại ck_writing_type WITH CHECK, bỏ fk_writing_version_type rồi giữ catalog/audit để bảo toàn lịch sử.
-- Không DROP bảng/audit/receipt, không sửa snapshot để ép rollback; khôi phục backup chỉ khi owner duyệt.
