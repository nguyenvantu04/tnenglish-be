/* Kiểm kê CHỈ ĐỌC trước yêu cầu xóa vĩnh viễn toàn bộ bài danh mục Dictation/Shadowing và lịch sử liên quan.
   Không sao lưu dữ liệu, không thay đổi schema/dữ liệu; giữ tài khoản, chủ đề, thư viện cá nhân.
   Xác minh: kết quả liệt kê bảng/cột/khóa ngoại và số hàng, không đọc token hoặc thông tin cá nhân.
   Rollback: không cần vì script chỉ SELECT metadata/dữ liệu nhận dạng bài và đường dẫn media.
*/
SET NOCOUNT ON;
-- Liệt kê các bảng và số hàng ước lượng để phát hiện bảng phụ thuộc/lịch sử ngoài dự kiến trong hai DB.
SELECT 'dictation' module,t.name table_name,SUM(p.rows) row_count FROM tnenglish_dictation.sys.tables t JOIN tnenglish_dictation.sys.partitions p ON p.object_id=t.object_id AND p.index_id IN(0,1) GROUP BY t.name ORDER BY t.name;
SELECT 'shadowing' module,t.name table_name,SUM(p.rows) row_count FROM tnenglish_shadowing.sys.tables t JOIN tnenglish_shadowing.sys.partitions p ON p.object_id=t.object_id AND p.index_id IN(0,1) GROUP BY t.name ORDER BY t.name;
-- Liệt kê cột toàn bộ bảng để kiểm tra tham chiếu mềm lesson/sentence/content/media, kể cả bảng không có FK.
SELECT 'dictation' module,t.name table_name,c.name column_name,ty.name data_type FROM tnenglish_dictation.sys.tables t JOIN tnenglish_dictation.sys.columns c ON c.object_id=t.object_id JOIN tnenglish_dictation.sys.types ty ON c.user_type_id=ty.user_type_id WHERE t.name NOT LIKE 'zz[_]%' ORDER BY t.name,c.column_id;
SELECT 'shadowing' module,t.name table_name,c.name column_name,ty.name data_type FROM tnenglish_shadowing.sys.tables t JOIN tnenglish_shadowing.sys.columns c ON c.object_id=t.object_id JOIN tnenglish_shadowing.sys.types ty ON c.user_type_id=ty.user_type_id WHERE t.name NOT LIKE 'zz[_]%' ORDER BY t.name,c.column_id;
-- Liệt kê FK để xác định thứ tự xóa con trước cha; không vô hiệu ràng buộc.
SELECT 'dictation' module,f.name fk,pt.name parent_table,pc.name parent_column,rt.name referenced_table,rc.name referenced_column,f.delete_referential_action_desc on_delete FROM tnenglish_dictation.sys.foreign_keys f JOIN tnenglish_dictation.sys.foreign_key_columns k ON k.constraint_object_id=f.object_id JOIN tnenglish_dictation.sys.tables pt ON pt.object_id=k.parent_object_id JOIN tnenglish_dictation.sys.columns pc ON pc.object_id=pt.object_id AND pc.column_id=k.parent_column_id JOIN tnenglish_dictation.sys.tables rt ON rt.object_id=k.referenced_object_id JOIN tnenglish_dictation.sys.columns rc ON rc.object_id=rt.object_id AND rc.column_id=k.referenced_column_id;
SELECT 'shadowing' module,f.name fk,pt.name parent_table,pc.name parent_column,rt.name referenced_table,rc.name referenced_column,f.delete_referential_action_desc on_delete FROM tnenglish_shadowing.sys.foreign_keys f JOIN tnenglish_shadowing.sys.foreign_key_columns k ON k.constraint_object_id=f.object_id JOIN tnenglish_shadowing.sys.tables pt ON pt.object_id=k.parent_object_id JOIN tnenglish_shadowing.sys.columns pc ON pc.object_id=pt.object_id AND pc.column_id=k.parent_column_id JOIN tnenglish_shadowing.sys.tables rt ON rt.object_id=k.referenced_object_id JOIN tnenglish_shadowing.sys.columns rc ON rc.object_id=rt.object_id AND rc.column_id=k.referenced_column_id;
-- Nhận dạng danh mục hiện tại, không xuất transcript/lịch sử người học.
SELECT 'dictation' module,id,title,status,audio_url,thumbnail_url FROM tnenglish_dictation.dbo.dictation_lessons ORDER BY id;
SELECT 'shadowing' module,id,title,status,audio_url,thumbnail_url FROM tnenglish_shadowing.dbo.shadowing_lessons ORDER BY id;
-- Tìm các DB ứng dụng khác để rà tham chiếu chéo, chưa xóa bất kỳ dữ liệu nào.
SELECT name database_name FROM sys.databases WHERE name LIKE 'tnenglish%' ORDER BY name;
