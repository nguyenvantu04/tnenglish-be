# Bootstrap Docker hiện hành — 8 database

Docker đi qua `docker/sqlserver/init-databases.sql` rồi dispatcher hiện hành trong `dbchangelog/`. Các file SQL schema/catalog có version riêng, không nhét dữ liệu vào Compose hay Markdown. Xem manifest trong thư mục snapshot được dispatcher tham chiếu để biết số bảng, số dòng và SHA256 chính xác.

## Phạm vi

- Đủ schema nghiệp vụ API, Auth, Dictation, Shadowing, Vocabulary, Speaking, Reading, Writing; bảng người học/lịch sử có cấu trúc nhưng rỗng.
- Catalog được lấy read-only từ DB local tại thời điểm xuất, theo allowlist trong `export-current.ps1`; không chạy nối tiếp các migration lịch sử.
- Không có tài khoản thật, mật khẩu/hash, refresh token, thanh toán, bài làm/ghi âm/hội thoại cá nhân hoặc khóa/cấu hình provider riêng. Người vận hành phải cấp credentials/admin mới và cấu hình AI riêng.
- Không chép bảng backup/control của migration máy nguồn.
- Dictation/Shadowing hiện không có bài catalog sau quyết định xóa; không khôi phục bài từ gói 28/11. Gói sáu DB cũ và `install.py` là **legacy**, không phải entry point Docker hiện hành.

## Snapshot hiện hành và bằng chứng rà soát

Gói `tnenglish-clean-20261130_v2` nằm ở `dbchangelog/bootstrap_20261130_v2/`, dispatcher `dbchangelog/156_docker_bootstrap_current.sql`. Tổng **139 bảng / 1.195 cột / 8.888 dòng seed** trên 8 DB.

| Nội dung | Số lượng trong snapshot |
|---|---:|
| Vocabulary | 8 bộ / 443 unit / 8.223 mục từ |
| Speaking | 8 kịch bản / 8 phiên bản |
| Reading | 12 bài / 14 phiên bản, gồm nội dung, câu hỏi và đáp án nội bộ |
| Writing | 12 bài / 15 phiên bản / 4 dạng bài |
| Dictation / Shadowing | 0 bài catalog, vẫn có schema và danh mục nền |

Đã kiểm tra tĩnh SHA256 cả 8 SQL, số INSERT so với manifest, giải mã các literal, JSON catalog và con trỏ bài/phiên bản; truy vấn metadata chỉ đọc đối chiếu tên/thứ tự/kiểu của 1.195 cột trên 139 bảng với nguồn hiện tại. Nhãn actor catalog được thay bằng `bootstrap`. Runtime settings chứa provider được để rỗng để ứng dụng dùng cấu hình mới; policy AI có override NULL để kế thừa baseline, không mang hạn mức riêng của máy nguồn.

**Chưa thực thi bộ bootstrap mới trên SQL Server/Docker**, chưa chứng minh FK/index/DDL có thể tạo thành công hoặc ứng dụng chạy end-to-end trên DB mới. Không chạy test/build/lint. Manifest/hash và rà soát metadata không thay thế bước cài thực tế. Snapshot xuất lần lượt từng bảng/DB, không phải backup nhất quán toàn hệ thống nếu có cập nhật đồng thời; trước triển khai nên chốt catalog không có chỉnh sửa trong thời gian export. Media vẫn cấp riêng.

Kiểm tra tĩnh lại bằng `python database-bootstrap/check-package.py dbchangelog/bootstrap_20261130_v2/manifest.json`. Lệnh này không kết nối DB, không chạy SQL và không thay đổi dữ liệu.

## An toàn dữ liệu

Trước khi tạo bất kỳ DB, dispatcher kiểm tra đủ tám đích. Chỉ nhận DB chưa tồn tại, DB rỗng, hoặc marker READY đúng gói. Có bảng của ứng dụng mà không có marker đúng thì dừng; không tự đánh dấu hoặc nhận DB đang dùng là đã bootstrap.

Mỗi DB được tạo schema/seed trong transaction; xác minh số bảng/dòng và FK/CHECK trusted trước READY/COMMIT. Tám DB không có transaction chung. Nếu lỗi giữa chừng, DB đã READY được bỏ qua khi chạy lại; DB chưa hoàn tất có thể rỗng sau rollback. Không tự DROP. Không dùng bootstrap để nâng cấp DB đã chạy ứng dụng; áp dụng migration tương ứng và sao lưu theo chính sách dự án.

Khi DB đã dùng rồi, marker không phải công cụ xác minh nội dung hiện tại. Luồng chạy lại READY không reset hay nạp lại snapshot.

## Media

SQL chỉ mang đường dẫn/URL catalog, không mang toàn bộ file media. Compose đang bind `./uploads` vào các service; chuẩn bị media đúng đường dẫn và quyền đọc trước khi phát hành. Không sao chép toàn bộ uploads máy nguồn vì có ghi âm/tài liệu cá nhân. Ảnh/CDN ngoài cần kết nối mạng và quyền sử dụng; snapshot không chứng nhận quyền tái phân phối của bên thứ ba.

## Đồng bộ về sau

1. Tạo migration mới cho DB đang dùng, không sửa SQL đã áp dụng.
2. Sau khi schema/catalog nguồn đã được duyệt, xuất snapshot **version mới** bằng `export-current.ps1` (SQL Server 2022 SMO trên Windows; credentials chỉ trong DB_USERNAME/DB_PASSWORD môi trường).
3. Rà allowlist khi có bảng mới. Bảng mới mặc định chỉ schema/rỗng, không tự export dữ liệu không rõ quyền riêng tư. Nếu phát hiện view/procedure/function/sequence, exporter dừng để bổ sung phạm vi thay vì bỏ qua im lặng.
4. Đối chiếu manifest/schema/catalog, quét secrets/PII và chuẩn bị media riêng. Cập nhật dispatcher mới, con trỏ init và mount nếu cần trong cùng thay đổi. Không chỉnh nội dung snapshot đã phát hành.
5. Ghi rõ đã kiểm tra tĩnh/hash hay đã thực thi trên SQL Server mới. Chủ dự án tự chạy các bước kiểm thử; không suy luận compile/hash thành runtime thành công.

Không chạy `docker compose down -v` để xử lý lỗi bootstrap: thao tác đó có thể xóa toàn bộ dữ liệu thật.
