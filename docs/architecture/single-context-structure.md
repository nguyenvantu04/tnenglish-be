# Một Spring application cho mỗi service

## Cấu trúc theo tầng sau refactor 03/12

Listening và Literacy nay mỗi service có một `pom.xml`, một cây `src/main`
và một Application gọi `SpringApplication.run`. Mã nguồn hai nghiệp vụ nằm
chung package theo tầng (`controller`, `service`, `repository`, `entity`,
`dto`, `config`, `exception`, `storage`, `messaging`...), phân biệt bằng tên
class. Không còn project Maven con `application/` hoặc `modules/`, không
còn custom launcher/runtime trong service hay `common`.

```text
services/listening-service/
  pom.xml
  Dockerfile
  src/main/java/com/example/tnenglish/listening/
    ListeningServiceApplication.java
    controller/
    service/
    repository/
    entity/
    dto/
    config/
    exception/
    messaging/
    storage/
    util/
  src/main/resources/application.yaml
  src/test/                          file cũ, giữ nguyên byte
```

Literacy có bố cục tương tự dưới package `literacy`, với class Reading và
Writing đặt trong các tầng chung. Vẫn dùng `tnenglish_listening` và
`tnenglish_literacy`, một pool/transaction manager mỗi service. Không thay
schema, dữ liệu hay DB bằng việc dời package. Bean alias giữ các qualifier
nghiệp vụ. AI identity/token, Redis namespace, queue/DLQ và WebSocket path
vẫn riêng theo contract hiện có. Shadowing lấy nội dung Dictation qua service
trong cùng process, không HTTP tự gọi lại Listening.

`config/DatabaseConfiguration` kiểm datasource đã bind trước khi trả bean
cho repository: đúng canonical DB/schema sentinel, pool1..32,
DDL-none, SQL-init-never và không bean overriding. `HealthConfiguration`
dùng readiness tiêu chuẩn của Spring cho `/internal/runtime/health`.
Không thay guard này bằng cơ chế tạo DB/schema khi khởi động.

Spring Boot nạp một `application.yaml` và các override tiêu chuẩn. Dùng biến
`LISTENING_*`/`LITERACY_*` và token riêng từng capability. Không yêu cầu hoặc
đối chiếu tên SQL Server; datasource URL xác định instance đích.
Không tái dùng profile/launcher/module datasource cũ. Khi kiểm startup cần
tắt scheduled work, Rabbit listener/auto-declaration và AI riêng, không chỉ
đổi cổng. Xem [hướng dẫn dev](../../DEV-SETUP.md).

Owner cho phép package với `maven.test.skip=true` và startup cô lập cho lượt
này. Test được di chuyển nguyên byte theo quyền riêng, không sửa package/
import hoặc chạy. Do đó khả năng compile test sau refactor chưa được xác minh.
Bằng chứng build/startup trước lượt này không chứng minh source theo tầng.
Lượt cuối03/12 đã clean-package production thành công (Listening152/Literacy34
Java files, đủ5reactor entries) và startup JAR mới trong container tạm lúc
11:49Z. Mỗi service một Tomcat/pool, health200, anonymous protected routes401,
POST runtime-health405 và graceful shutdown. Container tạm đã dừng, không
rebuild image/cutover stack. Xem [phạm vi và bằng chứng cuối](service-consolidation-acceptance.md#refactor-theo-tầng-package-và-startup-riêng-0312-lúc-1149z).
Không có test, browser, business writes, paid AI hoặc migration/bootstrap.
Queue/type-ID, STOMP, authenticated flows và production còn mở.

## Lịch sử 03/12 trước refactor theo tầng: sáu service, sáu DB

Listening dùng `tnenglish_listening`, hai schema `dictation`/`shadowing`, một
Hikari pool, một persistence unit `listening` và một JPA transaction manager.
Literacy dùng `tnenglish_literacy`, hai schema `reading`/`writing`, một pool
và một JDBC transaction manager. Các tên bean qualifier module là alias của
cùng đối tượng service, không còn hai pool. SQL/JPA mapping chỉ rõ schema,
không đổi default schema theo request. Shared-practice không còn dùng tên
cross-database cũ. Ownership AI/cache/queue vẫn riêng từng module.

Module Maven `service-runtime` đã bỏ. Ba lớp còn dùng nằm trong
`common/src/main/java/com/example/tnenglish/runtime/`, package giữ nguyên.
`IsolatedModuleRuntime` không còn trong source công khai. Guard preflight,
readiness, DDL-none, SQL-init-never và chống override không bị bỏ theo thư mục.

Cấu hình mới là `LISTENING_*` hoặc `LITERACY_*` cho datasource URL/user/password/
pool-size, không còn `<MODULE>_DATASOURCE_URL`. Ở mốc lịch sử này tên SQL Server
còn bị bắt buộc; yêu cầu đó đã được bỏ ở source hiện hành. Docker init dùng
bootstrap v5 sáu DB, không dùng v4 để khởi tạo kiến trúc
mới. DB tám tên cũ phải có kế hoạch migration/cutover riêng, không chỉ đổi URL.
Xem [kiến trúc hiện hành](CURRENT_ARCHITECTURE.md) và
[bootstrap](../../database-bootstrap/DOCKER.md).

Build03/12 đã hoàn tất8image, bỏ qua biên dịch/chạy test. Fresh v5 đã xác
minh6DB/139bảng/1196cột/8888seed, startup mới exit0 lúc08:10:12Z. Package
Listening/Literacy đều chứa ba lớp safeguard trong JAR `common`, không còn
JAR `tnenglish-service-runtime` hoặc lớp legacy. Đây chỉ là build/bootstrap/
startup, không phải kiểm chứng migration dữ liệu cũ hoặc nghiệp vụ. Bằng chứng
riêng tư ở `.local/db6-consolidation-20261203/`.

**Toàn bộ phần checkpoint02/12 bên dưới là lịch sử tám DB**, bao gồm mô tả
pool riêng và thư mục `service-runtime`; không phải hướng dẫn cấu hình hiện
hành. Giữ nguyên bằng chứng đúng thời điểm, không suy startup v4 thành v5.

## Cập nhật build/startup riêng sau checkpoint

Ngày02/12, sau mốc source-only16:15Z, owner cho phép build/chạy một stack hoàn toàn mới. Sáu service, Gateway và Speaking worker đã build và có startup thành công, DB v4 mới được khởi tạo/xác minh. Listening/Literacy có một Tomcat8084/8087 và actuator/runtime health UP. Lỗi startup Listening đầu tiên do trùng tên bean đã sửa bằng tên bean filter-chain tường minh, không bật overriding. Giữ container/image/log lỗi và toàn bộ stack cũ. Không biên dịch/chạy hoặc sửa test, không gọi AI hoặc mở lại browser. Chi tiết tại [bàn giao build/startup cô lập](all-services-isolated-startup-20261202.md).

Các phần bên dưới giữ **checkpoint source-only16:15Z**, không phải tuyên bố build/startup vẫn chưa được thực hiện. Kết quả mới chỉ giải quyết build/startup/fresh-v4, không đóng các gate nghiệp vụ, security, recovery, provider hoặc production.

Sau đó, owner yêu cầu chỉ giữ tài liệu của đợt gộp service và xóa các helper cũ. Thư mục `scripts/` nay đã được xóa. Những mô tả helper fail-closed ở checkpoint bên dưới chỉ ghi lại trạng thái lịch sử, không phải hướng dẫn chạy hiện hành. Dùng entrypoint/JAR hoặc Docker theo `DEV-SETUP.md`.

## Phạm vi và trạng thái tại checkpoint16:15Z

Theo yêu cầu owner, source của Literacy được chuyển trước, sau đó Listening sang một Spring Boot application, một context và một HTTP server cho mỗi service. Giữ sáu application services, Gateway và Node.js/LiveKit worker riêng, tám database vật lý riêng. Không gộp toàn backend thành monolith hoặc chuyển dữ liệu.

**Chưa compile/package/image build, chưa deploy hoặc xác minh runtime của bản refactor.** Không chạy hoặc sửa test, không gọi AI, không chạy SQL, không thay container/worker/preview. Các kết quả runtime trước ngày này thuộc bản dual-context hoặc các image cũ, không được dùng để kết luận bản source mới chạy đúng. Không có phép đo RAM cùng tải cho kiến trúc mới và chưa phê duyệt production.

## Bố cục mới trong source

```text
services/literacy-service/
  application/
    LiteracyServiceApplication       entrypoint duy nhất, HTTP8087
    LiteracyInfrastructure           Reading/Writing JDBC, transaction, AI
    LiteracySecurity                 fallback deny-all ngoài namespace module
  modules/
    reading/                         ReadingModuleConfiguration, không main
    writing/                         WritingModuleConfiguration, không main

services/listening-service/
  application/
    ListeningServiceApplication      entrypoint duy nhất, HTTP8084
    ListeningPersistence             hai pool, persistence unit và transaction
    ListeningInfrastructure          hai AI registry/allowance/monitor
    ListeningSecurity                JWT và contract public media/catalog
    ListeningWebSocket               /ws và /ws-shadow trong một broker
    ListeningCatalogCache            namespace Redis theo module
    ListeningMultipart               giới hạn upload theo route
  modules/
    dictation/                       DictationModuleConfiguration, không main
    shadowing/                       ShadowingModuleConfiguration, không main

service-runtime/
  SingleContextRuntime               preflight tất cả DB trước khi Boot chạy
  ModuleInfrastructure               tài nguyên tường minh theo module
  RuntimeReadiness                   /internal/runtime/health
```

`IsolatedModuleRuntime` còn giữ ở source như hạ tầng cũ, không được hai launcher hiện tại gọi. Không xóa vội bằng chứng/artifact/container lịch sử để làm cây thư mục có vẻ sạch hơn. Các module POM không repackage standalone. Dockerfile cấp module cố ý từ chối build standalone và chỉ dẫn dùng Dockerfile cấp deployment. Các helper Reading/Writing/Shadowing cũ fail closed trước khi dừng hay khởi động process, không tự biến một yêu cầu restart module thành restart cả service.

## Persistence và hạ tầng

- Reading dùng `tnenglish_reading`, Writing dùng `tnenglish_writing`, mỗi module có Hikari/JDBC/transaction manager được qualifier rõ.
- Dictation dùng `tnenglish_dictation`, Shadowing dùng `tnenglish_shadowing`. Hai entity-manager factory và repository scans tách biệt, không `@Primary` mặc định chọn DB. Service annotations và transaction templates trỏ đúng manager. `JpaTransactionManager` giữ JDBC cùng datasource tham gia transaction JPA.
- Không đổi entity/table/ID hoặc schema. Hibernate DDL `none`, SQL init `never`, open-in-view `false`, bean overriding `false`.
- Các module Listening dùng fully-qualified component bean names để tránh trùng `RabbitMqConfig`, `SharedPracticeController`, `ClassificationController`, `CurrentUserIdProvider`. Bean shared-practice riêng, có qualifier tới JDBC/transaction đúng module. Coupling cross-DB hiện hữu trong `SharedPracticeContent` vẫn yêu cầu hai DB trên cùng SQL instance và quyền tương ứng, không được coi là đã loại bỏ coupling.
- Rabbit transport/converter tồn tại một lần. Exchange, durable queue, routing key, retry/DLQ của hai module được giữ. Không purge hay declare trên broker trong đợt sửa source.
- Hai STOMP endpoint gốc giữ đường dẫn. Handshake và CONNECT/inbound/outbound dùng managed JWT decoder có kiểm trạng thái Identity. Subscription bị ràng buộc `/ws` với `/user/queue/video`, `/ws-shadow` với `/user/queue/shadowing`. Client SEND bị từ chối vì hai luồng chỉ push notification từ server. Delivery, cross-endpoint denial và revoked-session behavior chưa chạy lại.
- Redis namespace vẫn `tnenglish-dictation-service` và `tnenglish-shadowing-service`, dùng cache policy/post-commit hiện có. Không flush Redis.
- AI registry/allowance/monitor được tạo và inject theo logical module, không suy từ tên deployment. Giữ owner binding và version pinning, không phát sinh inference ở lượt sửa này.
- Servlet upload ceiling Listening giữ 200/202 MiB cho personal media. Resolver riêng giữ file20MiB/request21MiB cho Dictation. Với chunked multipart, tổng part data được kiểm sau parsing, overhead vẫn chịu ceiling servlet202MiB. Đây chưa phải chứng minh chống resource-exhaustion hoặc tương đương byte-for-byte mọi HTTP413 cũ.

## Cổng và cấu hình

| Service | HTTP trong source mới | Module/DB |
|---|---:|---|
| Identity | 8083 | Auth |
| Platform | 8081 | Platform |
| Listening | 8084 | Dictation, Shadowing |
| Vocabulary | 8085 | Vocabulary |
| Literacy | 8087 | Reading, Writing |
| Speaking | 8086 | Speaking |
| Gateway | 8080 | public edge |

Public API URL và WebSocket paths qua Gateway không đổi. Direct Writing8088 và Shadowing8082 không còn là listener source mới. Gateway defaults, Compose, Platform learning-activity và `.env.example` đã đổi upstream. Không thay cấu hình của stack đang chạy.

Java local phải chạy entrypoint trong `application/`, working directory gốc backend, với:

- Ở checkpoint lịch sử này có yêu cầu `DB_EXPECTED_SERVER`; source hiện hành
  đã bỏ kiểm tra tên server, xem phần cấu trúc theo tầng ở đầu tài liệu.
- Mỗi module: `<MODULE>_DATASOURCE_URL`, `<MODULE>_DB_USERNAME`, `<MODULE>_DB_PASSWORD`, optional `<MODULE>_DB_POOL_SIZE` trong1..32, mặc định5/min-idle1.
- `LITERACY_SERVICE_PORT`/`LITERACY_SERVICE_ADDRESS`, mặc định8087/127.0.0.1. Listening dùng `LISTENING_SERVICE_PORT`/`LISTENING_SERVICE_ADDRESS`, mặc định8084/127.0.0.1. Compose đặt address0.0.0.0 bên trong container và chỉ publish loopback host. Shadowing giữ HTTP client lấy đề Dictation nhưng default theo listener Listening hiện tại, kể cả custom local port. `DICTATION_SERVICE_URL` nếu được đặt tường minh vẫn phải trỏ đúng owned listener, không dùng URL của stack khác.
- Không dùng `SERVER_PORT`, shared Spring datasource/JPA/config override hoặc CLI args. Preflight kiểm server, canonical DB và sentinel trước writers/listeners. Đây không phải schema-version/permission/integrity/backup verification.
- YAML module là nguồn giá trị nghiệp vụ được merge có kiểm conflict, không trở thành Boot application/config-location độc lập. Home-preview profile cũ không được tự động nạp cho hai service gộp. Không giả định chỉ đổi port là đã tắt SQL poller hoặc cô lập dữ liệu.
- AI owner URL/trusted origin và `APP_AI_REGISTRY_ENABLED` vẫn hỗ trợ cấu hình deployment. Token override phải riêng `APP_AI_REGISTRY_<MODULE>_SERVICE_TOKEN`, không dùng một shared service token cho hai module. Không ghi credential vào tài liệu hoặc terminal.

## Identity Service: có cần sắp xếp lại không?

Cấu trúc hiện tại phù hợp một service Spring phân lớp cỡ này:

```text
identity-service/src/main/java/com/example/tnenglish/authservice/
  AuthServiceApplication
  config/                            JWT, OAuth, internal token, limiter
  controller/                        auth, user, admin, internal API
  dto/request/                       dữ liệu đầu vào
  dto/response/                      dữ liệu đầu ra
  entity/                            User, RefreshToken
  repository/
  service/                           interface
    impl/                            triển khai nghiệp vụ
  enums/
  exception/
  specification/
  util/
```

Một lỗi vị trí cụ thể đã sửa: chuyển `dto/response/BatchUserRequest.java` sang `dto/request/BatchUserRequest.java`, khớp package vốn đã là `dto.request` và import của `InternalUserController`. Giữ nguyên byte nội dung, tên record và API.

`authservice`, `AuthServiceApplication` và tên `*Implement` là legacy naming, không phải bằng chứng có thêm Auth deployment. Chưa đổi hàng loạt vì ảnh hưởng import/tests/config mà không tạo lợi ích chức năng cho đợt gộp context. Có thể chuẩn hóa tên hoặc chia theo feature khi service lớn hơn, nhưng không bắt buộc để cấu trúc hiện tại đúng.

## Bằng chứng và giới hạn bàn giao

Checkpoint private/ignored `.local/single-context-20261202/` giữ status/diff/source trước sửa, impact/rename reports và checksum. Audit hiện có xác nhận87Java tests và một `application-test.yaml` khớp88file baseline lịch sử, không chạy test. Không kế thừa câu tests PASS, compilation SUCCESS hay runtime khỏe từ việc file byte không đổi.

Java LSP probe của11file hạ tầng/launcher không có primary server trả lời, đều inconclusive, không phải clean. GitNexus cũ không biết một số class mới, `UNKNOWN` được đối chiếu source/dynamic wiring. Whole-worktree change analysis ghi125symbol,57process,50file, risk CRITICAL, có nhiều thay đổi owner từ trước và bỏ sót class mới chưa index/untracked, không phải kết quả riêng refactor hoặc clearance. PDG chưa có nên `explain` rỗng không phải security clearance.

Các gate còn mở: compile/package riêng khi owner cho phép, startup một context/listener, health cả hai datasource, JPA/JDBC transaction rollback, auth/admin/Identity outage, CRUD và persistence, queue/DLQ/drain, STOMP delivery và cross-endpoint denial, upload/chunked limits, AI module identity/version/replay, shutdown/active-job recovery và fair-resource comparison. Không restart application mới trên DB đang dùng chỉ để xem startup.
