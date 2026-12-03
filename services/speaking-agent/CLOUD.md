# LiveKit Cloud — cấu hình dùng chung cho dev

Theo xác nhận của owner, Cloud URL/key/secret được cấu hình trực tiếp trong repo:

- Java: `../speaking-service/src/main/resources/application.yaml`, nhóm `app.speaking.webrtc`.
- Worker: `docker-compose.cloud.yml`, nhóm `worker.environment`.
- Agent token phải khớp Java và worker. Không đưa key/secret vào frontend.

Không cần `.env`, `cloud.env`, configtree hoặc thư mục `.local` cho luồng Cloud.
Credential nằm trong source/JAR và Docker container environment: người có quyền
đọc repo, image Java hoặc Docker có thể lấy và sử dụng quota. Chỉ dùng trong
repo có kiểm soát truy cập; thu hồi/đổi key khi cần và cập nhật cả hai file.
Không chia sẻ output `docker inspect`, Compose config đầy đủ hoặc log SDK.

## Java chạy local bằng IDE/Maven

Chạy từ gốc `be-tnenglish` để các đường dẫn uploads/private-media dùng chung.
Java Speaking nghe cổng 8086. Worker Docker gọi host qua `host.docker.internal`.

```powershell
.\services\speaking-agent\speaking-cloud.cmd check
# Sau khi kết thúc phiên cũ và được phép khởi động:
.\services\speaking-agent\speaking-cloud.cmd up
.\services\speaking-agent\speaking-cloud.cmd status
.\services\speaking-agent\speaking-cloud.cmd down
```

## Java chạy trong Docker

Compose gốc kế thừa worker Cloud, kết nối Java qua `speaking-service:8086`
trên `tnenglish-net`; không chạy LiveKit server local hoặc mở cổng media local.
Xem `../../DEV-SETUP.md` cho các lệnh khởi động toàn stack.
Không chạy đồng thời worker standalone và worker trong Compose gốc.

## AI Registry vẫn được ưu tiên

`WebRtcProperties` ưu tiên binding `speaking.livekit` trong AI Registry hơn YAML.
DB mới không chứa secret/binding cá nhân từ máy owner; cấu hình YAML là fallback.
DB đang có binding local cần đồng bộ sang cùng Cloud project qua màn quản trị
trước cutover. Không tắt Registry toàn cục để né binding, không đổi phiên đang chạy.
Lần cập nhật cấu hình này không sửa DB/binding, không probe Cloud, không restart.

Compose hợp lệ không chứng minh worker đăng ký hoặc audio hoạt động. Cần kiểm tra
riêng grant Cloud, mic/audio nhiều lượt, reconnect và kết thúc phiên sau khi chạy.
Cloudflare Tunnel web/API không thay đường truyền WebRTC tới LiveKit Cloud.

`docker-compose.livekit.yml` và `speaking-docker.cmd` là bộ legacy self-hosted,
vẫn cần secret local và không tương thích mặc định Cloud nếu chưa đổi cấu hình.
Không dùng chúng cho hướng dẫn pull-and-run hiện hành.
