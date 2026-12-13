# Dev setup — Java local hoặc Docker

## Bắt đầu nhanh: database và bài học đầy đủ

Chỉ cần Python 3.10+ và Docker Desktop/Engine, chạy tại gốc backend:

```powershell
.\dbchangelog\current\install.cmd
```

Linux/macOS: `sh dbchangelog/current/install.sh`. Không cần tạo `.env`, chạy migration
lịch sử hoặc copy media thủ công. Bộ hiện hành v9 gồm sáu DB, catalog hiện tại,
49 tài sản media catalog (59 đích có alias UUID) và cấu hình kết nối trực tiếp. Xem
[bộ cài duy nhất](dbchangelog/current/README.md) để biết dữ liệu cá nhân không seed,
URL ngoài và giới hạn chưa thực thi cài mới. Sau đó chạy Java/Angular bằng IDE.
Chọn **một** cách cấp SQL: DB-only này hoặc root Compose bên dưới, không chạy
đồng thời vì dùng cùng cổng1433. Root Compose cũng dùng đúng SQL/media v9.

Cấu hình mặc định nằm trong `application.yaml` từng service và `docker-compose.yml`.
Không sao chép `.local` hoặc dùng đường dẫn tuyệt đối của máy owner.
Các giá trị mặc định chỉ dành cho dev. Listening/Literacy kết nối theo datasource
trong YAML, không yêu cầu khai báo hoặc đối chiếu tên SQL Server.
Không đưa password/key vào output Compose, terminal hoặc ảnh chụp.

## Điều kiện

- Java 21, Maven wrapper và Docker Desktop Linux containers.
- Chạy lệnh từ gốc `be-tnenglish`; IDE đặt working directory về gốc backend.
- Cổng source mới: Gateway8080, Platform8081, Identity8083, Listening8084
  (Dictation + Shadowing), Vocabulary8085, Speaking8086, Literacy8087
  (Reading + Writing). Không còn listener riêng Shadowing8082/Writing8088.
- SQL Server 1433 (`sa`, mật khẩu dev được khai báo trong YAML), Redis 6379,
  RabbitMQ 5672/15672. Không dùng cấu hình dev trên máy public.
- FFmpeg/ffprobe, yt-dlp và JS runtime phù hợp phải có trên PATH khi Java local
  cần xử lý/import media; model alignment và file audio không tự xuất hiện từ DB.

## A. Sửa code: Java local, hạ tầng Docker

```powershell
docker compose up -d
```

Lệnh trên chạy hạ tầng và bootstrap schema/catalog sạch cho DB mới/rỗng.
Không reset volume hoặc ghi đè DB đang dùng để vượt lỗi bootstrap.
Khởi chạy các Java service bằng IDE (working directory gốc backend) hoặc Maven.
Ví dụ sau khi đã chuẩn bị dependencies reactor bằng quy trình build của dự án:

```powershell
.\mvnw.cmd -pl services/speaking-service spring-boot:run
.\services\speaking-agent\speaking-cloud.cmd up
```

Chạy các service còn lại trong terminal/IDE riêng. Frontend chạy từ repo FE.
Không chạy đồng thời các Java container chiếm cùng cổng.

Literacy chạy `LiteracyServiceApplication` trong `services/literacy-service/src/main/java`,
Listening chạy `ListeningServiceApplication` trong `services/listening-service/src/main/java`.
Mỗi service có một `pom.xml`, một cây `src/main` và entrypoint gọi
`SpringApplication.run`, tạo một context/server. Các package chia theo tầng
`controller`, `service`, `repository`, `entity`, `dto`, `config`... Không còn
Maven project con `application/`, `modules/` hoặc custom runtime launcher. Cấu hình URL/user/password
ở cấp service: `LISTENING_DATASOURCE_URL`, `LISTENING_DB_USERNAME`,
`LISTENING_DB_PASSWORD` hoặc bộ `LITERACY_*` tương ứng. Mỗi service dùng một
pool (mặc định5, `*_DB_POOL_SIZE`1..32). Module dùng schema riêng, không còn
cấp URL/credential riêng. Dùng bộ biến cấp service bên dưới để tránh nhầm
cấu hình giữa các service. Spring Boot vẫn nạp cấu hình theo cơ chế tiêu chuẩn,
nhưng datasource đã bind phải qua kiểm tra đúng database/schema,
DDL `none`, SQL init `never` trước khi cấp cho repository.
Java local dùng `LITERACY_SERVICE_PORT`/`LITERACY_SERVICE_ADDRESS` hoặc
`LISTENING_SERVICE_PORT`/`LISTENING_SERVICE_ADDRESS`, address mặc định127.0.0.1.
Đợt dọn tài liệu/helper sau consolidation đã xóa thư mục `scripts/`, gồm các
launcher standalone và home-preview cũ. Chạy bằng entrypoint/JAR hoặc Docker
hiện hành, không dùng lại các lệnh helper trong ghi chú lịch sử. Xem
[chi tiết và Identity](docs/architecture/single-context-structure.md). Profile
home-preview cũ không còn là cấu hình của hai service này. Kiểm tra startup
cô lập cần tắt tác vụ nền (`BACKGROUND_WORK_ENABLED=false`), listener Rabbit
(`SPRING_RABBITMQ_LISTENER_SIMPLE_AUTO_STARTUP=false`) và Rabbit auto-declaration
(`SPRING_RABBITMQ_DYNAMIC=false`), AI registry/monitoring và Writing worker/AI.
Đổi cổng không tự làm các bước này. Không gọi API ghi hoặc paid AI để kiểm tra startup.

## B. Deploy stack trên Docker máy dev

Dockerfile Java build Maven từ source với context gốc backend. Build image
không chạy/biên dịch test; owner tự viết/chạy test riêng, không coi
image build thành công là test PASS. Sáu application service + Gateway;
Listening và Literacy mỗi service có hai nhóm nghiệp vụ trong một
JVM/context/server, không phải hai Maven module.
Checkpoint16:15Z ngày02/12 là source-only và được giữ nguyên. Trong lượt
build/startup tám DB được owner duyệt sau đó, sáu service, Gateway và Speaking worker
đã build/chạy trên stack mới với tám DB v4 mới. Listening/Literacy có một
Tomcat8084/8087 và health UP. Xem [bằng chứng và giới hạn](docs/architecture/all-services-isolated-startup-20261202.md).
Source hiện hành03/12 chuyển sang sáu DB: Listening có schema dictation/shadowing,
Literacy có schema reading/writing. Bộ bootstrap v5/dispatcher189 chỉ cho DB mới.
Bằng chứng02/12 không chứng nhận cấu trúc sáu DB. Lượt03/12 đã build đủ8image,
bootstrap/verifier v5 exit0 và startup stack mới exit0, Listening/Literacy
health/readiness UP. Gateway cô lập tại127.0.0.1:19180, không chuyển traffic cũ.
Kết quả này không chứng minh nghiệp vụ, provider, restore hoặc production. DB hiện hữu cần migration182,
backup/quiesce/validation và cutover được phê duyệt riêng, không đổi URL mù quáng.
Stack staging dual-context trước đó không bị thay. Startup không chứng minh
nghiệp vụ, provider hoặc security đã đạt. Không tự chạy các lệnh dưới đây
trên dữ liệu đang dùng.

Trước khi bật app, chạy inventory **chỉ đọc**
`dbchangelog/archive/20261213/dbchangelog/157_service_consolidation_inventory_readonly.sql` trên đúng SQL
instance. Đối chiếu địa chỉ datasource và database đích với kết quả inventory.
Ứng dụng không yêu cầu cấu hình tên SQL Server; operator vẫn cần chọn đúng instance.
Nếu DB đang có dữ liệu nhưng không có marker bootstrap READY đúng gói,
**không chạy lại bootstrap** để vượt guard: cần Compose cutover đã rà soát
riêng cho hạ tầng hiện hữu. Các lệnh sau chỉ dành cho stack dev mới/READY:

```powershell
# Backend containers, FE vẫn có thể chạy riêng
docker compose --profile app up -d --build
# Hoặc cả frontend, cần repo fe-tnenglish bên cạnh backend
docker compose --profile full up -d --build
```

Các địa chỉ SQL/Redis/RabbitMQ/Java được Compose đổi sang tên service nội bộ.
Media dùng bind mount tương đối `./uploads`, `./private-media`, `./models`.
Gateway/FE lần lượt ở `http://localhost:8080` và `http://localhost:4200`.
Không chạy đồng thời worker Cloud standalone với worker trong stack Docker.

## Trạng thái tài khoản và thu hồi quyền JWT

Bản mới kiểm tra trạng thái tài khoản trên mỗi request đã xác thực, không dùng
positive cache. Đổi role hoặc khóa tài khoản tăng phiên bản bảo mật và thu hồi
refresh token đang hoạt động. Token cũ không được hồi sinh khi mở khóa hoặc
đổi lại role cũ. Identity đọc DB cục bộ, các servlet service khác gọi Identity
bằng internal token. Nếu không xác minh được trạng thái thì từ chối request,
không quay về chỉ tin role trong JWT. WebSocket kiểm tra handshake, inbound
và message gửi tới subscription đang mở. Các request đã qua xác thực trước
khi thay đổi được commit không bị hủy ngược.

- DB hiện hữu: sao lưu, áp dụng `dbchangelog/archive/20261213/dbchangelog/169_identity_security_version.sql`
  trên đúng DB tài khoản, rồi triển khai đồng bộ các service. Không chạy clean
  bootstrap để nâng cấp. Snapshot v5 sáu DB chỉ dành cho DB mới/rỗng.
  DB kỹ năng hiện hữu cần kế hoạch migration182/cutover riêng. Xem
  [hướng dẫn cài DB hiện hành](dbchangelog/README.md).
- Java local: đặt `INTERNAL_API_TOKEN` giống nhau ở Identity và các service,
  `AUTH_SERVICE_URL` trỏ trực tiếp Identity (mặc định loopback8083), không qua
  Gateway. Không chép token hoặc `.local` máy khác.
- Docker: Compose cấp `AUTH_SERVICE_URL`, internal token và origin HTTP tin
  cậy cho từng service. `TNENGLISH_SECURITY_ACCOUNT_STATE_TRUSTED_HTTP_ORIGIN`
  chỉ cho phép đúng origin HTTP nội bộ đã duyệt. Ngoài loopback cần HTTPS
  hoặc origin HTTP nội bộ được cấp rõ ràng. Production không dùng dev token.
- Identity trở thành dependency online cho request đã xác thực ở service
  khác. Không coi app vẫn chạy khi Identity lỗi là full-system khỏe.

Các thay đổi bảo mật này cần xác minh runtime riêng. Compile/hash hoặc
healthcheck không chứng minh JWT cũ đã bị từ chối.

## AI và dịch vụ ngoài

- LiveKit Cloud đã cấu hình sẵn trong Java YAML và worker Compose; xem
  [Speaking Cloud](services/speaking-agent/CLOUD.md). Không cần server LiveKit local.
- AI text mặc định dùng proxy OpenAI-compatible trên máy dev cổng 8317:
  Java local gọi `localhost:8317`, container gọi `host.docker.internal:8317`.
  Repo này không tự cung cấp proxy/tài khoản upstream. Không có proxy thì các
  chức năng AI text không hoạt động dù Java khởi động được.
- AI Registry/binding hiện có có thể ưu tiên hơn fallback YAML. DB mới không
  được seed secret/binding từ máy owner. DB đang dùng cần kiểm tra binding trước
  khi chuyển Cloud; không tắt toàn bộ Registry hoặc chép dữ liệu secret vào SQL.
- ElevenLabs key/voice còn trống: không cam kết turn-based TTS hoạt động.
- Google OAuth cần origin/redirect hợp lệ trên Google Console. Payment, Groq,
  Gemini và Cloud còn phụ thuộc key hợp lệ, quota và kết nối Internet.
- Bộ cài v9 kèm media catalog nội bộ và tự cấp đúng đường dẫn, không copy
  media cá nhân. Vẫn có 7.150 URL ngoài trong manifest, chưa được tải/xác minh;
  không coi DB mới là bộ nội dung hoàn toàn offline.

## Bảo mật và phạm vi xác minh

Owner chấp nhận cấu hình credential thật trực tiếp trong repo để chia sẻ dev.
Người đọc repo/JAR hoặc Docker environment có thể lấy key và dùng quota.
Không công khai repo, output Compose/inspect hoặc ảnh chứa secret. Khi rotate,
cập nhật Java và worker Cloud cùng lúc; kiểm tra binding Registry riêng.

Lượt source theo tầng03/12 đã clean-package production thành công và kiểm
startup JAR cuối trong container tạm, không host port/media mount, lúc11:49Z.
Health200, protected anonymous routes401, mỗi service một Tomcat/pool và dừng
graceful. Container tạm đã dừng, không thay stack đang dùng hoặc build image
mới. Xem [bằng chứng và giới hạn](docs/architecture/service-consolidation-acceptance.md).
Không chạy test, authenticated/UI/queue/STOMP/AI hoặc migration trong lượt này.
Test di chuyển giữ byte nhưng còn import/package cũ, chưa xác minh compile.

Đợt consolidation lịch sử từng được owner cho phép chạy build/test hiện có.
Quyền đó không tự áp dụng cho refactor single-context02/12. Checkpoint source
không build/test. Lượt được duyệt sau đó chỉ build production image, bootstrap
DB mới và startup cô lập, vẫn không biên dịch/chạy hoặc sửa test. Baseline có
lỗi; bằng chứng và giới hạn tại
[service-consolidation-plan.md](docs/architecture/service-consolidation-plan.md).
Không tự deploy production hoặc chuyển DB. OAuth, payment, AI và phiên nói
chỉ được coi là end-to-end khi thao tác thật trên môi trường phù hợp đã xác minh.
