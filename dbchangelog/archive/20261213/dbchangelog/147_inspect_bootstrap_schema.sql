-- Kiểm kê chỉ đọc toàn bộ bảng/cột nghiệp vụ để chuẩn bị bootstrap Docker mới.
-- Chạy riêng trong mỗi DB nguồn; không đọc giá trị cá nhân/secrets, không thay đổi dữ liệu.
-- Loại trừ bảng backup/control của migration cũ; không phải bảng nghiệp vụ ứng dụng.
SELECT t.name AS table_name,c.name AS column_name,ty.name AS type_name,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed
FROM sys.tables t JOIN sys.columns c ON c.object_id=t.object_id
JOIN sys.types ty ON ty.user_type_id=c.user_type_id
WHERE t.is_ms_shipped=0 AND t.name NOT LIKE 'zz[_]%' AND t.name NOT LIKE '%[_]backup%'
AND t.name NOT LIKE 'classification_migration[_]%' AND t.name NOT LIKE 'level_migration[_]%'
AND t.name NOT LIKE 'vocab_completion[_]%' AND t.name NOT LIKE 'vocab_import[_]%'
AND t.name NOT IN ('bootstrap_installation','vocabulary_migration_control')
ORDER BY t.name,c.column_id FOR JSON PATH;
-- Xác minh bằng chính tập kết quả trên; rollback không cần vì chỉ SELECT.
