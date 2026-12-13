# TNEnglish — chỉ một bộ cài mới nhất

**Toàn bộ phần cần để cài DB và catalog nằm ngay trong thư mục `current/` này.**
Không cần archive, snapshot cũ, công cụ export hoặc đọc lịch sử migration.
Cấu hình có giá trị trực tiếp trong `config.json` và `compose.yml`, không phải
điền `.env`.

## Chạy một lệnh

Cần **Python 3.10+**, **Docker Desktop/Engine với Linux containers** và Internet.
Từ gốc backend:

```powershell
.\dbchangelog\current\install.cmd
```

Linux/macOS:

```bash
sh dbchangelog/current/install.sh
```

Hoặc mở terminal trong chính thư mục này và chạy `python install.py`.
Không cần cài SQL Server Windows, SSMS, sqlcmd hoặc pip cho cách Docker mặc định.

Installer tạo SQL Server riêng, chờ healthy, nạp schema/catalog cho sáu DB và
cấp media đúng đường dẫn. **Không xóa/reset/ghi đè DB đang có dữ liệu.** Nếu
cổng1433 bị chiếm, chương trình dừng, không đụng SQL Server hiện tại.
`--existing` chỉ dành cho SQL target chủ động chọn trong config, cần sqlcmd;
nguyên tắc từ chối DB đã có dữ liệu vẫn giữ nguyên.

### Có thể copy riêng thư mục này

Chỉ copy `current/` sang máy khác cũng có đủ file đầu vào. Chạy `install.cmd`
hoặc `sh install.sh` ngay trong bản copy, không cần thư mục cha/archive/tools.

- Trong repo: media được cấp vào `be-tnenglish/uploads/` và
  `be-tnenglish/private-media/practice-content/`, khớp đường dẫn backend.
- Khi copy riêng ra ngoài repo: media được cấp vào `current/runtime/uploads/`
  và `current/runtime/private-media/practice-content/`; khi chạy app riêng,
  đặt thư mục media runtime của app tương ứng hoặc copy các thư mục này về app.
- Lệnh cài chỉ chuẩn bị **DB và media**, không tự khởi động Java, Angular,
  Redis, RabbitMQ, AI proxy hoặc worker. Hướng dẫn chạy app ở `DEV-SETUP.md`
  của repo, không phải đầu vào cần thiết để cài gói này.
- Không chạy SQL Server DB-only và SQL Server root Compose cùng cổng1433.
  Root Compose cũng lấy SQL/media từ đúng thư mục `current/` này.

## Cấu hình trực tiếp

Kết nối mặc định `localhost,1433`, user `sa`, password dev `123456a@`.
Đổi cổng/password thì sửa trực tiếp cả `config.json`, `compose.yml` và
cấu hình datasource app tương ứng. Không đọc hoặc yêu cầu `.env`.
Password chung chỉ dành cho máy dev/loopback; **không phải cấu hình SQL Server
production public đã hardening**. AI/OAuth/payment cần upstream hợp lệ riêng.

## Dữ liệu hiện hành trong gói

| DB | Bảng nghiệp vụ | Nội dung |
| --- | ---: | --- |
| `tnenglish` | 22 | Danh mục, chủ đề, policy hạn mức AI/Premium, mutex |
| `tnenglish_auth` | 3 | Schema tài khoản, refresh token, biên nhận grant |
| `tnenglish_listening` | 41 | Dictation10bài/164câu; Shadowing10bài/166câu; 10 phiên bản nội dung dùng chung |
| `tnenglish_vocabulary` | 31 | 8 bộ sưu tập, 443 bộ từ, 8.223 mục từ, phân loại |
| `tnenglish_speaking` | 23 | 8 kịch bản/8 phiên bản, phân loại, tùy chọn runtime không chứa secret |
| `tnenglish_literacy` | 23 | Reading12bài/14phiên bản; Writing15bài/21phiên bản/5loại đề |

Tổng: **143 bảng, 1.218 cột, 9.293 dòng seed**. Giữ cả **3 bài Writing
ARCHIVED** và các phiên bản/đáp án nội dung, không tự chuyển archived thành
published. Nguồn xuất chỉ đọc từ sáu DB hiện hành, backend revision `07c8740`.

Giữ schema bảng tài khoản/lịch sử nhưng không seed người dùng thật, password
hash, token, thanh toán, bài làm/ghi âm cá nhân hoặc audit người dùng. Không
mang AI connection/binding/key/cookie/proxy máy nguồn. Các cấu hình nền/quota,
feature flags, model/retention không chứa secret được giữ/làm sạch phù hợp.
Không copy bảng backup/migration-control hoặc DB bootstrap cũ.

### Media đi kèm

- `media/sha256/`: **20 file vật lý** cho **49 tài sản catalog**, gồm audio/ảnh
  Listening và audio bất biến của nội dung dùng chung. Thêm 10 alias UUID để
  tương thích chữ hoa/thường Windows/Linux, tổng **59 đích cấp file**.
- Installer kiểm SHA-256 và từ chối ghi đè file khác; không copy toàn bộ thư
  mục cá nhân trên máy nguồn.
- `media-manifest.json` giữ **7.150 URL ngoài** của catalog từ vựng. Chưa tải
  các file đó hoặc xác minh chúng còn truy cập được; **không phải gói offline**.
- Phép dùng nội dung Listening dựa trên xác nhận của owner; chưa có tài liệu
  giấy phép để xác minh độc lập hoặc cam kết quyền phân phối rộng hơn.

## Bố cục sạch, không chứa bản cũ

```text
current/
  install.cmd / install.sh / install.py
  config.json / compose.yml
  manifest.json / media-manifest.json
  245_docker_bootstrap_current.sql
  sql/                 # sáu snapshot schema + dữ liệu hiện hành
  media/sha256/        # file bài học có thật
  README.md
```

Mọi đường dẫn file nguồn trong manifest chỉ nằm trong thư mục này; hash SQL
snapshot không đổi khi tách thư mục. Không cần xem hoặc chạy file nào ở ngoài.

## Kiểm tra file mà không cài DB

```powershell
python dbchangelog/current/install.py --check
```

Hoặc `python install.py --check` trong thư mục này. Chỉ kiểm file/hash, không
kết nối SQL, không khởi động Docker, không phải test suite hoặc nghiệm thu.
`--media-only` chỉ cấp media đã băm, không kết nối DB.

## Khi chạy lại hoặc có lỗi

- Preflight đủ sáu DB trước khi tạo schema; chỉ DB vắng/rỗng mới được nạp.
- READY đúng gói được bỏ qua, không reset hoặc đối chiếu seed-count với dữ
  liệu phát sinh sau khi sử dụng ứng dụng.
- Transaction riêng từng DB, không có transaction chung sáu DB. Lỗi có thể
  để lại DB rỗng hoặc vài DB READY; giữ log để xử lý có chủ đích/chạy lại đúng gói.
- Không tự DROP/RESTORE đè, xóa volume, `down -v` hay sửa marker để vượt guard.
- Gói dùng cho **cài mới**, không thay cho backup, migration hoặc cutover DB đang dùng.

**Chưa thực thi bộ cài v9 trên SQL Server mới**, chưa kiểm tra giao diện,
provider hoặc luồng học end-to-end. Kiểm tra tĩnh không phải chứng nhận
production-ready; không tuyên bố test PASS. Không chạy test/build/lint.
