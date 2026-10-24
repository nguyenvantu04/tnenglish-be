# DB Changelog — TN English (LƯU TRỮ LỊCH SỬ CŨ / LEGACY ARCHIVE)

> ⛔ **QUY TẮC BẮT BUỘC MỚI (ÁP DỤNG CHO MỌI AGENT VÀ DEVELOPER)**:
> **TUYỆT ĐỐI KHÔNG ghi thêm bất kỳ thay đổi CSDL nào vào file markdown (`.md`) này nữa!**
>
> Mọi thay đổi schema hoặc dữ liệu trên database `tnenglish` (SQL Server) bắt buộc phải được tạo thành **MỘT FILE `.sql` RIÊNG BIỆT** đặt tại thư mục:
> 📁 **`be-tnenglish/dbchangelog/`** (hoặc `dbchangelog/`)
> 
> - **Quy ước đặt tên file:** `<số_thứ_tự>_<mô_tả_ngắn>.sql` (Ví dụ: `001_fix_dictation_lessons_titles.sql`, `002_add_payos_premium_payment_columns.sql`, `003_hard_delete_drop_revoked_at_and_add_fk_indexes.sql`,...).
> - **Yêu cầu trong mỗi file `.sql`:**
>   1. Có comment tiếng Việt chi tiết cho từng khối lệnh giải thích lý do, bảng/cột bị tác động.
>   2. Chứa các câu lệnh Transact-SQL thực thi hoàn chỉnh, an toàn (kiểm tra tồn tại, dùng transaction nếu cần).
>   3. Có script xác minh kết quả (Verification Query).
>   4. Có script hoặc hướng dẫn rollback chi tiết ngay trong file.
> - **File `.md` này chỉ đóng vai trò lưu trữ tham khảo lịch sử cũ, không mở rộng thêm.**
### Lý do
### Thay đổi (SQL / code)
### Xác minh
### Rollback
```
