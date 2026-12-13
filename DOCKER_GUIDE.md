# Docker local — TNEnglish

Cấu hình dành cho **máy local**, không phải triển khai production đã được nghiệm thu. **Dev mới chỉ cần DB/bài học:** chạy `dbchangelog/current/install.cmd` (Linux: `sh dbchangelog/current/install.sh`), không cần `.env`; xem [bộ cài hiện hành](dbchangelog/current/README.md). Root Compose bên dưới là cách chạy cả hạ tầng/app, có thể đọc `.env` để override giá trị mặc định, nhưng không bắt buộc tạo file này. Không in `docker compose config` đầy đủ vì có credentials. Giữ private repo, image, registry và backup.

## 1. Những gì đã đồng bộ

- 7 image Java (Gateway + 6 service), 1 Speaking worker và 1 Angular/Nginx.
- Java chạy non-root UID/GID `10001`; media dùng Ubuntu/glibc thay Alpine vì ONNX Runtime và Azure Speech có thư viện native. Media có ffmpeg/ffprobe, Python/yt-dlp, Node 22 và thư viện runtime. Worker dùng Debian/glibc + Node 24.
- Dockerfile Java build production source trong Maven stage, bỏ qua biên dịch/chạy test bằng `-Dmaven.test.skip=true`, rồi copy JAR sang runtime non-root. Không lấy JAR Windows đang chạy. `.dockerignore` loại target, Git, private evidence, secrets và media/model khỏi build context.
- Frontend build `production,docker`, gọi cùng origin `/api`. Nginx bỏ prefix `/api` khi chuyển đến Gateway, hỗ trợ WebSocket/media và không chiếm route Angular `/admin/*`, `/auth/*`, `/premium/*`. Dev `ng serve` vẫn dùng cấu hình cũ.
- API gọi service bằng DNS container. Sáu consumer lấy registry/telemetry qua `http://platform-service:8081`, xác thực token độc lập theo module; không đọc registry DB chéo service.
- HTTP registry trong bridge chỉ được chấp nhận khi origin triển khai khớp `APP_AI_REGISTRY_OWNER_TRUSTED_HTTP_ORIGIN`. Không tắt kiểm tra TLS toàn cục, không follow redirect. Đây là ngoại lệ local; ngoài máy local dùng HTTPS và phân đoạn mạng.
- Không còn volume master-key rỗng bắt buộc. API dùng khóa inline hiện có trong application YAML; **không sinh hoặc đổi khóa**. Token module cũng lấy từ YAML đã đóng gói. Consumer không cần khóa giải mã để gọi owner.
- `AI_REGISTRY_ENABLED` và `AI_MONITORING_ENABLED` truyền tới API và sáu consumer, mặc định `false`. Không tự sửa binding/provider đang lưu. Monitoring hiện chỉ ghi các tác vụ text được instrument, không chứng minh chất lượng provider/media.
- Full stack: worker gọi `speaking-service:8086`, chia sẻ network namespace với LiveKit trên bridge. Stack Speaking riêng vẫn gọi Java trên host qua `host.docker.internal`; không chạy hai stack đồng thời vì trùng tên container/cổng.
- Worker chạy chế độ `start` không watch; credentials realtime chỉ lấy từ context phiên do backend cấp. Không còn yêu cầu secret Gemini toàn cục/fallback.
- Cổng publish chỉ bind `127.0.0.1`. Container vẫn liên lạc qua bridge. Không sử dụng cấu hình này nguyên trạng cho người học trên máy khác.

## 2. Điều kiện trước khi chạy

1. Docker Desktop Linux containers, đủ tài nguyên cho builder và runtime. JDK 21 chỉ cần nếu chạy Java local ngoài Docker.
2. DB/dev config đã có giá trị trực tiếp trong YAML; không phải tạo `.env`. AI/OAuth/payment cần upstream hợp lệ riêng. Không dùng credentials dev cho production public.
3. `.local/secrets/` có `livekit.yaml`, `livekit-api-key`, `livekit-api-secret`, `speaking-agent-token`; phải khớp credentials/agentName Java. Compose không tự tạo/đổi chúng.
4. `uploads/`, `private-media/`, `models/` có sẵn; Linux cần quyền ghi UID/GID `10001` cho hai thư mục media, model mount read-only. Chown trong image không thay được quyền bind mount host. Không chown dữ liệu hiện có một cách mù quáng.
5. Cung cấp model forced alignment đúng tên/đường dẫn trong Compose. Nếu không có, không coi pipeline media sẵn sàng.
6. Proxy text trên host (nếu dùng) phải chạy và nhận request từ Docker tại `host.docker.internal:8317`. Allowlist provider HTTP qua `AI_TRUSTED_HTTP_ORIGINS`, không tự viết lại endpoint trong connection đã lưu. Connection `localhost` thuộc host sẽ không tự hoạt động trong container; tạo/kiểm tra version đúng địa chỉ Docker trong Admin rồi chủ động gán.
7. **DB mới dùng một gói hiện hành v9:** `sqlserver-init` → `dbchangelog/current/245_docker_bootstrap_current.sql` → `current/sql/`, đủ sáu DB theo service. `catalog-media-init` cấp 49 tài sản media (59 đích gồm alias UUID) từ blob có hash trước khi Listening chạy. Catalog có đủ bài số1–10 của Listening, Writing15bài/21phiên bản/5dạng đề; không mang tài khoản/lịch sử/token/thanh toán/provider secret. Xem [bộ cài và giới hạn](dbchangelog/current/README.md). V9 chưa được thực thi trên SQL Server mới; không coi hash là nghiệm thu. DB hiện hữu vẫn cần migration/cutover được duyệt, không dùng bootstrap để nâng cấp. SQL/rollback chỉ nằm trong `.sql`; lịch sử đã gom vào `dbchangelog/archive/20261213/`.
8. Compose dùng volume SQL riêng `tnenglish_mssql_data`: **không phải SQL Server Windows đang chạy**. Migration đã áp dụng trên SQL local không tự xuất hiện trong volume Docker. Cần khôi phục/chuẩn bị DB Docker có phê duyệt; không `down -v`.
9. Dừng/đổi cổng tiến trình host đang chiếm 1433/6379/5672/8080–8088/4200 trước khi up. Không thay container hiện có hoặc chuyển DB âm thầm.

## 3. Kiểm tra cấu hình không khởi động container

Tại `be-tnenglish`:

```bash
docker compose config --quiet
docker compose --profile app config --quiet
docker compose --profile full config --quiet
```

Chỉ xác nhận Compose parse/merge; không xác nhận image build, schema, startup, secrets hợp lệ hay provider hoạt động. Không chạy `config` không có `--quiet` khi chia sẻ log.

## 4. Quy trình chạy

### Dev: chỉ hạ tầng

```bash
docker compose up -d
```

Sau đó chạy Java/Angular bằng IDE. Lưu ý xung đột với SQL/Redis/RabbitMQ host đang dùng; Compose không tự tái sử dụng DB host.

### Build production source trong Docker

Dockerfile tự package trong builder với test compilation/execution bị bỏ qua.
Không cần package lại JAR Windows hoặc đụng `target/` đang được IDE/process dùng.
Listening/Literacy đều build trực tiếp từ `services/<service>/pom.xml`, lấy
JAR trong `services/<service>/target/`. Mỗi service có một cây `src/main` với
package theo tầng và entrypoint `SpringApplication.run`. Không còn project con
`application/`, `modules/` hoặc thư viện custom `service-runtime` (kể cả trong
`common`). Kiểm tra DB và readiness nằm trong `config/` của service.
Build thành công không phải test PASS hoặc nghiệm thu nghiệp vụ.

### Backend hoặc full stack

Sau khi hoàn thành điều kiện DB/secrets/drain:

```bash
docker compose --profile app up -d --build
docker compose --profile full up -d --build
```

Chọn một lệnh, không cần chạy cả hai. Full phục vụ FE mặc định `http://localhost:4200`; profile app không bao gồm FE. Có thể chọn `docker compose --profile app up -d --build frontend` để thêm frontend vào backend. Không có profile `frontend` độc lập tránh dependency profile không hợp lệ.

Các service chờ `sqlserver-init` hoàn thành; consumer chờ API được start. `service_started` **không phải readiness**; quan sát startup/health trước khi nhận traffic. Không tự replay job AI khi startup lỗi.

### Bật registry sau khi owner sẵn sàng

Đặt `AI_REGISTRY_ENABLED=true` cho triển khai đã chuẩn bị schema/token/khóa; opt-in giám sát bằng `AI_MONITORING_ENABLED=true`. Thay environment của container cần recreate có kiểm soát một lần. Sau đó **đổi gán tác vụ Admin áp dụng cho công việc mới, không cần restart mỗi lần**. Writing job và Speaking session mới pin connection ID; không chuyển provider giữa chừng. Cấu hình legacy chưa có immutable ID không tái dựng được giá trị lịch sử nếu bị sửa riêng. Giữ cấu hình module trong lúc có công việc đang chạy; không tự fallback provider hoặc replay công việc có phí khi owner không sẵn sàng. Tài liệu registry cũ đã được bỏ trong đợt dọn sau consolidation; xem [kiến trúc hiện hành](docs/architecture/CURRENT_ARCHITECTURE.md) và [giới hạn nghiệm thu](docs/architecture/service-consolidation-acceptance.md).

Không thay khóa mã hóa để chữa lỗi save. Không tự sửa binding để deploy. Consumer không cần quyền SELECT/ghi bảng registry ở DB core; API là owner, login riêng từng service vẫn được khuyến nghị thay tài khoản sa chung của local.

### Speaking chạy riêng

Khi Java chạy trên host:

```bat
services\speaking-agent\speaking-docker.cmd check
services\speaking-agent\speaking-docker.cmd up
```

Không đồng thời dùng LiveKit/worker full stack. `LIVEKIT_PUBLIC_URL` mặc định `ws://localhost:7880` chỉ dùng cùng máy; public cần WSS/TLS, ICE/TURN, cấu hình IP/UDP và secret phù hợp, không chỉ đổi biến URL. Worker nội bộ vẫn dùng loopback của LiveKit namespace. Azure/ElevenLabs/voice chỉ sẵn sàng khi credentials và cấu hình thực tế phù hợp; không suy ra từ image.

## 5. Vận hành và rollback

- Trước cập nhật: drain job/queue/session, backup DB + giữ khóa giải mã + lưu image/config trước đó.
- Deploy owner trước rồi consumer tương thích. Không chặn luồng active hoặc chuyển provider im lặng.
- Xem `docker compose ps`; log phải xử lý như dữ liệu nhạy cảm, không gửi nguyên environment/config/JAR.
- Rollback image tương thích và cấu hình cũ sau drain; không tự rollback schema hoặc bỏ binding. Schema rollback theo migration `.sql` đã duyệt. Không xóa khóa khi còn ciphertext.
- `docker compose down` không xóa named volume mặc định; **không dùng `down -v`** nếu chưa có quyết định xóa dữ liệu.

## 6. Giới hạn xác minh lần cập nhật này

Lượt source theo tầng03/12 đã clean-package production thành công, rồi startup đúng JAR cuối lúc11:49Z trong hai container tạm (dùng image có sẵn làm Java runtime, JAR mount read-only). Mỗi service một Tomcat/pool, health200 và graceful stop; container tạm đã dừng. Không rebuild/cutover stack hoặc xác minh UI/provider/queue/STOMP. Test di chuyển giữ byte, chưa thích nghi import/package hoặc biên dịch/chạy.

Bằng chứng build/startup02/12 thuộc stack tám DB v4 và không chứng minh source sáu DB03/12. Trạng thái lượt mới ghi tại [nghiệm thu](docs/architecture/service-consolidation-acceptance.md). Chưa nghiệm thu UI Nginx, media/provider end-to-end, migration dữ liệu đang dùng hoặc production. Không kế thừa health/build/hash thành mọi tính năng chạy thành công. Test do owner viết/chạy, không tự thực thi.
