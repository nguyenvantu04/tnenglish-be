# Bộ cài database mới nhất

**Chỉ dùng thư mục [`current/`](current/README.md).**

Windows, tại gốc backend:

```powershell
.\dbchangelog\current\install.cmd
```

Linux/macOS:

```bash
sh dbchangelog/current/install.sh
```

`current/` chứa đủ installer, cấu hình trực tiếp, sáu SQL snapshot, dữ liệu
catalog và media đóng gói. Có thể copy riêng thư mục này, không cần lịch sử.
Không phải đọc/chạy `archive/`, `tools/` hoặc các fixture SQL của owner.

Gói chưa được thực thi trên SQL Server mới; xem phạm vi dữ liệu, media URL
ngoài và giới hạn tại [README của bộ cài](current/README.md).
